local chat_history = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y-%m-%d %H:%M:%S")
  if ok and value then
    return value
  end
  return tostring(os.clock())
end

local function copy_list(list)
  local result = {}
  for index, item in ipairs(list or {}) do
    result[index] = item
  end
  return result
end

function chat_history.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/chat_history.cfg"),
    history = {
      direct = {},
      groups = {},
    },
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
      loaded.direct = loaded.direct or {}
      loaded.groups = loaded.groups or {}
      self.history = loaded
      return true
    end
    if self.logger then
      self.logger:error("Chatverlauf ungueltig, leere Historie wird genutzt.")
    end
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.history))
    handle.close()
    return true
  end

  function self:append_direct(peer_id, entry)
    local key = tostring(peer_id)
    self.history.direct[key] = self.history.direct[key] or {}
    entry.time = entry.time or timestamp()
    table.insert(self.history.direct[key], entry)
    if #self.history.direct[key] > 100 then
      table.remove(self.history.direct[key], 1)
    end
    self:save()
  end

  function self:append_group(room, entry)
    room = room or "global"
    self.history.groups[room] = self.history.groups[room] or {}
    entry.time = entry.time or timestamp()
    table.insert(self.history.groups[room], entry)
    if #self.history.groups[room] > 150 then
      table.remove(self.history.groups[room], 1)
    end
    self:save()
  end

  function self:list_direct(peer_id)
    return copy_list(self.history.direct[tostring(peer_id)] or {})
  end

  function self:list_group(room)
    return copy_list(self.history.groups[room or "global"] or {})
  end

  function self:all()
    return self.history
  end

  self:load()
  return self
end

return chat_history
