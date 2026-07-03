local kernel_module = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function kernel_module.boot(options)
  options = options or {}

  local self = {
    name = "ShadowOS",
    version = "0.1.0",
    root = options.root or "",
    modules = {},
    running = false,
    test_mode = options.test_mode or false,
  }

  function self:path(path)
    return combine(self.root, path)
  end

  function self:load(path)
    if self.modules[path] then
      return self.modules[path]
    end
    local full_path = self:path(path)
    if not fs.exists(full_path) then
      error("Modul nicht gefunden: " .. full_path, 2)
    end
    local module = dofile(full_path)
    self.modules[path] = module
    return module
  end

  local logger_factory = self:load("system/logger.lua")
  self.logger = logger_factory.init(self.root)
  self.logger:boot("ShadowOS Boot startet.")

  local crash_factory = self:load("system/crash_reporter.lua")
  self.crashes = crash_factory.init(self.root, self.logger)

  local backup_factory = self:load("system/backup_manager.lua")
  self.backups = backup_factory.init(self.root, self.logger)

  local permission_factory = self:load("system/permission_manager.lua")
  self.permissions = permission_factory.init(self.logger)

  local settings_factory = self:load("system/settings.lua")
  self.settings = settings_factory.init(self.root, self.logger)

  local recovery_factory = self:load("system/recovery_manager.lua")
  self.recovery = recovery_factory.init(self.root, self.settings, self.backups, self.logger)
  self.safe_mode = options.safe_mode == true or self.recovery:is_safe_mode()

  local theme_factory = self:load("system/theme_manager.lua")
  self.theme = theme_factory.init(self.root, self.settings, self.logger)

  local wallpaper_factory = self:load("system/wallpaper_manager.lua")
  self.wallpaper = wallpaper_factory.init(self.root, self.settings, self.logger)

  local icons_factory = self:load("system/desktop_icons.lua")
  self.desktop_icons = icons_factory.init(self.root, self.logger)

  local bus_factory = self:load("system/message_bus.lua")
  self.bus = bus_factory.init(self.logger)

  local contacts_factory = self:load("system/contact_manager.lua")
  self.contacts = contacts_factory.init(self.root, self.logger)

  local chat_history_factory = self:load("system/chat_history.lua")
  self.chat_history = chat_history_factory.init(self.root, self.logger)

  local notification_factory = self:load("system/notification_center.lua")
  self.notifications = notification_factory.init(self.logger)

  local performance_factory = self:load("system/performance_manager.lua")
  self.performance = performance_factory.init(self.logger)

  local peripheral_factory = self:load("system/peripheral_manager.lua")
  self.peripherals = peripheral_factory.init(self.logger)

  local monitor_factory = self:load("system/monitor_manager.lua")
  self.monitors = monitor_factory.init(self.root, self.settings, self.logger)

  local display_factory = self:load("system/display_manager.lua")
  self.display = display_factory.init(self.logger)
  self.display:apply(self.monitors:desktop_targets())

  local redraw_factory = self:load("system/redraw_manager.lua")
  self.redraw = redraw_factory.init(self.logger)

  local animation_factory = self:load("system/animation_manager.lua")
  self.animations = animation_factory.init(self.logger)

  local network_factory = self:load("system/network_manager.lua")
  self.network = network_factory.init(self.settings, self.contacts, self.chat_history, self.bus, self.logger)

  local app_manager_factory = self:load("system/app_manager.lua")
  self.app_manager = app_manager_factory.init(self.root, self.permissions, self.logger)

  local store_factory = self:load("system/app_store.lua")
  self.app_store = store_factory.init(self.root, self.logger)

  local package_factory = self:load("system/package_manager.lua")
  self.package_manager = package_factory.init(self.root, self.app_store, self.app_manager, self.logger)

  local plugin_factory = self:load("system/plugin_manager.lua")
  self.plugins = plugin_factory.init(self.root, self.app_manager, self.logger, self.safe_mode)

  local process_factory = self:load("system/process_manager.lua")
  self.process_manager = process_factory.init(self.logger)

  local api_factory = self:load("lib/shadow_api.lua")
  self.api = api_factory.create(self)
  _G.shadow = self.api

  local window_factory = self:load("system/window_manager.lua")
  self.window_manager = window_factory.init(self)

  local desktop_factory = self:load("system/desktop.lua")
  self.desktop = desktop_factory.init(self)

  local developer_factory = self:load("system/developer_tools.lua")
  self.developer = developer_factory.init(self)

  self.bus:subscribe("kernel", "chat:message", function(payload)
    if payload and payload.direction == "in" then
      self.api.notify("Neue Nachricht von " .. tostring(payload.sender or payload.peerId))
    end
    self.redraw:mark("chat_message")
  end)

  self.bus:subscribe("kernel", "network:contact", function(payload)
    if payload and payload.nickname then
      self.api.notify("Kontakt online: " .. tostring(payload.nickname))
    end
    self.redraw:mark("network_contact")
  end)

  function self:list_apps()
    local result = {}
    for _, app in ipairs(self.app_manager:list(false)) do
      if not self.safe_mode or app.id == "terminal" or app.id == "files" then
        table.insert(result, {
          id = app.id,
          name = app.name,
          icon = app.icon,
          active = app.active,
        })
      end
    end
    return result
  end

  function self:load_app(app)
    if app.module then
      return app.module
    end
    app.module = self:load(app.entry)
    return app.module
  end

  function self:launch_app(app_id)
    local app = self.app_manager:get(app_id)
    if not app or not app.active then
      self.logger:error("Unbekannte App: " .. tostring(app_id))
      self.api.notify("App nicht gefunden: " .. tostring(app_id))
      return nil
    end
    if self.safe_mode and app.id ~= "terminal" and app.id ~= "files" then
      self.logger:info("App im Safe Mode blockiert: " .. tostring(app_id))
      self.api.notify("Safe Mode: App blockiert.")
      return nil
    end

    local ok, instance_or_err = xpcall(function()
      local module = self:load_app(app)
      return module.create(self.api, {
        app_id = app.id,
        name = app.name,
      })
    end, debug.traceback)

    if not ok then
      self.logger:error("App konnte nicht gestartet werden: " .. tostring(app_id) .. " " .. tostring(instance_or_err))
      self.crashes:create({
        module = "kernel.launch_app",
        app = app_id,
        error = instance_or_err,
        stacktrace = instance_or_err,
      })
      self.api.notify("App-Start fehlgeschlagen: " .. tostring(app_id))
      return nil
    end

    local win = self.window_manager:open({
      app_id = app.id,
      title = app.name,
      app = instance_or_err,
      width = app.width or 48,
      height = app.height or 16,
    })
    self.redraw:mark("app_open")
    return win
  end

  function self:draw()
    local draw_started = self.performance:begin_draw(self.redraw.reason)
    self.desktop:draw_base()
    self.window_manager:draw()
    self.desktop:draw_panels()
    local draw_reason = self.redraw.reason
    self.redraw:after_draw()
    self.performance:finish_draw(draw_started, draw_reason)
  end

  function self:refresh_display(reason)
    self.peripherals:refresh()
    self.monitors:refresh()
    self.display:apply(self.monitors:desktop_targets())
    self.window_manager:handle_resize()
    self.redraw:mark(reason or "display")
  end

  function self:redraw_interval()
    local interval = tonumber(self.settings:get("auto_redraw_interval")) or 1
    if interval < 0.2 then
      interval = 0.2
    end
    return interval
  end

  function self:auto_tick()
    self.redraw:mark("auto_tick")
    return true
  end

  function self:handle_event(event)
    self.performance:record_event(event)
    self.developer:record_event(event)
    if event[1] == "monitor_touch" and self.display:accepts_touch(event[2]) then
      event = { "mouse_click", 1, event[3], event[4], event[2] }
    end
    if event[1] == "term_resize" then
      self:refresh_display("term_resize")
      return true
    end
    if event[1] == "peripheral" or event[1] == "peripheral_detach" or event[1] == "monitor_resize" then
      self:refresh_display(event[1])
      return true
    end
    if self.network:handle_event(event) then
      self.redraw:mark("network")
      return true
    end
    if self.desktop:handle_event(event) then
      self.redraw:mark(event[1])
      return true
    end
    local handled = self.window_manager:handle_event(event)
    if handled then
      self.redraw:mark(event[1])
    end
    return handled
  end

  function self:request_shutdown()
    self.logger:boot("Herunterfahren angefordert.")
    self.running = false
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("System wird beendet")
    end
    if not self.test_mode then
      os.shutdown()
    end
  end

  function self:request_reboot()
    self.logger:boot("Neustart angefordert.")
    self.running = false
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("Neustart wird vorbereitet")
    end
    if not self.test_mode then
      os.reboot()
    end
  end

  function self:run()
    self.running = true
    self.logger:boot("Desktop wird gestartet.")
    local redraw_timer = os.startTimer(self:redraw_interval())
    if self.redraw:needs_draw() then
      self:draw()
    end
    while self.running do
      local event = { os.pullEvent() }
      if event[1] == "terminate" then
        self.performance:record_event(event)
        self.developer:record_event(event)
        self.logger:boot("Terminate empfangen.")
        self.running = false
      elseif event[1] == "timer" and event[2] == redraw_timer then
        self:auto_tick()
        redraw_timer = os.startTimer(self:redraw_interval())
      else
        self:handle_event(event)
      end
      if self.running and self.redraw:needs_draw() then
        self:draw()
      end
    end
  end

  self.logger:boot("ShadowOS Boot abgeschlossen.")

  if self.settings:get("boot_animation") ~= false and not self.test_mode then
    self.animations:boot(self.name)
  end

  if self.settings:get("network_autostart") and not self.safe_mode then
    self.network:start()
  end

  if options.autorun and not options.test_mode then
    self:run()
  end

  return self
end

return kernel_module
