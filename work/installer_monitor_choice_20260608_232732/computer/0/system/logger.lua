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

function logger.init(root)
  local self = {
    root = root or "",
    log_dir = combine(root or "", "data/logs"),
  }

  function self:ensure()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.log_dir) then
      fs.makeDir(self.log_dir)
    end
  end

  function self:write(kind, message)
    kind = file_by_kind[kind] and kind or "system"
    self:ensure()
    local path = fs.combine(self.log_dir, file_by_kind[kind])
    local handle = fs.open(path, "a")
    if handle then
      handle.writeLine("[" .. timestamp() .. "] " .. tostring(message))
      handle.close()
    end
  end

  function self:boot(message)
    self:write("boot", message)
  end

  function self:info(message)
    self:write("system", message)
  end

  function self:app(message)
    self:write("apps", message)
  end

  function self:error(message)
    self:write("errors", message)
  end

  self:ensure()
  return self
end

return logger
