local desktop = {}

function desktop.init(kernel)
  local ui = kernel:load("system/ui.lua")
  local self = {
    kernel = kernel,
    ui = ui,
    start_open = false,
    clock_open = false,
    clock_x = nil,
    clock_w = nil,
    icon_dragging = nil,
  }

  local function t(key, fallback)
    return self.kernel.language:t(key, fallback)
  end

  local function scale_value(small, normal, large)
    local scale = self.kernel.settings:get("ui_scale")
    if scale == "small" then
      return small
    elseif scale == "large" then
      return large
    end
    return normal
  end

  local function start_rows()
    return {
      { id = "settings", text = t("start.settings", "Einstellungen"), app = "settings" },
      { id = "appmanager", text = t("start.app_manager", "App-Manager"), app = "appmanager" },
      { id = "lock", text = t("start.lock", "PC sperren"), action = "lock" },
      { id = "exit", text = t("start.exit", "ShadowOS verlassen"), action = "exit" },
      { id = "reboot", text = t("start.reboot", "Neu starten"), action = "reboot" },
      { id = "shutdown", text = t("start.shutdown", "Herunterfahren"), action = "shutdown" },
    }
  end

  function self:add_notification(text)
    self.kernel.notifications:add(text)
    self.kernel.redraw:mark("notification")
  end

  function self:draw_base()
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    term.setCursorBlink(false)
    self.kernel.wallpaper:draw(theme)
    self.ui.write_at(2, 2, "ShadowOS", 20, theme.accent, theme.background)
    self.ui.write_at(2, 3, t("desktop.subtitle", "Alpha 1.1"), 24, theme.muted, theme.background)
    self.ui.write_at(2, height - 2, t("desktop.ready", "Bereit"), 24, theme.muted, theme.background)
    self:draw_icons(theme)
  end

  function self:draw_icons(theme)
    for _, icon in ipairs(self.kernel.desktop_icons:list()) do
      local app = self.kernel.app_manager:get(icon.app_id)
      if app and self.kernel.app_manager:is_visible(app) then
        local label = self.kernel.language:app_name(app) or icon.label or icon.id
        local symbol = icon.symbol or "*"
        self.ui.write_at(icon.x, icon.y, "[" .. symbol .. "]", 3, theme.accent, theme.background)
        self.ui.write_at(icon.x, icon.y + 1, label, math.max(8, #label), theme.desktop_text, theme.background)
      end
    end
  end

  local function desktop_edit_enabled()
    return self.kernel.settings:get("desktop_edit_mode") == true
  end

  function self:has_dragging_from(source)
    return self.icon_dragging ~= nil and self.icon_dragging.source == (source or "terminal")
  end

  function self:release_drag()
    self.icon_dragging = nil
  end

  function self:move_dragged_icon(x, y)
    if not self.icon_dragging then
      return false
    end
    local screen_w, screen_h = term.getSize()
    local target_x = x - (self.icon_dragging.dx or 0)
    local target_y = y - (self.icon_dragging.dy or 0)
    local ok = self.kernel.desktop_icons:move(self.icon_dragging.id, target_x, target_y, screen_w, screen_h)
    if ok then
      self.kernel.settings:set("desktop_auto_arrange", false)
      self.kernel.redraw:mark("desktop_icon_drag")
    end
    return ok
  end

  function self:draw_taskbar()
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    self.ui.write_at(1, height, string.rep(" ", width), width, theme.text, theme.taskbar)
    local start_label = t("taskbar.start", "[Start]")
    self.ui.write_at(1, height, start_label, #start_label, theme.text, theme.taskbar_active)

    local x = #start_label + 2
    for _, win in ipairs(self.kernel.window_manager:list()) do
      local label = " " .. win.title .. " "
      local bg = win.id == self.kernel.window_manager.active_id and theme.taskbar_active or theme.taskbar
      if x + #label < width - 10 then
        self.ui.write_at(x, height, label, #label, theme.text, bg)
        win.taskbar_x = x
        win.taskbar_w = #label
        x = x + #label + 1
      end
    end

    local net = self.kernel.network:status()
    local net_text = net.active and "NET" or "---"
    local disk_text = ""
    if self.kernel.settings:get("taskbar_storage") == true and self.kernel.statistics then
      disk_text = " " .. self.kernel.statistics:taskbar_text()
    end
    local time_text = textutils.formatTime(os.time(), true)
    local date_text = self.kernel.minecraft_date:format()
    local status_text = net_text .. disk_text .. " " .. date_text .. " " .. time_text
    self.ui.write_at(width - #status_text, height, status_text, #status_text + 1, theme.text, theme.taskbar)
    self.clock_x = width - #status_text
    self.clock_w = #status_text + 1
  end

  function self:draw_start_menu()
    if not self.start_open then
      return
    end
    local _, height = term.getSize()
    local theme = self.kernel.theme:current()
    local rows = start_rows()
    local menu_h = #rows + 1
    local y = math.max(1, height - menu_h)
    local width = scale_value(22, 26, 34)
    self.ui.clear_rect(1, y, width, menu_h, theme.menu)
    self.ui.write_at(1, y, " " .. t("start.title", "ShadowOS Start"), width, theme.text, theme.taskbar_active)
    for index, row in ipairs(rows) do
      self.ui.write_at(2, y + index, row.text, width - 2, theme.text, theme.menu)
    end
  end

  function self:draw_clock_popup()
    if not self.clock_open then
      return
    end
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    local info = self.kernel:system_info()
    local net = info.network or {}
    local date = info.minecraft_date or {}
    local rows = {
      " " .. t("clock.time", "Uhrzeit") .. ": " .. textutils.formatTime(os.time(), true),
      " " .. t("clock.date", "Datum") .. ": " .. tostring(info.minecraft_date_text or ""),
      " " .. t("clock.mc_day", "MC-Tag") .. ": " .. tostring(date.day_index or 0),
      " " .. t("clock.uptime", "Uptime") .. ": " .. string.format("%.1fs", info.uptime or 0),
      " " .. t("clock.computer", "Computer-ID") .. ": " .. tostring(info.computer_id or "?"),
      " " .. t("clock.hostname", "Hostname") .. ": " .. tostring(info.hostname or ""),
      " " .. t("clock.network", "Netzwerk") .. ": " .. (net.active and t("status.online", "online") or t("status.offline", "offline")),
    }
    local box_w = math.min(scale_value(30, 36, 44), width)
    local box_h = #rows + 2
    local x = math.max(1, width - box_w + 1)
    local y = math.max(1, height - box_h)
    self.ui.clear_rect(x, y, box_w, box_h, theme.menu)
    self.ui.write_at(x, y, " " .. t("clock.title", "ShadowOS Info"), box_w, theme.text, theme.taskbar_active)
    for index, row in ipairs(rows) do
      self.ui.write_at(x, y + index, row, box_w, theme.text, theme.menu)
    end
  end

  function self:draw_notifications()
    local width, _ = term.getSize()
    local theme = self.kernel.theme:current()
    local y = 2
    local items = self.kernel.notifications:visible()
    for index = #items, 1, -1 do
      local note = items[index]
      local bg = theme.notification or colors.blue
      local fg = theme.text or colors.white
      if note.kind == "error" then
        bg = theme.error or colors.red
      elseif note.kind == "success" then
        bg = theme.success or colors.lime
      end
      local note_w = math.min(scale_value(24, 31, 39), width)
      local text = self.ui.pad(note.text, note_w - 1)
      self.ui.write_at(width - note_w, y, " " .. text, note_w, fg, bg)
      y = y + 1
    end
  end

  function self:draw_panels()
    self:draw_taskbar()
    self:draw_start_menu()
    self:draw_clock_popup()
    self:draw_notifications()
  end

  function self:handle_event(event)
    if event[1] == "mouse_drag" and self.icon_dragging then
      return self:move_dragged_icon(event[3], event[4])
    elseif event[1] == "mouse_up" then
      self.icon_dragging = nil
      return false
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    local _, height = term.getSize()
    local source = event[5] or "terminal"

    if y == height and self.clock_x and x >= self.clock_x and x < self.clock_x + self.clock_w then
      self.clock_open = not self.clock_open
      self.start_open = false
      return true
    end

    if y == height and x <= 7 then
      self.start_open = not self.start_open
      self.clock_open = false
      return true
    end

    if y == height then
      for _, win in ipairs(self.kernel.window_manager:list()) do
        if win.taskbar_x and x >= win.taskbar_x and x < win.taskbar_x + win.taskbar_w then
          if win.minimized then
            self.kernel.window_manager:restore(win.id)
          else
            self.kernel.window_manager:focus(win.id)
          end
          return true
        end
      end
    end

    if not self.start_open then
      if self.kernel.window_manager and self.kernel.window_manager:window_at(x, y) then
        return false
      end
      local icon = self.kernel.desktop_icons:at(x, y)
      if icon then
        local app = self.kernel.app_manager:get(icon.app_id)
        if not app or not self.kernel.app_manager:is_visible(app) then
          return false
        end
        if desktop_edit_enabled() then
          self.kernel.settings:set("desktop_auto_arrange", false)
          self.icon_dragging = {
            id = icon.id,
            dx = x - icon.x,
            dy = y - icon.y,
            source = source,
          }
          self.kernel.redraw:mark("desktop_icon_pickup")
          return true
        end
        self.kernel:launch_app(icon.app_id)
        return true
      end
      return false
    end

    local rows = start_rows()
    local menu_h = #rows + 1
    local menu_y = math.max(1, height - menu_h)
    local menu_w = scale_value(22, 26, 34)
    if x > menu_w or y < menu_y or y >= menu_y + menu_h then
      self.start_open = false
      return true
    end

    local row_index = y - menu_y
    local row = rows[row_index]
    if row and row.app then
      self.kernel:launch_app(row.app)
      self.start_open = false
      return true
    end
    if row and row.action == "exit" then
      self.kernel:request_exit_shell()
      return true
    end

    if row and row.action == "lock" then
      self.kernel:request_lock()
      self.start_open = false
      return true
    end

    if row and row.action == "reboot" then
      self.kernel:request_reboot()
      return true
    end

    if row and row.action == "shutdown" then
      self.kernel:request_shutdown()
      return true
    end

    return true
  end

  return self
end

return desktop
