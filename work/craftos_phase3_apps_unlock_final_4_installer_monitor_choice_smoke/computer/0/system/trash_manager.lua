local trash_manager = {}

local protected_paths = {
  ["boot.lua"] = true,
  ["startup"] = true,
  ["startup.lua"] = true,
  ["system"] = true,
  ["lib"] = true,
  ["apps"] = true,
  ["plugins"] = true,
  ["data/settings.cfg"] = true,
  ["data/monitor_layout.cfg"] = true,
  ["data/trash"] = true,
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function normalize(path)
  path = tostring(path or "")
  if string.sub(path, 1, 1) == "/" then
    path = string.sub(path, 2)
  end
  return fs.combine("", path)
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y%m%d_%H%M%S")
  if ok and value then
    return value
  end
  return tostring(math.floor(os.clock() * 1000))
end

local function safe_name(path)
  local name = fs.getName(path)
  name = string.gsub(name, "[^%w%._%-]", "_")
  if name == "" then
    name = "datei"
  end
  return name
end

function trash_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/trash"),
    index_path = combine(root or "", "data/trash/index.cfg"),
    entries = {},
  }

  function self:ensure_dir()
    local data_dir = combine(self.root, "data")
    if not fs.exists(data_dir) then
      fs.makeDir(data_dir)
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:load()
    self:ensure_dir()
    if not fs.exists(self.index_path) then
      self.entries = {}
      self:save()
      return true
    end
    local handle = fs.open(self.index_path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.entries = loaded
      return true
    end
    self.entries = {}
    self:save()
    return false
  end

  function self:save()
    self:ensure_dir()
    local handle = fs.open(self.index_path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.entries))
    handle.close()
    return true
  end

  function self:is_protected(path)
    path = normalize(path)
    if path == "" then
      return true
    end
    for protected in pairs(protected_paths) do
      if path == protected or string.sub(path, 1, #protected + 1) == protected .. "/" then
        return true
      end
    end
    return false
  end

  function self:list()
    self:load()
    local result = {}
    for _, entry in ipairs(self.entries) do
      if fs.exists(entry.trash_path) then
        local item = {}
        for key, value in pairs(entry) do
          item[key] = value
        end
        table.insert(result, item)
      end
    end
    table.sort(result, function(a, b)
      return tostring(a.deleted_at) > tostring(b.deleted_at)
    end)
    return result
  end

  function self:move(path)
    self:load()
    local rel_path = normalize(path)
    local full_path = combine(self.root, rel_path)
    if rel_path == "" or not fs.exists(full_path) then
      return false, "Datei nicht gefunden."
    end
    if fs.isDir(full_path) then
      return false, "Ordner werden noch nicht in den Papierkorb verschoben."
    end
    if self:is_protected(rel_path) then
      return false, "Systemdatei ist geschuetzt."
    end

    local base = timestamp() .. "_" .. safe_name(rel_path)
    local trash_path = fs.combine(self.dir, base)
    local index = 1
    while fs.exists(trash_path) do
      trash_path = fs.combine(self.dir, base .. "_" .. tostring(index))
      index = index + 1
    end

    fs.move(full_path, trash_path)
    table.insert(self.entries, {
      original_path = rel_path,
      trash_path = trash_path,
      name = fs.getName(rel_path),
      deleted_at = timestamp(),
    })
    self:save()
    if self.logger then
      self.logger:info("Datei in Papierkorb verschoben: " .. rel_path)
    end
    return true
  end

  function self:restore(trash_path)
    self:load()
    for index, entry in ipairs(self.entries) do
      if entry.trash_path == trash_path or entry.name == trash_path then
        if not fs.exists(entry.trash_path) then
          table.remove(self.entries, index)
          self:save()
          return false, "Papierkorb-Datei fehlt."
        end
        local target = combine(self.root, normalize(entry.original_path))
        if fs.exists(target) then
          return false, "Zieldatei existiert bereits."
        end
        local dir = fs.getDir(target)
        if dir and dir ~= "" and not fs.exists(dir) then
          fs.makeDir(dir)
        end
        fs.move(entry.trash_path, target)
        table.remove(self.entries, index)
        self:save()
        if self.logger then
          self.logger:info("Datei aus Papierkorb wiederhergestellt: " .. tostring(entry.original_path))
        end
        return true
      end
    end
    return false, "Papierkorb-Eintrag nicht gefunden."
  end

  function self:empty()
    self:load()
    for _, entry in ipairs(self.entries) do
      if entry.trash_path and fs.exists(entry.trash_path) then
        fs.delete(entry.trash_path)
      end
    end
    self.entries = {}
    self:save()
    if self.logger then
      self.logger:info("Papierkorb geleert.")
    end
    return true
  end

  self:load()
  return self
end

return trash_manager
