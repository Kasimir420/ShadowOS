local backup_manager = {}

local default_paths = {
  "data/settings.cfg",
  "data/desktop_icons.cfg",
  "data/app_state.cfg",
  "data/plugin_state.cfg",
  "data/installed_packages.cfg",
  "data/contacts.cfg",
  "data/chat_history.cfg",
  "data/shadownet/metadata.cfg",
  "data/shadownet/profiles.cfg",
  "data/shadownet/messages.cfg",
  "data/shadownet/companies.cfg",
  "data/shadownet/factions.cfg",
  "data/shadownet/permissions.cfg",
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

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function safe_make_dir(path)
  if not path or path == "" or path == "." then
    return true
  end
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    safe_make_dir(parent)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path) and safe_is_dir(path)
end

local function safe_list(path)
  if not safe_exists(path) or not safe_is_dir(path) then
    return {}
  end
  local ok, result = pcall(fs.list, path)
  if ok and type(result) == "table" then
    return result
  end
  return {}
end

local function safe_delete(path)
  if not safe_exists(path) then
    return true
  end
  local ok = pcall(fs.delete, path)
  return ok
end

local function free_space(root)
  if not fs.getFreeSpace then
    return nil
  end
  local probe = root ~= "" and root or "/"
  local ok, value = pcall(fs.getFreeSpace, probe)
  if ok and type(value) == "number" then
    return value
  end
  return nil
end

local function read_file(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return nil
  end
  local ok_open, handle = pcall(fs.open, path, "r")
  if not ok_open or not handle then
    return nil
  end
  local ok_read, content = pcall(function()
    return handle.readAll()
  end)
  pcall(function()
    handle.close()
  end)
  if ok_read then
    return content or ""
  end
  return nil
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not safe_make_dir(dir) then
    return false, "Zielordner konnte nicht erstellt werden."
  end
  local ok_open, handle = pcall(fs.open, path, "w")
  if not ok_open or not handle then
    return false, "Datei konnte nicht geoeffnet werden."
  end
  local ok_write, write_err = pcall(function()
    handle.write(content or "")
  end)
  local ok_close, close_err = pcall(function()
    handle.close()
  end)
  if ok_write and ok_close then
    return true
  end
  safe_delete(path)
  return false, tostring(write_err or close_err or "Datei konnte nicht geschrieben werden.")
end

local function starts_with(value, prefix)
  return string.sub(value, 1, #prefix) == prefix
end

function backup_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/backups"),
    max_snapshots = 24,
    max_backups = 12,
    min_free_space = 8192,
    last_error = nil,
  }

  function self:ensure_dir()
    if not safe_make_dir(combine(self.root, "data")) then
      return false, "Datenordner konnte nicht erstellt werden."
    end
    if not safe_make_dir(self.dir) then
      return false, "Backupordner konnte nicht erstellt werden."
    end
    return true
  end

  function self:storage_ok()
    local free = free_space(self.root)
    if type(free) ~= "number" then
      return true, free
    end
    return free > self.min_free_space, free
  end

  function self:log_info(message)
    if self.logger and self.logger.info then
      pcall(function()
        self.logger:info(message)
      end)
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

  function self:list_kind(kind)
    local result = {}
    if not self:ensure_dir() then
      return result
    end
    local prefix = tostring(kind or "backup") .. "_"
    for _, file_name in ipairs(safe_list(self.dir)) do
      local path = fs.combine(self.dir, file_name)
      if starts_with(file_name, prefix) and string.sub(file_name, -4) == ".cfg" and not safe_is_dir(path) then
        table.insert(result, {
          name = file_name,
          path = path,
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name > b.name
    end)
    return result
  end

  function self:prune(kind, max_keep)
    local entries = self:list_kind(kind)
    local deleted = 0
    max_keep = tonumber(max_keep) or 0
    if max_keep <= 0 then
      return deleted
    end
    for index = max_keep + 1, #entries do
      if safe_delete(entries[index].path) then
        deleted = deleted + 1
      end
    end
    return deleted
  end

  function self:prune_all()
    self:prune("snapshot", self.max_snapshots)
    self:prune("backup", self.max_backups)
  end

  function self:create(kind, reason, paths)
    kind = kind or "backup"
    reason = reason or "manuell"
    local ok_dir, dir_err = self:ensure_dir()
    if not ok_dir then
      self.last_error = dir_err
      return nil, dir_err
    end

    local max_keep = kind == "snapshot" and self.max_snapshots or self.max_backups
    self:prune(kind, max_keep)
    local ok_space, free = self:storage_ok()
    if not ok_space then
      self:prune("snapshot", math.max(4, math.floor(self.max_snapshots / 2)))
      ok_space, free = self:storage_ok()
    end
    if not ok_space then
      local err = "Speicher fast voll: " .. tostring(free) .. " Bytes frei. " .. kind .. " ausgelassen."
      self.last_error = err
      self:log_info(err)
      return nil, err
    end

    local base_name = kind .. "_" .. timestamp()
    local file_name = base_name .. ".cfg"
    local path = fs.combine(self.dir, file_name)
    local index = 1
    while safe_exists(path) do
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
    local serialized = textutils.serialize(payload)
    local ok_write, write_err = write_file(path, serialized)
    if not ok_write then
      self.last_error = write_err
      self:log_info(kind .. " konnte nicht geschrieben werden: " .. tostring(write_err))
      return nil, write_err
    end
    self:prune(kind, max_keep)
    self:log_info(kind .. " erstellt: " .. file_name .. " (" .. reason .. ")")
    return path
  end

  function self:snapshot(reason, paths)
    return self:create("snapshot", reason, paths)
  end

  function self:read(path)
    local full_path = path
    if not safe_exists(full_path) then
      full_path = fs.combine(self.dir, path)
    end
    local content = read_file(full_path)
    if not content then
      return nil, "Backup nicht gefunden."
    end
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
      local ok_write, write_err = write_file(combine(self.root, rel_path), content)
      if not ok_write then
        return false, write_err
      end
    end
    self:log_info("Backup wiederhergestellt: " .. tostring(path))
    return true
  end

  function self:list()
    if not self:ensure_dir() then
      return {}
    end
    local result = {}
    for _, file_name in ipairs(safe_list(self.dir)) do
      local path = fs.combine(self.dir, file_name)
      if string.sub(file_name, -4) == ".cfg" and not safe_is_dir(path) then
        table.insert(result, {
          name = file_name,
          path = path,
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name > b.name
    end)
    return result
  end

  function self:delete(name)
    local path = safe_exists(name) and name or fs.combine(self.dir, name)
    if safe_exists(path) and not safe_is_dir(path) then
      if safe_delete(path) then
        return true
      end
      return false, "Backup konnte nicht geloescht werden."
    end
    return false, "Backup nicht gefunden."
  end

  self:ensure_dir()
  return self
end

return backup_manager
