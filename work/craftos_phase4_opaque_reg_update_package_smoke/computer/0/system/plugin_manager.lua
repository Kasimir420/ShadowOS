local plugin_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function ends_with(text, suffix)
  return string.sub(text, -#suffix) == suffix
end

function plugin_manager.init(root, apps, logger, safe_mode)
  local self = {
    root = root or "",
    apps = apps,
    logger = logger,
    dir = combine(root or "", "plugins"),
    state_path = combine(root or "", "data/plugin_state.cfg"),
    plugins = {},
    state = {},
    commands = {},
    widgets = {},
    safe_mode = safe_mode == true,
  }

  function self:ensure_dirs()
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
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
    local handle = fs.open(self.state_path, "w")
    if handle then
      handle.write(textutils.serialize(self.state))
      handle.close()
    end
  end

  function self:validate(plugin)
    if type(plugin) ~= "table" then
      return false, "Plugin ist keine Tabelle."
    end
    for _, key in ipairs({ "id", "name", "version", "author", "description" }) do
      if type(plugin[key]) ~= "string" or plugin[key] == "" then
        return false, "Pflichtfeld fehlt: " .. key
      end
    end
    if not string.match(plugin.id, "^[a-z0-9_]+$") then
      return false, "Plugin-ID ist ungueltig."
    end
    plugin.apps = plugin.apps or {}
    plugin.commands = plugin.commands or {}
    plugin.widgets = plugin.widgets or {}
    plugin.themes = plugin.themes or {}
    return true
  end

  function self:read_plugin(path)
    local handle = fs.open(path, "r")
    if not handle then
      return nil, "Plugin-Datei nicht lesbar."
    end
    local content = handle.readAll()
    handle.close()
    local ok, plugin = pcall(textutils.unserialize, content)
    if not ok then
      return nil, "Plugin konnte nicht gelesen werden."
    end
    local valid, err = self:validate(plugin)
    if not valid then
      return nil, err
    end
    return plugin
  end

  function self:apply_plugin(plugin)
    for _, app in ipairs(plugin.apps) do
      local ok, err = pcall(function()
        return self.apps:register_plugin_app(plugin.id, app)
      end)
      if not ok and self.logger then
        self.logger:error("Plugin-App fehlgeschlagen: " .. plugin.id .. " " .. tostring(err))
      end
    end
    for _, command in ipairs(plugin.commands) do
      table.insert(self.commands, {
        plugin_id = plugin.id,
        name = command.name,
        description = command.description,
      })
    end
    for _, widget in ipairs(plugin.widgets) do
      table.insert(self.widgets, {
        plugin_id = plugin.id,
        name = widget.name,
        description = widget.description,
      })
    end
  end

  function self:load()
    self.plugins = {}
    self.commands = {}
    self.widgets = {}
    self:load_state()
    for _, file_name in ipairs(fs.list(self.dir)) do
      if ends_with(file_name, ".cfg") then
        local plugin, err = self:read_plugin(fs.combine(self.dir, file_name))
        if plugin then
          local saved = self.state[plugin.id]
          plugin.active = saved and saved.active == true or plugin.active == true
          self.plugins[plugin.id] = plugin
          if plugin.active and not self.safe_mode then
            self:apply_plugin(plugin)
          end
        elseif self.logger then
          self.logger:error("Plugin ungueltig: " .. file_name .. " " .. tostring(err))
        end
      end
    end
    self:save_state()
  end

  function self:list()
    local result = {}
    for _, plugin in pairs(self.plugins) do
      table.insert(result, plugin)
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
    return result
  end

  function self:get(id)
    return self.plugins[id]
  end

  function self:enable(id)
    if not self.plugins[id] then
      return false, "Plugin nicht gefunden."
    end
    self.state[id] = {
      active = true,
    }
    self:save_state()
    self.apps:reload()
    self:load()
    return true
  end

  function self:disable(id)
    if not self.plugins[id] then
      return false, "Plugin nicht gefunden."
    end
    self.state[id] = {
      active = false,
    }
    self:save_state()
    self.apps:reload()
    self:load()
    return true
  end

  function self:list_commands()
    return self.commands
  end

  function self:list_widgets()
    return self.widgets
  end

  self:ensure_dirs()
  self:load()
  return self
end

return plugin_manager
