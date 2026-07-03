local backup_manager = {}

local default_paths = {
  "data/settings.cfg",
  "data/desktop_icons.cfg",
  "data/app_state.cfg",
  "data/plugin_state.cfg",
  "data/installed_packages.cfg",
  "data/contacts.cfg",
  "data/chat_history.cfg",
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y_%m_%d_%H%M%S")
  if ok and value then
    return value
  end
  return tostring(math.floor(os.clock() * 1000))
end

local function read_file(path)
  if not fs.exists(path) or fs.isDir(path) then
    return nil
  end
  local handle = fs.open(path, "r")
  if not handle then
    return nil
  end
  local content = handle.readAll()
  handle.close()
  return content or ""
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and not fs.exists(dir) then
    fs.makeDir(dir)
  end
  local handle = fs.open(path, "w")
  if not handle then
    return false
  end
  handle.write(content or "")
  handle.close()
  return true
end

function backup_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/backups"),
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:capture(paths)
    local files = {}
    for _, rel_path in ipairs(paths or default_paths) do
      local full_path = combine(self.root, rel_path)
      local content = read_file(full_path)
      if content ~= nil then
        files[rel_path] = content
      end
    end
    return files
  end

  function self:create(kind, reason, paths)
    self:ensure_dir()
    kind = kind or "backup"
    reason = reason or "manuell"
    local base_name = kind .. "_" .. timestamp()
    local file_name = base_name .. ".cfg"
    local path = fs.combine(self.dir, file_name)
    local index = 1
    while fs.exists(path) do
      file_name = base_name .. "_" .. tostring(index) .. ".cfg"
      path = fs.combine(self.dir, file_name)
      index = index + 1
    end
    local payload = {
      kind = kind,
      reason = reason,
      created = timestamp(),
      files = self:capture(paths),
    }
    local handle = fs.open(path, "w")
    if not handle then
      return nil, "Backup konnte nicht geschrieben werden."
    end
    handle.write(textutils.serialize(payload))
    handle.close()
    if self.logger then
      self.logger:info(kind .. " erstellt: " .. file_name .. " (" .. reason .. ")")
    end
    return path
  end

  function self:snapshot(reason, paths)
    return self:create("snapshot", reason, paths)
  end

  function self:read(path)
    local full_path = path
    if not fs.exists(full_path) then
      full_path = fs.combine(self.dir, path)
    end
    local handle = fs.open(full_path, "r")
    if not handle then
      return nil, "Backup nicht gefunden."
    end
    local content = handle.readAll()
    handle.close()
    local ok, payload = pcall(textutils.unserialize, content)
    if ok and type(payload) == "table" and type(payload.files) == "table" then
      return payload
    end
    return nil, "Backup ist ungueltig."
  end

  function self:restore(path)
    local payload, err = self:read(path)
    if not payload then
      return false, err
    end
    for rel_path, content in pairs(payload.files) do
      write_file(combine(self.root, rel_path), content)
    end
    if self.logger then
      self.logger:info("Backup wiederhergestellt: " .. tostring(path))
    end
    return true
  end

  function self:list()
    self:ensure_dir()
    local result = {}
    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".cfg" then
        table.insert(result, {
          name = file_name,
          path = fs.combine(self.dir, file_name),
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name > b.name
    end)
    return result
  end

  function self:delete(name)
    local path = fs.exists(name) and name or fs.combine(self.dir, name)
    if fs.exists(path) and not fs.isDir(path) then
      fs.delete(path)
      return true
    end
    return false, "Backup nicht gefunden."
  end

  self:ensure_dir()
  return self
end

return backup_manager
