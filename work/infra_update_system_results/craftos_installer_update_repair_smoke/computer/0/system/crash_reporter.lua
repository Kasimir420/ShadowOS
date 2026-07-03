local crash_reporter = {}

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

function crash_reporter.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/crashes"),
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:create(context)
    self:ensure_dir()
    context = context or {}
    local base_name = "crash_" .. timestamp()
    local file_name = base_name .. ".log"
    local path = fs.combine(self.dir, file_name)
    local index = 1
    while fs.exists(path) do
      file_name = base_name .. "_" .. tostring(index) .. ".log"
      path = fs.combine(self.dir, file_name)
      index = index + 1
    end
    local handle = fs.open(path, "w")
    if not handle then
      return nil, "Crash Report konnte nicht geschrieben werden."
    end
    handle.writeLine("ShadowOS Crash Report")
    handle.writeLine("Zeit: " .. timestamp())
    handle.writeLine("Modul: " .. tostring(context.module or "unbekannt"))
    handle.writeLine("App: " .. tostring(context.app or "unbekannt"))
    handle.writeLine("Fehler: " .. tostring(context.error or "unbekannt"))
    handle.writeLine("Stacktrace:")
    handle.writeLine(tostring(context.stacktrace or context.error or "nicht verfuegbar"))
    handle.close()
    if self.logger then
      self.logger:error("Crash Report erstellt: " .. file_name)
    end
    return path
  end

  function self:list()
    self:ensure_dir()
    local result = {}
    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".log" then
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
    return false, "Crash Report nicht gefunden."
  end

  self:ensure_dir()
  return self
end

return crash_reporter
