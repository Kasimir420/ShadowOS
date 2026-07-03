local settings_app = {}

function settings_app.create(api)
  local self = {
    view = "main",
    message = "Klick auf Theme, Wallpaper oder Entwickler-Modus.",
  }

  function self:main_rows()
    local values = api.getSettings()
    local theme = api.getTheme()
    local current_theme = theme and theme.name or tostring(values.theme)
    local peripherals = api.getPeripheralSummary()
    return {
      "Benutzer: " .. tostring(values.username),
      "Hostname: " .. tostring(values.hostname),
      "Nickname: " .. tostring(values.nickname),
      "Theme: " .. current_theme,
      "Wallpaper: " .. tostring(values.wallpaper or "(kein)"),
      "Sprache: " .. tostring(values.language),
      "Netzwerk-Autostart: " .. tostring(values.network_autostart),
      "Modem: " .. tostring(values.modem_side or ""),
      "Entwickler-Modus: " .. tostring(values.developer_mode),
      "Boot-Animation: " .. tostring(values.boot_animation),
      "Shutdown-Animation: " .. tostring(values.shutdown_animation),
      "Auto-Redraw: " .. tostring(values.auto_redraw_interval or 1) .. "s",
      "Safe Mode: " .. tostring(api.isSafeMode()),
      "Displays: " .. tostring(#api.listMonitors()),
      "Peripherie: " .. tostring(peripherals.total) .. " erkannt",
    }
  end

  function self:device_rows()
    local rows = {
      "Geraete (R: zurueck, Klick Monitor: Rolle)",
    }

    local monitors = api.listMonitors()
    table.insert(rows, "Monitore:")
    for _, monitor in ipairs(monitors) do
      local size = ""
      if monitor.width and monitor.height then
        size = " " .. tostring(monitor.width) .. "x" .. tostring(monitor.height)
      end
      table.insert(rows, "M " .. monitor.id .. " -> " .. tostring(monitor.role) .. size)
    end

    local printers = api.listPrinters()
    table.insert(rows, "Drucker:")
    if #printers == 0 then
      table.insert(rows, "(keine Drucker erkannt)")
    else
      for _, printer in ipairs(printers) do
        table.insert(rows, "P " .. printer.id)
      end
    end

    local others = api.listPeripherals()
    table.insert(rows, "Alle Peripherals: " .. tostring(#others))
    for _, device in ipairs(others) do
      local label = tostring(device.id) .. " [" .. tostring(device.type) .. "]"
      table.insert(rows, label)
    end
    return rows
  end

  function self:rows()
    if self.view == "devices" then
      return self:device_rows()
    end
    return self:main_rows()
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()

    for index = 1, math.min(#rows, rect.h - 1) do
      local row = rows[index]
      term.setCursorPos(rect.x, rect.y + index - 1)
      local highlighted = index == 4 or index == 5 or index == 7 or index == 10 or index == 11 or index == 14 or index == 15
      if self.view == "devices" then
        highlighted = index == 1 or string.sub(row, 1, 2) == "M "
      end
      term.setTextColor(highlighted and theme.accent or theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(row, 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "key" and self.view == "devices" and event[2] == keys.r then
      self.view = "main"
      self.message = "Zurueck zu Einstellungen."
      return true
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local y = event[4]
    local row = y - rect.y + 1

    if self.view == "devices" then
      local rows = self:device_rows()
      local text = rows[row]
      if not text then
        return false
      end
      if string.sub(text, 1, 2) == "M " then
        local id = string.match(text, "^M%s+(%S+)")
        local ok, role_or_err = api.nextMonitorRole(id)
        self.message = ok and ("Monitor " .. id .. ": " .. tostring(role_or_err)) or tostring(role_or_err)
        api.notify("Monitorrolle gespeichert.")
        return true
      end
      return true
    end

    if row == 4 then
      local ok, err = api.nextTheme()
      local theme = api.getTheme()
      self.message = ok and ("Theme gespeichert: " .. theme.name) or tostring(err)
      api.notify("Theme geaendert.")
      return true
    elseif row == 5 then
      local wallpapers = api.listWallpapers()
      if wallpapers[1] then
        local path = "data/wallpapers/" .. wallpapers[1]
        local ok, err = api.setWallpaper(path)
        self.message = ok and ("Wallpaper gesetzt: " .. wallpapers[1]) or tostring(err)
      else
        self.message = "Keine .nfp-Wallpaper gefunden."
      end
      return true
    elseif row == 7 then
      local value = not api.getSetting("network_autostart")
      api.setSetting("network_autostart", value)
      self.message = "Netzwerk-Autostart: " .. tostring(value)
      return true
    elseif row == 9 then
      local value = not api.getSetting("developer_mode")
      api.setSetting("developer_mode", value)
      self.message = "Entwickler-Modus: " .. tostring(value)
      return true
    elseif row == 10 then
      local value = not api.getSetting("boot_animation")
      api.setSetting("boot_animation", value)
      self.message = "Boot-Animation: " .. tostring(value)
      return true
    elseif row == 11 then
      local value = not api.getSetting("shutdown_animation")
      api.setSetting("shutdown_animation", value)
      self.message = "Shutdown-Animation: " .. tostring(value)
      return true
    elseif row == 13 then
      if api.isSafeMode() then
        api.exitSafeMode()
        self.message = "Safe Mode deaktiviert."
      else
        api.enterSafeMode("settings")
        self.message = "Safe Mode fuer naechsten Start aktiviert."
      end
      return true
    elseif row == 14 or row == 15 then
      api.refreshPeripherals()
      self.view = "devices"
      self.message = "Monitore per Klick Rollen zuweisen."
      return true
    end
    return false
  end

  return self
end

return settings_app
