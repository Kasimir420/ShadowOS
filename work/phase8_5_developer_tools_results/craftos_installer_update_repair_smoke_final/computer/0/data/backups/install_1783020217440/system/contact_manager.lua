local contact_manager = {}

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

local function normalize_tags(value)
  local result = {}
  local seen = {}
  local function add(tag)
    tag = trim(tag)
    if tag ~= "" then
      local key = lower(tag)
      if not seen[key] then
        table.insert(result, tag)
        seen[key] = true
      end
    end
  end

  if type(value) == "table" then
    for _, tag in ipairs(value) do
      add(tag)
    end
  elseif type(value) == "string" then
    for tag in string.gmatch(value, "([^,;]+)") do
      add(tag)
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function tags_to_text(tags)
  return table.concat(normalize_tags(tags), ", ")
end

local function normalize_contact(source, fallback_id)
  if type(source) ~= "table" then
    return nil
  end
  local contact = copy_table(source)
  local id = trim(contact.id or fallback_id or "")
  if id == "" then
    return nil
  end

  contact.id = id
  contact.name = trim(contact.name or contact.nickname or contact.hostname or ("Kontakt " .. id))
  contact.nickname = trim(contact.nickname or contact.spitzname or "")
  contact.description = trim(contact.description or contact.beschreibung or contact.summary or contact.note or contact.notiz or "")
  contact.notes = tostring(contact.notes or contact.notizen or contact.note or contact.notiz or "")
  contact.location = trim(contact.location or contact.standort or "")
  contact.faction = trim(contact.faction or contact.fraktion or "")
  contact.company = trim(contact.company or contact.firma or "")
  contact.phone = trim(contact.phone or contact.telefon or contact.telephone or "")
  contact.email = trim(contact.email or contact.mail or "")
  contact.hostname = trim(contact.hostname or "")
  contact.shadownet_id = trim(contact.shadownet_id or contact.shadowNetId or contact.shadow_id or "")
  contact.shadownet_name = trim(contact.shadownet_name or contact.shadowNetName or contact.shadow_name or "")
  contact.status = trim(contact.status or "local")
  contact.tags = normalize_tags(contact.tags)
  contact.created_at = tonumber(contact.created_at) or now()
  contact.updated_at = tonumber(contact.updated_at) or contact.created_at
  if contact.last_seen ~= nil then
    contact.last_seen = tonumber(contact.last_seen) or contact.updated_at
  end
  return contact
end

local function sort_contacts(a, b)
  local left = lower(a.name ~= "" and a.name or a.nickname or a.hostname or a.id)
  local right = lower(b.name ~= "" and b.name or b.nickname or b.hostname or b.id)
  if left == right then
    return tostring(a.id) < tostring(b.id)
  end
  return left < right
end

local function matches(contact, query)
  query = lower(trim(query))
  if query == "" then
    return true
  end
  local haystack = lower(table.concat({
    contact.name,
    contact.nickname,
    contact.company,
    contact.faction,
    contact.description,
    contact.hostname,
    contact.shadownet_id,
    contact.shadownet_name,
    tags_to_text(contact.tags),
  }, " "))
  return string.find(haystack, query, 1, true) ~= nil
end

