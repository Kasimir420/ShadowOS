local app_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function ends_with(text, suffix)
  return string.sub(text, -#suffix) == suffix
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    result[key] = value
  end
  return result
end

local categories = {
  "system",
  "network",
  "tools",
  "games",
  "media",
  "development",
}

function app_manager.init(root, permissions, logger, settings)
  local self = {
    root = root or "",
    permissions = permissions,
    logger = logger,
    settings = settings,
    dir = combine(root or "", "apps"),
    state_path = combine(root or "", "data/app_state.cfg"),
    apps = {},
    state = {},
    plugin_apps = {},
  }

  function self:ensure_dirs()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:load_state()
    self:ensure_dirs()
    if not fs.exists(self.state_path) then
      self:save_state()
      return
    end
    local handle = fs.open(self.state_path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.state = loaded
    end
  end

  function self:save_state()
    self:ensure_dirs()
    local handle = fs.open(self.state_path, "w")
    if handle then
      handle.write(textutils.serialize(self.state))
      handle.close()
    end
  end

  function self:validate_metadata(meta)
    if type(meta) ~= "table" then
      return false, "Metadaten sind keine Tabelle."
    end
    local required = { "id", "name", "version", "author", "description", "icon", "entry" }
    for _, key in ipairs(required) do
      if type(meta[key]) ~= "string" or meta[key] == "" then
        return false, "Pflichtfeld fehlt: " .. key
      end
    end
    if not string.match(meta.id, "^[a-z0-9_]+$") then
      return false, "App-ID ist ungueltig: " .. tostring(meta.id)
    end
    local valid_permissions, invalid = self.permissions:validate(meta.permissions)
    meta.permissions = valid_permissions
    if #invalid > 0 and self.logger then
      self.logger:write("apps", "Unbekannte Rechte bei " .. meta.id .. ": " .. table.concat(invalid, ","))
    end
    return true
  end

  function self:read_metadata(path)
    local handle = fs.open(path, "r")
    if not handle then
      return nil, "Datei konnte nicht gelesen werden."
    end
    local content = handle.readAll()
    handle.close()
    local ok, meta = pcall(textutils.unserialize, content)
    if not ok then
      return nil, "Metadaten konnten nicht gelesen werden."
    end
    local valid, err = self:validate_metadata(meta)
    if not valid then
      return nil, err
    end
    return meta
  end

  function self:register(meta, source)
    local app = copy_table(meta)
    app.category = app.category or "tools"
    local saved = self.state[app.id]
    if saved and saved.active ~= nil then
      app.active = saved.active
    else
      app.active = meta.active ~= false
    end
    app.source = source or "local"
    self.apps[app.id] = app
    if not self.state[app.id] then
      self.state[app.id] = {
        active = app.active,
        installed = true,
      }
    end
  end

  function self:scan_local_apps()
    self.apps = {}
    self:ensure_dirs()
    for _, file_name in ipairs(fs.list(self.dir)) do
      if ends_with(file_name, ".app") then
        local path = fs.combine(self.dir, file_name)
        local meta, err = self:read_metadata(path)
        if meta then
          self:register(meta, "local")
        elseif self.logger then
          self.logger:error("App-Metadaten ungueltig: " .. file_name .. " " .. tostring(err))
        end
      end
    end
    self:save_state()
  end

  function self:reload()
    self:load_state()
    self:scan_local_apps()
  end

  function self:get(id)
    return self.apps[id]
  end

  function self:is_developer_enabled()
    return self.settings and self.settings.get and self.settings:get("developer_mode") == true
  end

  function self:is_visible(app)
    if not app then
      return false
    end
    if app.requires_developer == true then
      if not self:is_developer_enabled() then
        return false
      end
      if self.settings and self.settings.get and self.settings:get("developer_tools_visible") == false then
        return false
      end
    end
    return true
  end

  function self:list(include_disabled)
    local result = {}
    for _, app in pairs(self.apps) do
      if self:is_visible(app) and (include_disabled or app.active) then
        table.insert(result, app)
      end
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
    return result
  end

  function self:categories()
    local result = {}
    for _, category in ipairs(categories) do
      table.insert(result, category)
    end
    return result
  end

  function self:search(query, category, include_disabled)
    query = string.lower(tostring(query or ""))
    category = tostring(category or "all")
    local result = {}
    for _, app in ipairs(self:list(include_disabled)) do
      local haystack = string.lower(table.concat({
        tostring(app.id or ""),
        tostring(app.name or ""),
        tostring(app.description or ""),
        tostring(app.category or ""),
      }, " "))
      local category_ok = category == "all" or category == "" or app.category == category
      local query_ok = query == "" or string.find(haystack, query, 1, true) ~= nil
      if category_ok and query_ok then
        table.insert(result, app)
      end
    end
    return result
  end

  function self:enable(id)
    local app = self.apps[id]
    if not app then
      return false, "App nicht gefunden."
    end
    app.active = true
    self.state[id] = self.state[id] or {}
    self.state[id].active = true
    self.state[id].installed = true
    self:save_state()
    return true
  end

  function self:disable(id)
    local app = self.apps[id]
    if not app then
      return false, "App nicht gefunden."
    end
    app.active = false
    self.state[id] = self.state[id] or {}
    self.state[id].active = false
    self.state[id].installed = true
    self:save_state()
    return true
  end

  function self:has_permission(id, permission)
    return self.permissions:has(self.apps[id], permission)
  end

  function self:register_plugin_app(plugin_id, meta)
    local valid, err = self:validate_metadata(meta)
    if not valid then
      return false, err
    end
    meta.plugin_id = plugin_id
    self:register(meta, "plugin")
    self.plugin_apps[meta.id] = plugin_id
    return true
  end

  self:reload()
  return self
end

return app_manager
