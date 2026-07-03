local logger = {}

local file_by_kind = {
  boot = "boot.log",
  system = "system.log",
  network = "network.log",
  apps = "apps.log",
  errors = "errors.log",
}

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
  return string.format("uptime %.2f", os.clock())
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
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path) and safe_is_dir(path)
end

local function safe_delete(path)
  if not safe_exists(path) then
    return true
  end
  local ok = pcall(fs.delete, path)
  return ok
end

local function safe_move(source, target)
  if not safe_exists(source) then
    return true
  end
  safe_delete(target)
  local ok = pcall(fs.move, source, target)
  return ok
end

local function safe_size(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return 0
  end
  local ok, size = pcall(fs.getSize, path)
  if ok and type(size) == "number" then
    return size
  end
  return 0
end

local function includes_space_error(value)
  local text = string.lower(tostring(value or ""))
  return string.find(text, "space", 1, true) ~= nil
    or string.find(text, "speicher", 1, true) ~= nil
end

function logger.init(root)
  local self = {
    root = root or "",
    log_dir = combine(root or "", "data/logs"),
    max_size = 8192,
    max_files = 3,
    min_free_space = 4096,
    warning_free_space = 16384,
    disabled = false,
    disabled_reason = nil,
    low_space = false,
    last_error = nil,
  }

  function self:ensure()
    if not safe_make_dir(combine(self.root, "data")) then
      return false, "Datenordner konnte nicht erstellt werden."
    end
    if not safe_make_dir(self.log_dir) then
      return false, "Logordner konnte nicht erstellt werden."
    end
    return true
  end

  function self:free_space()
    if not fs.getFreeSpace then
      return nil
    end
    local probe = self.root ~= "" and self.root or "/"
    local ok, value = pcall(fs.getFreeSpace, probe)
    if ok and type(value) == "number" then
      return value
    end
    return nil
  end

  function self:disable(reason)
    self.disabled = true
    self.disabled_reason = tostring(reason or "Logging deaktiviert.")
    self.last_error = self.disabled_reason
    return false, self.disabled_reason
  end

  function self:check_space()
    local free = self:free_space()
    if type(free) ~= "number" then
      self.low_space = false
      return true, free
    end
    self.low_space = free <= self.warning_free_space
    if free <= self.min_free_space then
      self:purge_rotated_logs()
      free = self:free_space() or free
      self.low_space = free <= self.warning_free_space
    end
    return free > self.min_free_space, free
  end

  function self:purge_rotated_logs()
    for _, file_name in pairs(file_by_kind) do
      local path = fs.combine(self.log_dir, file_name)
      for index = self.max_files, 1, -1 do
        safe_delete(path .. "." .. tostring(index))
      end
    end
  end

  function self:rotate(path)
    if self.max_size <= 0 or safe_size(path) < self.max_size then
      return true
    end
    for index = self.max_files, 1, -1 do
      local target = path .. "." .. tostring(index)
      if index == self.max_files then
        safe_delete(target)
      else
        safe_move(path .. "." .. tostring(index), target)
      end
    end
    return safe_move(path, path .. ".1")
  end

  function self:write(kind, message)
    if self.disabled then
      return false, self.disabled_reason
    end
    kind = file_by_kind[kind] and kind or "system"
    local ok_ensure, ensure_err = self:ensure()
    if not ok_ensure then
      self.last_error = ensure_err
      return false, ensure_err
    end
    local ok_space, free = self:check_space()
    if not ok_space then
      return self:disable("Speicher voll oder fast voll: Logging deaktiviert (" .. tostring(free) .. " Bytes frei).")
    end
    local path = fs.combine(self.log_dir, file_by_kind[kind])
    self:rotate(path)

    local ok_open, handle_or_err = pcall(fs.open, path, "a")
    if not ok_open or not handle_or_err then
      if includes_space_error(handle_or_err) then
        return self:disable("Logdatei konnte wegen Speichermangel nicht geoeffnet werden.")
      end
      self.last_error = tostring(handle_or_err or "Logdatei konnte nicht geoeffnet werden.")
      return false, self.last_error
    end

    local handle = handle_or_err
    local line = "[" .. timestamp() .. "] " .. tostring(message)
    local ok_write, write_err = pcall(function()
      handle.writeLine(line)
    end)
    local ok_close, close_err = pcall(function()
      handle.close()
    end)
    if not ok_write or not ok_close then
      local err = write_err or close_err or "Logdatei konnte nicht geschrieben werden."
      if includes_space_error(err) then
        return self:disable("Log-Schreiben wegen Speichermangel deaktiviert.")
      end
      self.last_error = tostring(err)
      return false, self.last_error
    end

    if safe_size(path) >= self.max_size then
      self:rotate(path)
    end
    return true
  end

  function self:status()
    return {
      disabled = self.disabled,
      disabled_reason = self.disabled_reason,
      last_error = self.last_error,
      low_space = self.low_space,
      free_space = self:free_space(),
      max_size = self.max_size,
      max_files = self.max_files,
    }
  end

  function self:reopen()
    self.disabled = false
    self.disabled_reason = nil
    self.last_error = nil
    return true
  end

  function self:network(message)
    self:write("network", message)
  end

  function self:app(message)
    self:write("apps", message)
  end

  function self:error(message)
    self:write("errors", message)
  end

  function self:boot(message)
    self:write("boot", message)
  end

  function self:info(message)
    self:write("system", message)
  end

  if not self:ensure() then
    self:disable("Logordner nicht verfuegbar.")
  else
    self:check_space()
  end
  return self
end

return logger
