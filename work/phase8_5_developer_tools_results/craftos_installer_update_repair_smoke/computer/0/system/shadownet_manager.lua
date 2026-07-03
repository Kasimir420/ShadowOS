local shadownet_manager = {}

local SCHEMA_VERSION = 1

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    if type(value) == "table" then
      result[key] = copy_table(value)
    else
      result[key] = value
    end
  end
  return result
end

local function normalize_list(value)
  local result = {}
  local seen = {}
  local function add(item)
    item = trim(item)
    if item ~= "" then
      local key = lower(item)
      if not seen[key] then
        seen[key] = true
        table.insert(result, item)
      end
    end
  end
  if type(value) == "table" then
    for _, item in ipairs(value) do
      add(item)
    end
  elseif type(value) == "string" then
    for item in string.gmatch(value, "([^,;]+)") do
      add(item)
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function normalize_map(value)
  if type(value) ~= "table" then
    return {}
  end
  local result = {}
  for key, item in pairs(value) do
    result[tostring(key)] = item
  end
  return result
end

local function valid_message_status(value)
  value = trim(value)
  if value == "draft" or value == "unread" or value == "read" or value == "archived" then
    return value
  end
  return "unread"
end

local function valid_message_folder(value, status, sender, local_sender)
  value = trim(value)
  if value == "inbox" or value == "sent" or value == "drafts" or value == "archive" then
    return value
  end
  if status == "draft" then
    return "drafts"
  elseif status == "archived" then
    return "archive"
  elseif trim(sender) ~= "" and trim(local_sender) ~= "" and trim(sender) == trim(local_sender) then
    return "sent"
  end
  return "inbox"
end

local function valid_profile_status(value)
  value = trim(value)
  if value == "active" or value == "inactive" or value == "hidden" or value == "blocked" then
    return value
  end
  return "inactive"
end

local company_role_labels = {
  owner = "Eigentuemer",
  director = "Geschaeftsfuehrer",
  manager = "Manager",
  employee = "Mitarbeiter",
  guest = "Gast",
}

local company_role_aliases = {
  eigentuemer = "owner",
  owner = "owner",
  besitzer = "owner",
  geschaeftsfuehrer = "director",
  geschaeftsfuhrer = "director",
  director = "director",
  ceo = "director",
  manager = "manager",
  mitarbeiter = "employee",
  employee = "employee",
  staff = "employee",
  gast = "guest",
  guest = "guest",
}

local function valid_company_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function valid_company_role(value)
  value = lower(trim(value))
  if value == "" then
    return "employee"
  end
  return company_role_aliases[value] or value
end

local function normalize_company_members(value)
  local result = {}
  local seen = {}
  local function add(contact_id, role, joined_at)
    contact_id = trim(contact_id)
    if contact_id == "" then
      return
    end
    local key = lower(contact_id)
    if seen[key] then
      return
    end
    seen[key] = true
    table.insert(result, {
      contact_id = contact_id,
      role = valid_company_role(role),
      joined_at = tonumber(joined_at) or now(),
    })
  end
  if type(value) == "table" then
    for key, item in pairs(value) do
      if type(item) == "table" then
        add(item.contact_id or item.contact or item.id or (type(key) == "string" and key or ""), item.role, item.joined_at)
      else
        add(item, nil, nil)
      end
    end
  elseif type(value) == "string" then
    for item in string.gmatch(value, "([^,;]+)") do
      add(item, nil, nil)
    end
  end
  table.sort(result, function(a, b)
    return lower(a.contact_id) < lower(b.contact_id)
  end)
  return result
end

local faction_rank_labels = {
  founder = "Gruender",
  deputy = "Stellvertreter",
  administrator = "Administrator",
  officer = "Offizier",
  member = "Mitglied",
  recruit = "Rekrut",
}

local faction_rank_aliases = {
  gruender = "founder",
  grunder = "founder",
  founder = "founder",
  stellvertreter = "deputy",
  deputy = "deputy",
  administrator = "administrator",
  admin = "administrator",
  offizier = "officer",
  officer = "officer",
  mitglied = "member",
  member = "member",
  rekrut = "recruit",
  recruit = "recruit",
}

local function valid_faction_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function valid_faction_rank(value)
  value = lower(trim(value))
  if value == "" then
    return "member"
  end
  return faction_rank_aliases[value] or value
