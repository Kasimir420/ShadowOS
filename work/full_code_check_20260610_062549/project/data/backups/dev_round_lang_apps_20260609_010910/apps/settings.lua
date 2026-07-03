local settings_app = {}

local function next_value(current, values)
  for index, value in ipairs(values) do
    if tostring(current) == tostring(value) then
      local next_index = index + 1
      if next_index > #values then
        next_index = 1
      end
      return values[next_index]
    end
  end
  return values[1]
end

function settings_app.create(api)
  local self = {
    view = "main",
    scroll = 0,
    message = "Klick auf Eintrag, Pfeile zum Scrollen.",
  }

  function self:set_view(view, message)
    self.view = view
    self.scroll = 0
    self.message = message or self.message
  end

  function self:main_rows()
    local values = api.getSettings()
    local theme = api.getTheme()
    local current_theme = theme and theme.name or tostring(values.theme)
    local peripherals = api.getPeripheralSummary()
    local speakers = api.listSpeakers()
    return {
      { id = "username", text = "Benutzer: " .. tostring(values.username) },
      { id = "hostname", text = "Hostname: " .. tostring(values.hostname) },
      { id = "nickname", text = "Nickname: " .. tostring(values.nickname) },
      { id = "theme", text = "Theme: " .. current_theme, clickable = true },
      { id = "wallpaper", text = "Wallpaper: " .. tostring(values.wallpaper or "(kein)"), clickable = true },
      { id = "language", text = "Sprache: " .. tostring(values.language) },
      { id = "network", text = "Netzwerk-Autostart: " .. tostring(values.network_autostart), clickable = true },
      { id = "modem", text = "Modem: " .. tostring(values.modem_side or "") },
      { id = "developer", text = "Entwickler-Modus: " .. tostring(values.developer_mode), clickable = true },
      { id = "boot_animation", text = "Boot-Animation: " .. tostring(values.boot_animation), clickable = true },
      { id = "boot_duration", text = "Boot-Dauer: " .. tostring(values.boot_animation_duration or 1) .. "s", clickable = true },
      { id = "boot_preview", text = "Boot-Vorschau anzeigen", clickable = true },
      { id = "shutdown_animation", text = "Shutdown-Animation: " .. tostring(values.shutdown_animation), clickable = true },
      { id = "boot_sound", text = "Boot-Sound: " .. tostring(values.boot_sound), clickable = true },
      { id = "shutdown_sound", text = "Shutdown-Sound: " .. tostring(values.shutdown_sound), clickable = true },
      { id = "sound_volume", text = "Sound-Lautstaerke: " .. tostring(values.system_sound_volume or 1), clickable = true },
      { id = "auto_redraw", text = "Auto-Redraw: " .. tostring(values.auto_redraw_interval or 1) .. "s", clickable = true },
      { id = "update_channel", text = "Update-Kanal: " .. tostring(values.update_channel or "stable"), clickable = true },
      { id = "safe_mode", text = "Safe Mode: " .. tostring(api.isSafeMode()), clickable = true },
      { id = "wallpaper_browser", text = "Wallpaper-Auswahl", clickable = true },
      { id = "displays", text = "Displays: " .. tostring(#api.listMonitors()), clickable = true },
      { id = "peripherals", text = "Peripherie: " .. tostring(peripherals.total) .. " erkannt", clickable = true },
      { id = "speakers", text = "Speaker: " .. tostring(#speakers), clickable = true },
    }
  end

  function self:device_rows()
    local rows = {
      { id = "header", text = "Geraete (R: zurueck, Klick Monitor: Rolle)" },
    }

    table.insert(rows, { id = "monitors", text = "Monitore:" })
    for _, monitor in ipairs(api.listMonitors()) do
      local size = ""
      if monitor.width and monitor.height then
        size = " " .. tostring(monitor.width) .. "x" .. tostring(monitor.height)
      end
      table.insert(rows, {
        id = "monitor",
        monitor_id = monitor.id,
        text = "M " .. monitor.id .. " -> " .. tostring(monitor.role) .. size,
        clickable = true,
      })
    end

    table.insert(rows, { id = "printers", text = "Drucker:" })
    local printers = api.listPrinters()
    if #printers == 0 then
      table.insert(rows, { id = "empty_printers", text = "(keine Drucker erkannt)" })
    else
      for _, printer in ipairs(printers) do
        table.insert(rows, { id = "printer", text = "P " .. printer.id })
      end
    end

    table.insert(rows, { id = "speakers", text = "Speaker:" })
    local speakers = api.listSpeakers()
    if #speakers == 0 then
      table.insert(rows, { id = "empty_speakers", text = "(kein Speaker erkannt)" })
    else
      for _, speaker in ipairs(speakers) do
        table.insert(rows, { id = "speaker", text = "S " .. speaker.id })
      end
    end

    local others = api.listPeripherals()
    table.insert(rows, { id = "all", text = "Alle Peripherals: " .. tostring(#others) })
    for _, device in ipairs(others) do
      table.insert(rows, {
        id = "device",
        text = tostring(device.id) .. " [" .. tostring(device.type) .. "]",
      })
    end
    return rows
  end

  function self:wallpaper_rows()
    local rows = {
      { id = "header", text = "Wallpaper (R zurueck, D Standard)" },
    }
    local current = api.getWallpaper()
    for _, name in ipairs(api.listWallpapers()) do
      local path = "data/wallpapers/" .. name
      local marker = path == current and "* " or "  "
      table.insert(rows, {
        id = "wallpaper",
        path = path,
        text = marker .. name,
        clickable = true,
      })
    end
    if #rows == 1 then
      table.insert(rows, { id = "empty", text = "(keine Wallpaper gefunden)" })
    end
    return rows
  end

  function self:rows()
    if self.view == "devices" then
      return self:device_rows()
    elseif self.view == "wallpapers" then
      return self:wallpaper_rows()
    end
    return self:main_rows()
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()
    local visible = math.max(1, rect.h - 1)
    if self.scroll > math.max(0, #rows - visible) then
      self.scroll = math.max(0, #rows - visible)
    end

    for screen_index = 1, visible do
      local index = self.scroll + screen_index
      local row = rows[index]
      term.setCursorPos(rect.x, rect.y + screen_index - 1)
      term.setBackgroundColor(theme.window)
      if row then
        term.setTextColor(row.clickable and theme.accent or theme.text)
        term.write(string.sub(row.text, 1, rect.w))
      else
        term.write(string.rep(" ", rect.w))
      end
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_key(key)
    local rows = self:rows()
    if key == keys.up then
      self.scroll = math.max(0, self.scroll - 1)
      return true
    elseif key == keys.down then
      self.scroll = math.min(math.max(0, #rows - 1), self.scroll + 1)
      return true
    elseif key == keys.r and self.view ~= "main" then
      self:set_view("main", "Zurueck zu Einstellungen.")
      return true
    elseif key == keys.d and self.view == "wallpapers" then
      local ok, err = api.resetWallpaper()
      self.message = ok and "Standard-Wallpaper wiederhergestellt." or tostring(err)
      return true
    end
    return false
  end

  function self:activate(row)
    if not row then
      return false
    end
    if self.view == "devices" then
      if row.id == "monitor" then
        local ok, role_or_err = api.nextMonitorRole(row.monitor_id)
        self.message = ok and ("Monitor " .. row.monitor_id .. ": " .. tostring(role_or_err)) or tostring(role_or_err)
        api.notify("Monitorrolle gespeichert.")
        return true
      end
      return row.clickable == true
    elseif self.view == "wallpapers" then
      if row.id == "wallpaper" then
        local ok, err = api.setWallpaper(row.path)
        self.message = ok and ("Wallpaper gesetzt: " .. row.path) or tostring(err)
        return true
      end
      return false
    end

    if row.id == "theme" then
      local ok, err = api.nextTheme()
      local theme = api.getTheme()
      self.message = ok and ("Theme gespeichert: " .. theme.name) or tostring(err)
      api.notify("Theme geaendert.")
      return true
    elseif row.id == "wallpaper" or row.id == "wallpaper_browser" then
      self:set_view("wallpapers", "Wallpaper per Klick auswaehlen.")
      return true
    elseif row.id == "network" then
      local value = not api.getSetting("network_autostart")
      api.setSetting("network_autostart", value)
      self.message = "Netzwerk-Autostart: " .. tostring(value)
      return true
    elseif row.id == "developer" then
      local value = not api.getSetting("developer_mode")
      api.setSetting("developer_mode", value)
      self.message = "Entwickler-Modus: " .. tostring(value)
      return true
    elseif row.id == "boot_animation" then
      local value = not api.getSetting("boot_animation")
      api.setSetting("boot_animation", value)
      self.message = "Boot-Animation: " .. tostring(value)
      return true
    elseif row.id == "boot_duration" then
      local value = next_value(api.getSetting("boot_animation_duration"), { 0.5, 1, 1.5, 2, 3 })
      api.setSetting("boot_animation_duration", value)
      self.message = "Boot-Dauer: " .. tostring(value) .. "s"
      return true
    elseif row.id == "boot_preview" then
      local ok = api.previewBootAnimation()
      self.message = ok and "Boot-Vorschau angezeigt." or "Boot-Vorschau nicht verfuegbar."
      return true
    elseif row.id == "shutdown_animation" then
      local value = not api.getSetting("shutdown_animation")
      api.setSetting("shutdown_animation", value)
      self.message = "Shutdown-Animation: " .. tostring(value)
      return true
    elseif row.id == "boot_sound" then
      local value = not api.getSetting("boot_sound")
      api.setSetting("boot_sound", value)
      self.message = "Boot-Sound: " .. tostring(value)
      return true
    elseif row.id == "shutdown_sound" then
      local value = not api.getSetting("shutdown_sound")
      api.setSetting("shutdown_sound", value)
      self.message = "Shutdown-Sound: " .. tostring(value)
      return true
    elseif row.id == "sound_volume" then
      local value = next_value(api.getSetting("system_sound_volume"), { 0.25, 0.5, 1, 2, 3 })
      api.setSetting("system_sound_volume", value)
      self.message = "Sound-Lautstaerke: " .. tostring(value)
      return true
    elseif row.id == "auto_redraw" then
      local value = next_value(api.getSetting("auto_redraw_interval"), { 0.5, 1, 2, 5 })
      api.setSetting("auto_redraw_interval", value)
      self.message = "Auto-Redraw: " .. tostring(value) .. "s"
      return true
    elseif row.id == "update_channel" then
      local value = next_value(api.getSetting("update_channel"), { "stable", "beta", "developer" })
      api.setSetting("update_channel", value)
      self.message = "Update-Kanal: " .. tostring(value)
      return true
    elseif row.id == "safe_mode" then
      if api.isSafeMode() then
        api.exitSafeMode()
        self.message = "Safe Mode deaktiviert."
      else
        api.enterSafeMode("settings")
        self.message = "Safe Mode fuer naechsten Start aktiviert."
      end
      return true
    elseif row.id == "displays" or row.id == "peripherals" or row.id == "speakers" then
      api.refreshPeripherals()
      self:set_view("devices", "Monitore per Klick Rollen zuweisen.")
      return true
    end
    return false
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      return self:handle_key(event[2])
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local y = event[4]
    local row_index = self.scroll + y - rect.y + 1
    local row = self:rows()[row_index]
    return self:activate(row)
  end

  return self
end

return settings_app
