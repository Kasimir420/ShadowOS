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
  }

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
    self.ui.write_at(2, 3, "Phase 6 Polish", 20, theme.muted, theme.background)
    self.ui.write_at(2, height - 2, "Bereit", 20, theme.muted, theme.background)
    self:draw_icons(theme)
  end

  function self:draw_icons(theme)
    for _, icon in ipairs(self.kernel.desktop_icons:list()) do
      local label = icon.label or icon.id
      local symbol = icon.symbol or "*"
      self.ui.write_at(icon.x, icon.y, "[" .. symbol .. "]", 3, theme.accent, theme.background)
      self.ui.write_at(icon.x, icon.y + 1, label, math.max(8, #label), theme.desktop_text, theme.background)
    end
  end

  function self:draw_taskbar()
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    self.ui.write_at(1, height, string.rep(" ", width), width, theme.text, theme.taskbar)
    self.ui.write_at(1, height, "[Start]", 7, theme.text, theme.taskbar_active)

    local x = 9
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
    local time_text = textutils.formatTime(os.time(), true)
    local day_text = "Tag " .. tostring(os.day and os.day() or "?")
    local status_text = net_text .. " " .. day_text .. " " .. time_text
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
    local apps = self.kernel:list_apps("main")
    local games = self.kernel:list_apps("games")
    local game_rows = #games > 0 and (#games + 1) or 0
    local menu_h = #apps + game_rows + 5
    local y = math.max(1, height - menu_h)
    local width = 24
    self.ui.clear_rect(1, y, width, menu_h, theme.menu)
    self.ui.write_at(1, y, " ShadowOS Start", width, theme.text, theme.taskbar_active)
    local row = 1
    for index, app in ipairs(apps) do
      self.ui.write_at(2, y + row, tostring(index) .. ". " .. app.name, width - 2, theme.text, theme.menu)
      row = row + 1
    end
    if #games > 0 then
      self.ui.write_at(2, y + row, "-- Spiele --", width - 2, theme.accent, theme.menu)
      row = row + 1
      for index, app in ipairs(games) do
        self.ui.write_at(2, y + row, "G" .. tostring(index) .. ". " .. app.name, width - 2, theme.text, theme.menu)
        row = row + 1
      end
    end
    self.ui.write_at(2, y + row, "E. ShadowOS verlassen", width - 2, theme.text, theme.menu)
    self.ui.write_at(2, y + row + 1, "R. Neustart", width - 2, theme.text, theme.menu)
    self.ui.write_at(2, y + row + 2, "S. Herunterfahren", width - 2, theme.text, theme.menu)
  end

  function self:draw_clock_popup()
    if not self.clock_open then
      return
    end
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    local info = self.kernel:system_info()
    local net = info.network or {}
    local rows = {
      " Uhrzeit: " .. textutils.formatTime(os.time(), true),
      " Datum: Tag " .. tostring(os.day and os.day() or "?"),
      " Uptime: " .. string.format("%.1fs", info.uptime or 0),
      " Computer-ID: " .. tostring(info.computer_id or "?"),
      " Hostname: " .. tostring(info.hostname or ""),
      " Netzwerk: " .. (net.active and "online" or "offline"),
    }
    local box_w = math.min(32, width)
    local box_h = #rows + 2
    local x = math.max(1, width - box_w + 1)
    local y = math.max(1, height - box_h)
    self.ui.clear_rect(x, y, box_w, box_h, theme.menu)
    self.ui.write_at(x, y, " ShadowOS Info", box_w, theme.text, theme.taskbar_active)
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
      local text = self.ui.pad(note.text, 30)
      self.ui.write_at(width - 31, y, " " .. text, 31, fg, bg)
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
    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    local _, height = term.getSize()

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
      local icon = self.kernel.desktop_icons:at(x, y)
      if icon then
        self.kernel:launch_app(icon.app_id)
        return true
      end
      return false
    end

    local apps = self.kernel:list_apps("main")
    local games = self.kernel:list_apps("games")
    local game_rows = #games > 0 and (#games + 1) or 0
    local menu_h = #apps + game_rows + 5
    local menu_y = math.max(1, height - menu_h)
    if x > 24 or y < menu_y or y >= menu_y + menu_h then
      self.start_open = false
      return true
    end

    local app_index = y - menu_y
    if app_index >= 1 and app_index <= #apps then
      self.kernel:launch_app(apps[app_index].id)
      self.start_open = false
      return true
    end

    local row = #apps + 1
    if #games > 0 then
      if app_index == row then
        return true
      end
      row = row + 1
      local game_index = app_index - row + 1
      if game_index >= 1 and game_index <= #games then
        self.kernel:launch_app(games[game_index].id)
        self.start_open = false
        return true
      end
      row = row + #games
    end

    if app_index == row then
      self.kernel:request_exit_shell()
      return true
    end

    if app_index == row + 1 then
      self.kernel:request_reboot()
      return true
    end

    if app_index == row + 2 then
      self.kernel:request_shutdown()
      return true
    end

    return true
  end

  return self
end

return desktop
