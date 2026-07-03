local package_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function package_manager.init(root, store, apps, logger)
  local self = {
    root = root or "",
    store = store,
    apps = apps,
    logger = logger,
    installed_path = combine(root or "", "data/installed_packages.cfg"),
    installed = {},
  }

  function self:load()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.installed_path) then
      self:save()
      return
    end
    local handle = fs.open(self.installed_path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.installed = loaded
    end
  end

  function self:save()
    local handle = fs.open(self.installed_path, "w")
    if handle then
      handle.write(textutils.serialize(self.installed))
      handle.close()
    end
  end

  function self:list_store()
    local result = {}
    for _, package in ipairs(self.store:list()) do
      local copy = {}
      for key, value in pairs(package) do
        copy[key] = value
      end
      copy.installed = self.installed[package.id] ~= nil
      table.insert(result, copy)
    end
    return result
  end

  function self:list_installed()
    local result = {}
    for id, item in pairs(self.installed) do
      item.id = id
      table.insert(result, item)
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
    return result
  end

  function self:write_app_metadata(package)
    local meta = package.app
    if type(meta) ~= "table" then
      return false, "Package enthaelt keine App-Metadaten."
    end
    local path = combine(self.root, fs.combine("apps", meta.id .. ".app"))
    local handle = fs.open(path, "w")
    if not handle then
      return false, "App-Metadaten konnten nicht geschrieben werden."
    end
    handle.write(textutils.serialize(meta))
    handle.close()
    return true
  end

  function self:install(id)
    local package = self.store:get(id)
    if not package then
      return false, "Package nicht gefunden."
    end
    if package.type ~= "app" then
      return false, "Package-Typ wird noch nicht unterstuetzt."
    end
    local ok, err = self:write_app_metadata(package)
    if not ok then
      return false, err
    end
    self.installed[id] = {
      name = package.name,
      version = package.version,
      type = package.type,
      app_id = package.app.id,
    }
    self:save()
    self.apps:reload()
    self.apps:enable(package.app.id)
    if self.logger then
      self.logger:write("apps", "Package installiert: " .. id)
    end
    return true
  end

  function self:remove(id)
    local item = self.installed[id]
    if not item then
      return false, "Package ist nicht installiert."
    end
    if item.app_id then
      self.apps:disable(item.app_id)
      local meta_path = combine(self.root, fs.combine("apps", item.app_id .. ".app"))
      if fs.exists(meta_path) then
        fs.delete(meta_path)
      end
      self.apps.state[item.app_id] = nil
      self.apps:save_state()
    end
    self.installed[id] = nil
    self:save()
    self.apps:reload()
    if self.logger then
      self.logger:write("apps", "Package entfernt: " .. id)
    end
    return true
  end

  self:load()
  return self
end

return package_manager
