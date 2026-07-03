local settings_module = {}

local defaults = {
  version = "0.1.1",
  language = "de",
  ui_scale = "normal",
  theme = "shadow_dark",
  wallpaper = "data/wallpapers/shadowos.nfp",
  username = "user",
  hostname = "shadowos",
  nickname = "Shadow",
  modem_side = "",
  network_autostart = false,
  network_status = "offline",
  login_enabled = false,
  password = "",
  auto_login = true,
  developer_mode = false,
  developer_show_debug = false,
  developer_performance_monitor = true,
  developer_tools_visible = true,
  boot_animation = true,
  boot_animation_duration = 1,
  shutdown_animation = true,
  boot_sound = true,
  shutdown_sound = true,
  lock_sound = true,
  unlock_sound = true,
  system_sound_volume = 1,
  screensaver_enabled = true,
  screensaver = "matrix",
  screensaver_timeout = 0,
  auto_redraw_interval = 1,
  update_channel = "stable",
  minecraft_day = 0,
  default_printer = "",
  desktop_auto_arrange = true,
  desktop_icon_spacing = 12,
  desktop_edit_mode = false,
  taskbar_storage = false,
}

local function copy_defaults()
  local result = {}
  for key, value in pairs(defaults) do
    result[key] = value
  end
  return result
end

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function settings_module.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/settings.cfg"),
    values = copy_defaults(),
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end

    local handle = fs.open(self.path, "r")
    if not handle then
      if self.logger then
        self.logger:error("Einstellungen konnten nicht gelesen werden.")
      end
      return false
    end

    local content = handle.readAll()
    handle.close()

    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.values = copy_defaults()
      for key, value in pairs(loaded) do
        if defaults[key] ~= nil then
          self.values[key] = value
        end
      end
      return true
    end

    if self.logger then
      self.logger:error("Einstellungen sind ungueltig, Standardwerte werden genutzt.")
    end
    self.values = copy_defaults()
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      if self.logger then
        self.logger:error("Einstellungen konnten nicht gespeichert werden.")
      end
      return false
    end
    handle.write(textutils.serialize(self.values))
    handle.close()
    return true
  end

  function self:get(key)
    return self.values[key]
  end

  function self:set(key, value)
    self.values[key] = value
    self:save()
  end

  function self:all()
    local result = {}
    for key, value in pairs(self.values) do
      result[key] = value
    end
    return result
  end

  self:load()
  return self
end

return settings_module