function contact_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/contacts.cfg"),
    contacts = {},
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:normalize_all(loaded)
    local normalized = {}
    if type(loaded) ~= "table" then
      return normalized, false
    end
    local migrated = false
    for key, value in pairs(loaded) do
      local contact = normalize_contact(value, key)
      if contact then
        normalized[tostring(contact.id)] = contact
        if type(key) == "number" or tostring(key) ~= tostring(contact.id) then
          migrated = true
        end
      else
        migrated = true
      end
    end
    return normalized, migrated
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      local normalized, migrated = self:normalize_all(loaded)
      self.contacts = normalized
      if migrated then
        self:save()
      end
      return true
    end
    if self.logger then
      self.logger:error("Kontakte ungueltig, leere Kontaktliste wird genutzt.")
    end
    self.contacts = {}
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.contacts))
    handle.close()
    return true
  end

  function self:new_id()
    local base = "local-" .. tostring(now())
    local id = base
    local index = 1
    while self.contacts[id] do
      index = index + 1
      id = base .. "-" .. tostring(index)
    end
    return id
  end

  function self:create(profile)
    profile = type(profile) == "table" and copy_table(profile) or {}
    profile.id = trim(profile.id or "")
    if profile.id == "" then
      profile.id = self:new_id()
    end
    profile.status = profile.status or "local"
    profile.created_at = now()
    profile.updated_at = profile.created_at
    local contact = normalize_contact(profile, profile.id)
    if not contact or trim(contact.name) == "" then
      return false, "Name fehlt."
    end
    self.contacts[tostring(contact.id)] = contact
    self:save()
    return contact
  end

  function self:save_contact(id, profile)
    id = trim(id or profile and profile.id or "")
    if id == "" then
      return false, "Kontakt-ID fehlt."
    end
    local existing = self.contacts[id] or {}
    local merged = copy_table(existing)
    for key, value in pairs(profile or {}) do
      merged[key] = value
    end
    merged.id = id
    merged.created_at = existing.created_at or merged.created_at or now()
    merged.updated_at = now()
    local contact = normalize_contact(merged, id)
    if not contact or trim(contact.name) == "" then
      return false, "Name fehlt."
    end
    self.contacts[id] = contact
    self:save()
    return contact
  end

  function self:update(profile)
    if type(profile) ~= "table" or not profile.id then
      return false
    end
    local id = tostring(profile.id)
    local contact = self.contacts[id] or {}
    contact.id = id
    contact.hostname = profile.hostname or contact.hostname or ("computer-" .. id)
    contact.name = profile.name or contact.name or profile.nickname or contact.nickname or contact.hostname
    contact.nickname = profile.nickname or profile.name or contact.nickname or contact.name or contact.hostname
    contact.status = profile.status or "online"
    contact.shadownet_id = profile.shadownet_id or contact.shadownet_id or id
    contact.shadownet_name = profile.shadownet_name or contact.shadownet_name or contact.hostname
    contact.source = "network"
    contact.last_seen = now()
    contact.updated_at = contact.last_seen
    contact.created_at = contact.created_at or contact.updated_at
    self.contacts[id] = normalize_contact(contact, id)
    self:save()
    return self.contacts[id]
  end

  function self:set_status(id, status)
    local key = tostring(id)
    local contact = self.contacts[key]
    if contact then
      contact.status = trim(status or "unknown")
      contact.last_seen = now()
      contact.updated_at = contact.last_seen
      self:save()
    end
  end

  function self:delete(id)
    local key = tostring(id)
    if not self.contacts[key] then
      return false, "Kontakt nicht gefunden."
    end
    self.contacts[key] = nil
    self:save()
    return true
  end

  function self:get(id)
    local contact = self.contacts[tostring(id)]
    return contact and copy_table(contact) or nil
  end

  function self:list()
    local result = {}
    for _, contact in pairs(self.contacts) do
      table.insert(result, copy_table(contact))
    end
    table.sort(result, sort_contacts)
    return result
  end

  function self:search(query)
    local result = {}
    for _, contact in ipairs(self:list()) do
      if matches(contact, query) then
        table.insert(result, contact)
      end
    end
    return result
  end

  function self:count()
    local count = 0
    for _ in pairs(self.contacts) do
      count = count + 1
    end
    return count
  end

  function self:tags()
    local seen = {}
    local result = {}
    for _, contact in pairs(self.contacts) do
      for _, tag in ipairs(contact.tags or {}) do
        local key = lower(tag)
        if not seen[key] then
          seen[key] = true
          table.insert(result, tag)
        end
      end
    end
    table.sort(result, function(a, b)
      return lower(a) < lower(b)
    end)
    return result
  end

  self:load()
  return self
end

return contact_manager