end

local function normalize_faction_members(value)
  local result = {}
  local seen = {}
  local function add(contact_id, rank, joined_at)
    contact_id = trim(contact_id)
    if contact_id == "" then
      return
    end
    local key = lower(contact_id)
    if seen[key] then
      return
    end
    seen[key] = true
    table.insert(result, {
      contact_id = contact_id,
      rank = valid_faction_rank(rank),
      joined_at = tonumber(joined_at) or now(),
    })
  end
  if type(value) == "table" then
    for key, item in pairs(value) do
      if type(item) == "table" then
        add(item.contact_id or item.contact or item.id or (type(key) == "string" and key or ""), item.rank or item.role, item.joined_at)
      else
        add(item, nil, nil)
      end
    end
  elseif type(value) == "string" then
    for item in string.gmatch(value, "([^,;]+)") do
      add(item, nil, nil)
    end
  end
  table.sort(result, function(a, b)
    return lower(a.contact_id) < lower(b.contact_id)
  end)
  return result
end

local model_templates = {
  id_format = "SN-%04d",
  profile = {
    shadownet_id = "SN-1001",
    shadownet_name = "base-alpha",
    display_name = "Kasi-PC",
    username = "kasi",
    description = "",
    company = "",
    faction = "",
    location = "",
    contact = {
      contact_id = "",
      hostname = "",
      phone = "",
      email = "",
    },
    status = "inactive",
    role = "user",
    tags = {},
  },
  message = {
    id = "msg-1",
    sender = "SN-1001",
    recipient = "SN-1002",
    timestamp = 0,
    subject = "",
    text = "",
    status = "unread",
    folder = "inbox",
  },
  company = {
    id = "company-1",
    name = "",
    short_description = "",
    long_description = "",
    description = "",
    members = {},
    owner = "",
    faction_id = "",
    founded_at = "",
    status = "active",
    tags = {},
  },
  company_roles = {
    { id = "owner", label = company_role_labels.owner },
    { id = "director", label = company_role_labels.director },
    { id = "manager", label = company_role_labels.manager },
    { id = "employee", label = company_role_labels.employee },
    { id = "guest", label = company_role_labels.guest },
  },
  faction = {
    id = "faction-1",
    name = "",
    short_description = "",
    long_description = "",
    description = "",
    founder = "",
    founded_at = "",
    status = "active",
    members = {},
    ranks = {},
    companies = {},
    tags = {},
  },
  faction_ranks = {
    { id = "founder", label = faction_rank_labels.founder },
    { id = "deputy", label = faction_rank_labels.deputy },
    { id = "administrator", label = faction_rank_labels.administrator },
    { id = "officer", label = faction_rank_labels.officer },
    { id = "member", label = faction_rank_labels.member },
    { id = "recruit", label = faction_rank_labels.recruit },
  },
  permissions = {
    roles = {
      user = {
        label = "Benutzer",
        level = 1,
        rights = { "read" },
      },
      moderator = {
        label = "Moderator",
        level = 2,
        rights = { "read", "moderate" },
      },
      administrator = {
        label = "Administrator",
        level = 3,
        rights = { "read", "moderate", "admin" },
      },
    },
  },
}

