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
      self.contacts = loaded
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

  function self:update(profile)
    if type(profile) ~= "table" or not profile.id then
      return false
    end
    local id = tostring(profile.id)
    local contact = self.contacts[id] or {}
    contact.id = profile.id
    contact.hostname = profile.hostname or contact.hostname or ("computer-" .. id)
    contact.nickname = profile.nickname or profile.name or contact.nickname or contact.hostname
    contact.status = profile.status or "online"
    contact.last_seen = now()
    self.contacts[id] = contact
    self:save()
    return contact
  end

  function self:set_status(id, status)
    local key = tostring(id)
    local contact = self.contacts[key]
    if contact then
      contact.status = status
      contact.last_seen = now()
      self:save()
    end
  end

  function self:get(id)
    return self.contacts[tostring(id)]
  end

  function self:list()
    local result = {}
    for _, contact in pairs(self.contacts) do
      table.insert(result, contact)
    end
    table.sort(result, function(a, b)
      return tostring(a.nickname) < tostring(b.nickname)
    end)
    return result
  end

  self:load()
  return self
end

return contact_manager
