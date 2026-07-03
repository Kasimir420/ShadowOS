local kernel_module = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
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
  if not path or path == "" or path == "." then
    return true
  end
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    safe_make_dir(parent)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path) and safe_is_dir(path)
end

local function safe_list(path)
  if not safe_exists(path) or not safe_is_dir(path) then
    return {}
  end
  local ok, result = pcall(fs.list, path)
  if ok and type(result) == "table" then
    return result
  end
  return {}
end

local function safe_delete(path)
  if not safe_exists(path) then
    return true
  end
  local ok = pcall(fs.delete, path)
  return ok
end

local function storage_number(method, path)
  if not fs[method] then
    return "unbekannt"
  end
  local ok, value = pcall(fs[method], path)
  if ok and type(value) == "number" then
    return value
  end
  return "unbekannt"
end

local function is_input_event(event)
  if not event then
    return false
  end
  local name = event[1]
  return name == "key"
    or name == "char"
    or name == "mouse_click"
    or name == "mouse_drag"
    or name == "mouse_up"
    or name == "monitor_touch"
    or name == "paste"
end

local function center_text(y, text, fg, bg)
  local width = term.getSize()
  text = tostring(text or "")
  term.setBackgroundColor(bg or colors.black)
  term.setTextColor(fg or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

local function normalize_password(value)
  value = tostring(value or "")
  value = string.gsub(value, "%c", "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

function kernel_module.boot(options)
  options = options or {}

  local self = {
    name = "ShadowOS",
    version = "0.1.1",
    display_version = "ShadowOS Alpha 1.1",
    root = options.root or "",
    modules = {},
    running = false,
    test_mode = options.test_mode or false,
    storage_status = nil,
    locked = false,
    screensaver_active = false,
    screensaver_reason = "",
    last_input_at = os.clock(),
    unlock_buffer = "",
    lock_message = "",
    lock_message_until = 0,
    lock_flash_until = 0,
    lock_flash_timer = nil,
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

  function self:check_storage()
    local probe = self.root ~= "" and self.root or "/"
    local free_space = storage_number("getFreeSpace", probe)
    local capacity = storage_number("getCapacity", probe)
    local low_space = type(free_space) == "number" and free_space <= 32768
    return {
      free_space = free_space,
      capacity = capacity,
      low_space = low_space,
      warning = low_space and "Speicher fast voll" or nil,
    }
  end

  function self:cleanup_tmp()
    local tmp_dir = self:path("data/tmp")
    local deleted = 0
    if safe_exists(tmp_dir) and not safe_is_dir(tmp_dir) then
      safe_delete(tmp_dir)
    end
    safe_make_dir(tmp_dir)
    for _, child in ipairs(safe_list(tmp_dir)) do
      if safe_delete(fs.combine(tmp_dir, child)) then
        deleted = deleted + 1
      end
    end
    return deleted
  end

  local logger_factory = self:load("system/logger.lua")
  self.logger = logger_factory.init(self.root)
  self.storage_status = self:check_storage()
  self.storage_status.tmp_deleted = self:cleanup_tmp()
  local refreshed_storage = self:check_storage()
  refreshed_storage.tmp_deleted = self.storage_status.tmp_deleted
  self.storage_status = refreshed_storage
  self.logger:boot("ShadowOS Boot startet.")

  local crash_factory = self:load("system/crash_reporter.lua")
  self.crashes = crash_factory.init(self.root, self.logger)

  local backup_factory = self:load("system/backup_manager.lua")
  self.backups = backup_factory.init(self.root, self.logger)

  local permission_factory = self:load("system/permission_manager.lua")
  self.permissions = permission_factory.init(self.logger)

  local settings_factory = self:load("system/settings.lua")
  self.settings = settings_factory.init(self.root, self.logger)

  local language_factory = self:load("system/language_manager.lua")
  self.language = language_factory.init(self.root, self.settings, self.logger)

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

  local shadownet_factory = self:load("system/shadownet_manager.lua")
  self.shadownet = shadownet_factory.init(self.root, self.contacts, self.logger)

  local chat_history_factory = self:load("system/chat_history.lua")
  self.chat_history = chat_history_factory.init(self.root, self.logger)

  local notification_factory = self:load("system/notification_center.lua")
  self.notifications = notification_factory.init(self.logger)

  local performance_factory = self:load("system/performance_manager.lua")
  self.performance = performance_factory.init(self.logger)

  local peripheral_factory = self:load("system/peripheral_manager.lua")
  self.peripherals = peripheral_factory.init(self.logger)

  local sound_factory = self:load("system/sound_manager.lua")
  self.sounds = sound_factory.init(self.settings, self.logger)

  local printer_factory = self:load("system/printer_manager.lua")
  self.printers = printer_factory.init(self.settings, self.sounds, self.logger)

  local monitor_factory = self:load("system/monitor_manager.lua")
  self.monitors = monitor_factory.init(self.root, self.settings, self.logger)

  local display_factory = self:load("system/display_manager.lua")
  self.display = display_factory.init(self.logger)
  self.display:apply(self.monitors:desktop_targets())

  local redraw_factory = self:load("system/redraw_manager.lua")
  self.redraw = redraw_factory.init(self.logger)

  local animation_factory = self:load("system/animation_manager.lua")
  self.animations = animation_factory.init(self.logger)

  local screensaver_factory = self:load("system/screensaver_manager.lua")
  self.screensavers = screensaver_factory.init(self.settings, self.logger)

  local keyboard_factory = self:load("system/on_screen_keyboard.lua")
  self.keyboard = keyboard_factory.init(self.logger)

  local trash_factory = self:load("system/trash_manager.lua")
  self.trash = trash_factory.init(self.root, self.logger)

  local minecraft_date_factory = self:load("system/minecraft_date.lua")
  self.minecraft_date = minecraft_date_factory.init(self.settings)

  local network_factory = self:load("system/network_manager.lua")
  self.network = network_factory.init(self.settings, self.contacts, self.chat_history, self.bus, self.logger)

  local app_manager_factory = self:load("system/app_manager.lua")
  self.app_manager = app_manager_factory.init(self.root, self.permissions, self.logger, self.settings)

  local store_factory = self:load("system/app_store.lua")
  self.app_store = store_factory.init(self.root, self.logger)

  local package_factory = self:load("system/package_manager.lua")
  self.package_manager = package_factory.init(self.root, self.app_store, self.app_manager, self.logger)

  local plugin_factory = self:load("system/plugin_manager.lua")
  self.plugins = plugin_factory.init(self.root, self.app_manager, self.logger, self.safe_mode)

  local process_factory = self:load("system/process_manager.lua")
  self.process_manager = process_factory.init(self.logger)

  local statistics_factory = self:load("system/statistics_manager.lua")
  self.statistics = statistics_factory.init(self)

  local changelog_factory = self:load("system/changelog_manager.lua")
  self.changelog = changelog_factory.init(self)

  local api_factory = self:load("lib/shadow_api.lua")
  self.api = api_factory.create(self)
  _G.shadow = self.api

  if self.storage_status and self.storage_status.low_space and not self.test_mode then
    self.api.notify("Speicher fast voll")
  end

  local window_factory = self:load("system/window_manager.lua")
  self.window_manager = window_factory.init(self)

  local desktop_factory = self:load("system/desktop.lua")
  self.desktop = desktop_factory.init(self)

  if self.settings:get("desktop_auto_arrange") ~= false then
    local width, height = term.getSize()
    self.desktop_icons:arrange(width, height, self.settings:get("desktop_icon_spacing"))
  end

  local developer_factory = self:load("system/developer_tools.lua")
  self.developer = developer_factory.init(self)

  if self.statistics and self.statistics.record_boot then
    self.statistics:record_boot()
  end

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

  function self:list_apps(category)
    local result = {}
    for _, app in ipairs(self.app_manager:list(false)) do
      local app_category = app.category or "main"
      if (not category or app_category == category) and (not self.safe_mode or app.id == "terminal" or app.id == "files") then
      table.insert(result, {
        id = app.id,
        name = self.language:app_name(app),
        icon = app.icon,
        active = app.active,
        category = app_category,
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
    if not self.app_manager:is_visible(app) then
      self.logger:info("App im aktuellen Modus verborgen: " .. tostring(app_id))
      self.api.notify("App nicht verfuegbar: " .. tostring(app_id))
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
        name = self.language:app_name(app),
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
      title = self.language:app_name(app),
      app = instance_or_err,
      width = app.width or 48,
      height = app.height or 16,
    })
    self.redraw:mark("app_open")
    return win
  end

  function self:screensaver_timeout()
    local value = tonumber(self.settings:get("screensaver_timeout")) or 0
    if value <= 0 then
      return 0
    elseif value <= 60 then
      return 60
    elseif value <= 300 then
      return 300
    elseif value <= 600 then
      return 600
    end
    return 1800
  end

  function self:start_screensaver(reason)
    if self.screensavers and self.screensavers:enabled() then
      self.screensaver_active = true
      self.screensaver_reason = reason or "manual"
      self.redraw:mark("screensaver_start")
      return true
    end
    return false
  end

  function self:stop_screensaver(reason)
    if self.screensaver_active then
      self.screensaver_active = false
      self.screensaver_reason = ""
      self.last_input_at = os.clock()
      self.redraw:mark(reason or "screensaver_stop")
      return true
    end
    return false
  end

  function self:wrong_password_text()
    return self.language:t("lock.wrong_password", self.language:current() == "en" and "Wrong password" or "Passwort falsch")
  end

  function self:reject_unlock()
    self.unlock_buffer = ""
    self.lock_message = self:wrong_password_text()
    self.lock_message_until = os.clock() + 2
    self.lock_flash_until = os.clock() + 0.3
    self.lock_flash_timer = os.startTimer(0.3)
    if self.logger and self.logger.info then
      self.logger:info("Entsperren abgelehnt: falsches Passwort.")
    end
    self.redraw:mark("unlock_rejected")
    return true
  end

  function self:finish_lock_flash()
    if (self.lock_flash_until or 0) ~= 0 then
      self.lock_flash_until = 0
      self.lock_flash_timer = nil
      self.redraw:mark("unlock_flash_end")
      return true
    end
    self.lock_flash_timer = nil
    return false
  end

  function self:draw_lock_screen()
    local width, height = term.getSize()
    local now = os.clock()
    local flash = now < (self.lock_flash_until or 0)
    local background = flash and colors.red or colors.black
    term.setCursorBlink(false)
    term.setBackgroundColor(background)
    term.setTextColor(colors.white)
    term.clear()
    local password = normalize_password(self.settings:get("password"))
    local password_required = self.settings:get("login_enabled") == true and password ~= ""
    local y = math.max(2, math.floor(height / 2) - 3)
    center_text(y, "ShadowOS", flash and colors.white or colors.cyan, background)
    center_text(y + 2, "System gesperrt", colors.white, background)
    if password_required then
      center_text(y + 4, "Passwort eingeben und Enter druecken", flash and colors.white or colors.lightGray, background)
      center_text(y + 5, string.rep("*", #self.unlock_buffer), flash and colors.white or colors.lime, background)
    else
      center_text(y + 4, "Klicken oder Taste druecken zum Entsperren", flash and colors.white or colors.lightGray, background)
    end
    if self.lock_message and self.lock_message ~= "" and now < (self.lock_message_until or 0) then
      center_text(math.min(height - 1, y + 7), self.lock_message, flash and colors.white or colors.red, background)
    end
    center_text(height, "ShadowOS bleibt aktiv", flash and colors.white or colors.gray, background)
  end

  function self:draw()
    local draw_started = self.performance:begin_draw(self.redraw.reason)
    if self.screensaver_active then
      local label = "Klicken oder Taste druecken zum Fortfahren"
      if self.locked then
        label = "Klicken oder Taste druecken zum Sperrbildschirm"
      end
      self.screensavers:draw(label)
      self.redraw:after_draw()
      self.performance:finish_draw(draw_started, "screensaver")
      return
    end
    if self.locked then
      local label = "ShadowOS gesperrt"
      if self.settings:get("login_enabled") and tostring(self.settings:get("password") or "") ~= "" then
        label = "Passwort eingeben, Enter zum Entsperren"
      else
        label = "Klicken oder Taste druecken zum Entsperren"
      end
      self:draw_lock_screen(label)
      self.redraw:after_draw()
      self.performance:finish_draw(draw_started, "lock_screen")
      return
    end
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
    self.sounds:scan()
    self.printers:scan()
    self.display:apply(self.monitors:desktop_targets())
    if self.desktop_icons and self.settings:get("desktop_auto_arrange") ~= false then
      local width, height = term.getSize()
      self.desktop_icons:arrange(width, height, self.settings:get("desktop_icon_spacing"))
    end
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
    if (self.lock_flash_until or 0) > 0 and os.clock() >= (self.lock_flash_until or 0) then
      self:finish_lock_flash()
    end
    if not self.locked and not self.screensaver_active and self.screensavers and self.screensavers:enabled() then
      local timeout = self:screensaver_timeout()
      if timeout > 0 and os.clock() - (self.last_input_at or os.clock()) >= timeout then
        self:start_screensaver("timeout")
      end
    end
    self.redraw:mark("auto_tick")
    return true
  end

  function self:translate_monitor_touch(event)
    if event[1] ~= "monitor_touch" or not self.display:accepts_touch(event[2]) then
      return event, false
    end
    local side = event[2]
    local x = event[3]
    local y = event[4]
    if self.window_manager and self.window_manager:has_dragging_from(side) then
      return { "mouse_drag", 1, x, y, side }, true
    end
    if self.desktop and self.desktop.has_dragging_from and self.desktop:has_dragging_from(side) then
      return { "mouse_drag", 1, x, y, side }, true
    end
    return { "mouse_click", 1, x, y, side }, false
  end

  function self:handle_event(event)
    if event[1] == "timer" and self.lock_flash_timer and event[2] == self.lock_flash_timer then
      return self:finish_lock_flash()
    end
    self.performance:record_event(event)
    self.developer:record_event(event)
    local monitor_drag = false
    event, monitor_drag = self:translate_monitor_touch(event)
    if is_input_event(event) then
      if self.screensaver_active then
        self:stop_screensaver("screensaver_wake")
        return true
      end
      self.last_input_at = os.clock()
    end
    if self.locked then
      return self:handle_lock_event(event)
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
      if monitor_drag then
        self.window_manager:release_drag()
        if self.desktop and self.desktop.release_drag then
          self.desktop:release_drag()
        end
      end
      self.redraw:mark(event[1])
      return true
    end
    local handled = self.window_manager:handle_event(event)
    if monitor_drag then
      self.window_manager:release_drag()
      if self.desktop and self.desktop.release_drag then
        self.desktop:release_drag()
      end
    end
    if handled then
      self.redraw:mark(event[1])
    end
    return handled
  end

  function self:close_apps_for_exit()
    if self.window_manager and self.window_manager.close_all then
      self.window_manager:close_all()
    end
  end

  function self:request_lock()
    self.locked = true
    self.screensaver_active = self.screensavers and self.screensavers:enabled() == true
    self.screensaver_reason = self.screensaver_active and "lock" or ""
    self.unlock_buffer = ""
    self.lock_message = ""
    self.lock_message_until = 0
    self.lock_flash_until = 0
    self.lock_flash_timer = nil
    self.desktop.start_open = false
    self.desktop.clock_open = false
    if not self.test_mode and self.sounds and self.sounds.lock then
      self.sounds:lock()
    end
    self.logger:boot("ShadowOS gesperrt.")
    self.redraw:mark("lock")
    return true
  end

  function self:unlock()
    self.locked = false
    self.screensaver_active = false
    self.screensaver_reason = ""
    self.last_input_at = os.clock()
    self.unlock_buffer = ""
    self.lock_message = ""
    self.lock_message_until = 0
    self.lock_flash_until = 0
    self.lock_flash_timer = nil
    if not self.test_mode and self.sounds and self.sounds.unlock then
      self.sounds:unlock()
    end
    self.logger:boot("ShadowOS entsperrt.")
    self.redraw:mark("unlock")
    return true
  end

  function self:handle_lock_event(event)
    local password = normalize_password(self.settings:get("password"))
    local password_required = self.settings:get("login_enabled") == true and password ~= ""
    if not password_required then
      if event[1] == "mouse_click" or event[1] == "key" or event[1] == "char" then
        return self:unlock()
      end
      return true
    end
    if event[1] == "char" then
      self.unlock_buffer = self.unlock_buffer .. tostring(event[2] or "")
      self.redraw:mark("unlock_input")
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.unlock_buffer = string.sub(self.unlock_buffer, 1, -2)
      elseif event[2] == keys.enter then
        if normalize_password(self.unlock_buffer) == password then
          return self:unlock()
        end
        return self:reject_unlock()
      end
      self.redraw:mark("unlock_key")
      return true
    elseif event[1] == "mouse_click" and self.keyboard then
      local ok, value = self.keyboard:input("Passwort", "")
      if ok and normalize_password(value) == password then
        return self:unlock()
      end
      if ok then
        return self:reject_unlock()
      end
      self.redraw:mark("unlock_keyboard")
      return true
    end
    return true
  end

  function self:request_shutdown()
    self.logger:boot("Herunterfahren angefordert.")
    if self.statistics and self.statistics.record_shutdown then
      self.statistics:record_shutdown("shutdown")
    end
    self.running = false
    self:close_apps_for_exit()
    if not self.test_mode then
      self.sounds:shutdown()
    end
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("System wird beendet")
    end
    if not self.test_mode then
      os.shutdown()
    end
  end

  function self:request_reboot()
    self.logger:boot("Neustart angefordert.")
    if self.statistics and self.statistics.record_shutdown then
      self.statistics:record_shutdown("reboot")
    end
    self.running = false
    self:close_apps_for_exit()
    if not self.test_mode then
      self.sounds:shutdown()
    end
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("Neustart wird vorbereitet")
    end
    if not self.test_mode then
      os.reboot()
    end
  end

  function self:request_exit_shell()
    self.logger:boot("ShadowOS verlassen angefordert.")
    if self.statistics and self.statistics.record_shutdown then
      self.statistics:record_shutdown("exit")
    end
    self.running = false
    self:close_apps_for_exit()
    if not self.test_mode then
      self.sounds:shutdown()
    end
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("ShadowOS wird verlassen")
    end
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.clear()
    term.setCursorPos(1, 1)
    print("ShadowOS beendet. Zurueck in CraftOS.")
  end

  function self:system_info()
    local width, height = term.getSize()
    local free_space = "unbekannt"
    local capacity = "unbekannt"
    if fs.getFreeSpace then
      local ok, value = pcall(fs.getFreeSpace, "/")
      if ok then
        free_space = value
      end
    end
    if fs.getCapacity then
      local ok, value = pcall(fs.getCapacity, "/")
      if ok then
        capacity = value
      end
    end
    local network = self.network:status()
    return {
      version = self.version,
      display_version = self.display_version,
      computer_id = os.getComputerID and os.getComputerID() or nil,
      hostname = self.settings:get("hostname"),
      uptime = os.clock(),
      screen = {
        width = width,
        height = height,
      },
      free_space = free_space,
      capacity = capacity,
      processes = self.process_manager:list(),
      windows = self.window_manager:list(),
      network = network,
      rednet = network.active == true,
      speaker_found = self.sounds:available(),
      monitor_found = #self.monitors:list() > 1,
      printer_found = #self.printers:list() > 0,
      default_printer = self.settings:get("default_printer"),
      update_channel = self.settings:get("update_channel"),
      language = self.language:current(),
      ui_scale = self.settings:get("ui_scale"),
      minecraft_date = self.minecraft_date:current(),
      minecraft_date_text = self.minecraft_date:format(),
      storage = self.storage_status,
      logger = self.logger and self.logger.status and self.logger:status() or nil,
      locked = self.locked,
      lock_message = self.lock_message,
      lock_message_visible = self.lock_message ~= "" and os.clock() < (self.lock_message_until or 0),
      lock_flash_visible = os.clock() < (self.lock_flash_until or 0),
      screensaver = self.screensavers and self.screensavers:current() or nil,
      screensaver_active = self.screensaver_active,
      screensaver_reason = self.screensaver_reason,
      screensaver_timeout = self:screensaver_timeout(),
    }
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
    self.animations:boot(self.name, self.settings:get("boot_animation_duration"))
  end

  if not self.test_mode then
    self.sounds:boot()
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
