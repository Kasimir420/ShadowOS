local app_store = {}

local default_packages = {
  {
    id = "notes_demo",
    name = "Notizen Demo",
    version = "0.1.1",
    author = "ShadowOS",
    description = "Demo-Paket fuer die lokale Notizen-App.",
    type = "app",
    app = {
      id = "notes_demo",
      name = "Notizen Demo",
      version = "0.1.1",
      author = "ShadowOS",
      description = "Demo-App auf Basis der Notizen-App.",
      icon = "N",
      entry = "apps/notes.lua",
      category = "tools",
      permissions = {
        "filesystem",
        "notifications",
      },
    },
  },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function app_store.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/app_store.cfg"),
    packages = {},
  }

  function self:ensure_default()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.path) then
      local handle = fs.open(self.path, "w")
      if handle then
        handle.write(textutils.serialize(default_packages))
        handle.close()
      end
    end
  end

  function self:load()
    self:ensure_default()
    local handle = fs.open(self.path, "r")
    if not handle then
      self.packages = default_packages
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.packages = loaded
      return true
    end
    self.packages = default_packages
    if self.logger then
      self.logger:error("App Store ungueltig, Standardstore wird genutzt.")
    end
    return false
  end

  function self:list()
    local result = {}
    for _, package in ipairs(self.packages) do
      table.insert(result, package)
    end
    return result
  end

  function self:get(id)
    for _, package in ipairs(self.packages) do
      if package.id == id then
        return package
      end
    end
    return nil
  end

  self:load()
  return self
end

return app_store