local function normalize_profile(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local profile = copy_table(source)
  local shadownet_id = trim(profile.shadownet_id or profile.id or fallback_id or "")
  if shadownet_id == "" then
    return nil, true
  end
  profile.id = shadownet_id
  profile.shadownet_id = shadownet_id
  profile.shadownet_name = trim(profile.shadownet_name or profile.username or profile.name or "")
  profile.display_name = trim(profile.display_name or profile.name or profile.shadownet_name or shadownet_id)
  profile.username = trim(profile.username or profile.shadownet_name or "")
  profile.description = trim(profile.description or "")
  profile.company = trim(profile.company or "")
  profile.faction = trim(profile.faction or "")
  profile.location = trim(profile.location or "")
  profile.contact = normalize_map(profile.contact)
  profile.contact.contact_id = trim(profile.contact.contact_id or profile.contact_id or "")
  profile.contact.hostname = trim(profile.contact.hostname or profile.hostname or "")
  profile.contact.phone = trim(profile.contact.phone or profile.phone or "")
  profile.contact.email = trim(profile.contact.email or profile.email or "")
  profile.status = valid_profile_status(profile.status)
  profile.role = trim(profile.role or "user")
  profile.tags = normalize_list(profile.tags)
  profile.created_at = tonumber(profile.created_at) or now()
  profile.updated_at = tonumber(profile.updated_at) or profile.created_at
  return profile, false
end

local function normalize_message(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local message = copy_table(source)
  message.id = trim(message.id or fallback_id or ("msg-" .. tostring(now())))
  message.sender = trim(message.sender or message.from or "")
  message.recipient = trim(message.recipient or message.to or "")
  message.timestamp = tonumber(message.timestamp) or now()
  message.subject = trim(message.subject or "")
  message.text = tostring(message.text or message.body or "")
  message.status = valid_message_status(message.status)
  message.local_sender = trim(message.local_sender or "")
  message.folder = valid_message_folder(message.folder or message.box, message.status, message.sender, message.local_sender)
  message.created_at = tonumber(message.created_at) or message.timestamp
  message.updated_at = tonumber(message.updated_at) or message.created_at
  return message, false
end

local function normalize_company(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local company = copy_table(source)
  company.id = trim(company.id or fallback_id or "")
  company.name = trim(company.name or company.company_name or "")
  if company.id == "" then
    company.id = lower(string.gsub(company.name, "%s+", "-"))
  end
  if company.id == "" then
    return nil, true
  end
  local legacy_description = trim(company.description or "")
  company.short_description = trim(company.short_description or company.summary or company.short or "")
  if company.short_description == "" then
    company.short_description = legacy_description
  end
  company.long_description = trim(company.long_description or company.full_description or company.details or "")
  if company.long_description == "" then
    company.long_description = legacy_description
  end
  company.description = company.short_description
  company.members = normalize_company_members(company.members)
  company.owner = trim(company.owner or "")
  company.faction_id = trim(company.faction_id or company.faction or "")
  company.founded_at = trim(company.founded_at or company.founded or company.created_shadow_time or "")
  company.status = valid_company_status(company.status)
  company.tags = normalize_list(company.tags)
  company.created_at = tonumber(company.created_at) or now()
  company.updated_at = tonumber(company.updated_at) or company.created_at
  return company, false
end

local function normalize_faction(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local faction = copy_table(source)
  faction.id = trim(faction.id or fallback_id or "")
  faction.name = trim(faction.name or faction.faction_name or "")
  if faction.id == "" then
    faction.id = lower(string.gsub(faction.name, "%s+", "-"))
  end
  if faction.id == "" then
    return nil, true
  end
  local legacy_description = trim(faction.description or "")
  faction.short_description = trim(faction.short_description or faction.summary or faction.short or "")
  if faction.short_description == "" then
    faction.short_description = legacy_description
  end
  faction.long_description = trim(faction.long_description or faction.full_description or faction.details or "")
  if faction.long_description == "" then
    faction.long_description = legacy_description
  end
  faction.description = faction.short_description
  faction.founder = trim(faction.founder or faction.owner or "")
  faction.founded_at = trim(faction.founded_at or faction.founded or faction.created_shadow_time or "")
  faction.status = valid_faction_status(faction.status)
  faction.members = normalize_faction_members(faction.members)
  faction.ranks = normalize_list(faction.ranks)
  if #faction.ranks == 0 then
    faction.ranks = { "founder", "deputy", "administrator", "officer", "member", "recruit" }
  end
  faction.companies = normalize_list(faction.companies or faction.company_ids)
  faction.tags = normalize_list(faction.tags)
  faction.created_at = tonumber(faction.created_at) or now()
  faction.updated_at = tonumber(faction.updated_at) or faction.created_at
  return faction, false
end

local normalizers = {
  profiles = normalize_profile,
  messages = normalize_message,
  companies = normalize_company,
  factions = normalize_faction,
}

local function normalize_collection(source, normalizer)
  local result = {}
  local migrated = false
  if type(source) ~= "table" then
    return result, true
  end
  for key, value in pairs(source) do
    local item, item_migrated = normalizer(value, key)
    if item then
      result[tostring(item.id)] = item
      if item_migrated or tostring(key) ~= tostring(item.id) then
        migrated = true
      end
    else
      migrated = true
    end
  end
  return result, migrated
end

local function sorted_values(map)
  local result = {}
  for _, value in pairs(map or {}) do
    table.insert(result, copy_table(value))
  end
  table.sort(result, function(a, b)
    local left = lower(a.name or a.display_name or a.subject or a.id)
    local right = lower(b.name or b.display_name or b.subject or b.id)
    if left == right then
      return tostring(a.id) < tostring(b.id)
    end
    return left < right
  end)
  return result
end

function shadownet_manager.init(root, contacts, logger)
  local self = {
    root = root or "",
    contacts = contacts,
    logger = logger,
    dir = combine(root or "", "data/shadownet"),
    metadata_path = combine(root or "", "data/shadownet/metadata.cfg"),
    paths = {
      profiles = combine(root or "", "data/shadownet/profiles.cfg"),
      messages = combine(root or "", "data/shadownet/messages.cfg"),
      companies = combine(root or "", "data/shadownet/companies.cfg"),
      factions = combine(root or "", "data/shadownet/factions.cfg"),
      permissions = combine(root or "", "data/shadownet/permissions.cfg"),
    },
    data = {
      profiles = {},
      messages = {},
      companies = {},
      factions = {},
      permissions = copy_table(model_templates.permissions),
    },
    metadata = {
      schema_version = SCHEMA_VERSION,
      id_format = model_templates.id_format,
      migrations = {},
    },
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:read_table(path)
    if not fs.exists(path) then
      return nil
    end
    local handle = fs.open(path, "r")
    if not handle then
      return nil
    end
    local content = handle.readAll()
    handle.close()
    local ok, data = pcall(textutils.unserialize, content)
    if ok and type(data) == "table" then
      return data
    end
    return nil
  end

  function self:write_table(path, data)
    self:ensure_dir()
    local handle = fs.open(path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(data or {}))
    handle.close()
    return true
  end

  function self:load_metadata()
    local loaded = self:read_table(self.metadata_path)
    if type(loaded) == "table" then
      self.metadata = loaded
    end
    self.metadata.schema_version = tonumber(self.metadata.schema_version) or SCHEMA_VERSION
    self.metadata.id_format = trim(self.metadata.id_format or model_templates.id_format)
    self.metadata.migrations = type(self.metadata.migrations) == "table" and self.metadata.migrations or {}
    if self.metadata.schema_version < SCHEMA_VERSION then
      table.insert(self.metadata.migrations, {
        from = self.metadata.schema_version,
        to = SCHEMA_VERSION,
        at = now(),
      })
      self.metadata.schema_version = SCHEMA_VERSION
    end
    self:write_table(self.metadata_path, self.metadata)
  end

  function self:load_collection(name)
    local path = self.paths[name]
    local loaded = self:read_table(path)
    if not loaded then
      self.data[name] = {}
      self:write_table(path, self.data[name])
      return true
    end
    local normalized, migrated = normalize_collection(loaded, normalizers[name])
    self.data[name] = normalized
    if migrated then
      self:write_table(path, self.data[name])
    end
    return true
  end

  function self:load_permissions()
    local loaded = self:read_table(self.paths.permissions)
    if type(loaded) == "table" and type(loaded.roles) == "table" then
      self.data.permissions = loaded
    else
      self.data.permissions = copy_table(model_templates.permissions)
    end
    self:write_table(self.paths.permissions, self.data.permissions)
  end

  function self:load()
    self:ensure_dir()
    self:load_metadata()
    self:load_collection("profiles")
    self:load_collection("messages")
    self:load_collection("companies")
    self:load_collection("factions")
    self:load_permissions()
    return true
  end

  function self:save_collection(name)
    return self:write_table(self.paths[name], self.data[name])
  end

  function self:upsert(name, payload)
    local normalizer = normalizers[name]
    if not normalizer then
      return false, "Unbekanntes ShadowNet-Modell."
    end
    local item, err = normalizer(payload or {}, payload and payload.id)
    if not item then
      return false, "Ungueltige ShadowNet-Daten."
    end
    item.updated_at = now()
    self.data[name][tostring(item.id)] = item
    self:save_collection(name)
    return copy_table(item)
  end

  function self:delete(name, id)
    if not self.data[name] then
      return false, "Unbekanntes ShadowNet-Modell."
    end
    local key = tostring(id or "")
    if key == "" or not self.data[name][key] then
      return false, "ShadowNet-Eintrag nicht gefunden."
    end
    self.data[name][key] = nil
    self:save_collection(name)
    return true
  end

  function self:profile(payload)
    return self:upsert("profiles", payload)
  end

  function self:company(payload)
    return self:upsert("companies", payload)
  end

  function self:faction(payload)
    return self:upsert("factions", payload)
  end

  function self:message(payload)
    return self:upsert("messages", payload)
  end

  function self:list(name)
    return sorted_values(self.data[name] or {})
  end

  function self:get(name, id)
    local item = self.data[name] and self.data[name][tostring(id)]
    return item and copy_table(item) or nil
  end

  function self:contact_links()
    local links = {}
    if not self.contacts or not self.contacts.list then
      return links
    end
    for _, contact in ipairs(self.contacts:list()) do
      if trim(contact.shadownet_id) ~= "" or trim(contact.shadownet_name) ~= "" then
        table.insert(links, {
          contact_id = contact.id,
          shadownet_id = contact.shadownet_id,
          shadownet_name = contact.shadownet_name,
          name = contact.name,
        })
      end
    end
    table.sort(links, function(a, b)
      return lower(a.name or a.contact_id) < lower(b.name or b.contact_id)
    end)
    return links
  end

  function self:summary()
    local links = self:contact_links()
    local companies = self:list("companies")
    local factions = self:list("factions")
    local company_member_count = 0
    local faction_company_seen = {}
    local faction_company_count = 0
    for _, company in ipairs(companies) do
      company_member_count = company_member_count + #(company.members or {})
      local faction_id = trim(company.faction_id or "")
      if faction_id ~= "" and not faction_company_seen[lower(company.id)] then
        faction_company_seen[lower(company.id)] = true
        faction_company_count = faction_company_count + 1
      end
    end
    local average_company_members = 0
    if #companies > 0 then
      average_company_members = company_member_count / #companies
    end
    local faction_member_count = 0
    for _, faction in ipairs(factions) do
      faction_member_count = faction_member_count + #(faction.members or {})
      for _, company_id in ipairs(faction.companies or {}) do
        local key = lower(company_id)
        if key ~= "" and not faction_company_seen[key] then
          faction_company_seen[key] = true
          faction_company_count = faction_company_count + 1
        end
      end
    end
    local average_faction_members = 0
    if #factions > 0 then
      average_faction_members = faction_member_count / #factions
    end
    local draft_count = 0
    local archived_count = 0
    local unread_count = 0
    local sent_count = 0
    for _, message in pairs(self.data.messages or {}) do
      if message.status == "draft" or message.folder == "drafts" then
        draft_count = draft_count + 1
      elseif message.status == "archived" or message.folder == "archive" then
        archived_count = archived_count + 1
      elseif message.folder == "sent" then
        sent_count = sent_count + 1
      elseif message.status == "unread" then
        unread_count = unread_count + 1
      end
    end
    return {
      schema_version = self.metadata.schema_version,
      id_format = self.metadata.id_format,
      profile_count = #self:list("profiles"),
      message_count = #self:list("messages"),
      draft_count = draft_count,
      archived_message_count = archived_count,
      unread_message_count = unread_count,
      sent_message_count = sent_count,
      company_count = #companies,
      company_member_count = company_member_count,
      average_company_members = average_company_members,
      faction_count = #factions,
      faction_member_count = faction_member_count,
      faction_company_count = faction_company_count,
      average_faction_members = average_faction_members,
      contact_link_count = #links,
      data_files = {
        metadata = "data/shadownet/metadata.cfg",
        profiles = "data/shadownet/profiles.cfg",
        messages = "data/shadownet/messages.cfg",
        companies = "data/shadownet/companies.cfg",
        factions = "data/shadownet/factions.cfg",
        permissions = "data/shadownet/permissions.cfg",
      },
      network_enabled = false,
      note = "Lokale ShadowNet-Infrastruktur. Keine Netzwerkkommunikation.",
    }
  end

  function self:models()
    return copy_table(model_templates)
  end

  function self:permissions()
    return copy_table(self.data.permissions)
  end

  self:load()
  return self
end

return shadownet_manager
