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

local function bool_text(value)
  return tostring(value == true)
end

function settings_app.create(api)
  local self = {
    view = "main",
    scroll = 0,
    message = api.t("settings.help", "Klick auf Eintrag, Pfeile zum Scrollen."),
    confirm_desktop_reset = false,
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  local function scale_label(value)
    return t("settings.scale." .. tostring(value or "normal"), tostring(value or "normal"))
  end

  local function spacing_label(value)
    value = tonumber(value) or 12
    if value <= 8 then
      return "Klein"
    elseif value >= 16 then
      return "Gross"
    end
    return "Normal"
  end

  local function language_label(id)
    for _, language in ipairs(api.listLanguages()) do
      if language.id == id then
        return language.name
      end
    end
    return tostring(id)
  end

  local function screensaver_label(id)
    for _, screensaver in ipairs(api.listScreensavers()) do
      if screensaver.id == id then
        return screensaver.name
      end
    end
    return tostring(id)
  end

  local function screensaver_timeout_label(value)
    value = tonumber(value) or 0
    if value <= 0 then
      return "Nie"
    elseif value <= 60 then
      return "1 Minute"
    elseif value <= 300 then
      return "5 Minuten"
    elseif value <= 600 then
      return "10 Minuten"
    end
    return "30 Minuten"
  end

  function self:set_view(view, message)
    self.view = view
    self.scroll = 0
    self.confirm_desktop_reset = false
    self.message = message or self.message
  end

  function self:main_rows()
    local values = api.getSettings()
    local theme = api.getTheme()
    local current_theme = theme and theme.name or tostring(values.theme)
    local peripherals = api.getPeripheralSummary()
    local speakers = api.listSpeakers()
    local printers = api.listPrinters()
    local mc_date = api.getMinecraftDate()
    local language = api.getLanguage()
    return {
      { id = "language", text = t("settings.language", "Sprache") .. ": " .. language_label(language), clickable = true },
      { id = "ui_scale", text = t("settings.ui_scale", "UI-Skalierung") .. ": " .. scale_label(values.ui_scale), clickable = true },
      { id = "minecraft_day", text = t("settings.minecraft_day", "Minecraft-Tag") .. ": " .. tostring(values.minecraft_day or 0) .. " (+1)", clickable = true },
      { id = "minecraft_date", text = t("settings.minecraft_date", "Minecraft-Datum") .. ": " .. tostring(mc_date.text or ""), clickable = false },
      { id = "username", text = "Benutzer: " .. tostring(values.username) },
      { id = "hostname", text = "Hostname: " .. tostring(values.hostname) },
      { id = "nickname", text = "Nickname: " .. tostring(values.nickname) },
      { id = "theme", text = "Theme: " .. current_theme, clickable = true },
      { id = "wallpaper", text = "Wallpaper: " .. tostring(values.wallpaper or "(kein)"), clickable = true },
      { id = "network", text = "Netzwerk-Autostart: " .. bool_text(values.network_autostart), clickable = true },
      { id = "modem", text = "Modem: " .. tostring(values.modem_side or "") },
      { id = "developer", text = "Entwickler-Modus: " .. bool_text(values.developer_mode), clickable = true },
      { id = "developer_debug", text = "Debug-Informationen anzeigen: " .. bool_text(values.developer_show_debug), clickable = values.developer_mode == true, disabled = values.developer_mode ~= true },
      { id = "developer_perf", text = "Performance-Monitor aktivieren: " .. bool_text(values.developer_performance_monitor ~= false), clickable = values.developer_mode == true, disabled = values.developer_mode ~= true },
      { id = "developer_tools_visible", text = "Developer-Tools-App anzeigen: " .. bool_text(values.developer_tools_visible ~= false), clickable = values.developer_mode == true, disabled = values.developer_mode ~= true },
      { id = "boot_animation", text = "Boot-Animation: " .. bool_text(values.boot_animation), clickable = true },
      { id = "boot_duration", text = "Boot-Dauer: " .. tostring(values.boot_animation_duration or 1) .. "s", clickable = true },
      { id = "boot_preview", text = "Boot-Vorschau anzeigen", clickable = true },
      { id = "shutdown_animation", text = "Shutdown-Animation: " .. bool_text(values.shutdown_animation), clickable = true },
      { id = "boot_sound", text = "Boot-Sound: " .. bool_text(values.boot_sound), clickable = true },
      { id = "shutdown_sound", text = "Shutdown-Sound: " .. bool_text(values.shutdown_sound), clickable = true },
      { id = "sound_volume", text = "Sound-Lautstaerke: " .. tostring(values.system_sound_volume or 1), clickable = true },
      { id = "screensaver_enabled", text = "Bildschirmschoner: " .. bool_text(values.screensaver_enabled ~= false), clickable = true },
      { id = "screensaver", text = "Bildschirmschoner-Auswahl: " .. screensaver_label(api.getScreensaver()), clickable = true },
      { id = "screensaver_timeout", text = "Bildschirmschoner-Timeout: " .. screensaver_timeout_label(values.screensaver_timeout), clickable = true },
      { id = "screensaver_preview", text = "Bildschirmschoner-Vorschau", clickable = true },
      { id = "auto_redraw", text = "Auto-Redraw: " .. tostring(values.auto_redraw_interval or 1) .. "s", clickable = true },
      { id = "taskbar_storage", text = "Taskleisten-Speicheranzeige: " .. bool_text(values.taskbar_storage), clickable = true },
      { id = "update_channel", text = "Update-Kanal: " .. tostring(values.update_channel or "stable"), clickable = true },
      { id = "desktop_settings", text = "Desktop-Einstellungen", clickable = true },
      { id = "safe_mode", text = "Safe Mode: " .. bool_text(api.isSafeMode()), clickable = true },
      { id = "wallpaper_browser", text = t("settings.wallpaper_select", "Wallpaper-Auswahl"), clickable = true },
      { id = "displays", text = t("settings.displays", "Displays") .. ": " .. tostring(#api.listMonitors()), clickable = true },
      { id = "peripherals", text = t("settings.peripherals", "Peripherie") .. ": " .. tostring(peripherals.total) .. " erkannt", clickable = true },
      { id = "printers", text = t("settings.printers", "Drucker") .. ": " .. tostring(#printers), clickable = true },
      { id = "speakers", text = t("settings.speakers", "Speaker") .. ": " .. tostring(#speakers), clickable = true },
    }
  end

  function self:device_rows()
    local rows = {
      { id = "header", text = t("settings.devices", "Geraete") .. " (" .. t("settings.back", "R: zurueck") .. ")" },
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

    table.insert(rows, { id = "printers", text = t("settings.printers", "Drucker") .. ":" })
    local printers = api.listPrinters()
    if #printers == 0 then
      table.insert(rows, { id = "empty_printers", text = "(keine Drucker erkannt)" })
    else
      for _, printer in ipairs(printers) do
        local marker = printer.default and "* " or "  "
        table.insert(rows, { id = "printer", printer_id = printer.id, text = marker .. "P " .. printer.id, clickable = true })
      end
    end

    table.insert(rows, { id = "speakers", text = t("settings.speakers", "Speaker") .. ":" })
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

  function self:desktop_rows()
    local values = api.getSettings()
    local rows = {
      { id = "header", text = "Desktop-Einstellungen (" .. t("settings.back", "R: zurueck") .. ")" },
      { id = "desktop_edit", text = "Icons frei verschieben: " .. bool_text(values.desktop_edit_mode == true), clickable = true },
      { id = "desktop_auto", text = "Automatische Sortierung: " .. bool_text(values.desktop_auto_arrange ~= false), clickable = true },
      { id = "desktop_spacing", text = "Icon-Abstand: " .. spacing_label(values.desktop_icon_spacing), clickable = true },
      { id = "desktop_save", text = "Layout speichern", clickable = true },
      { id = "desktop_load", text = "Layout laden", clickable = true },
      { id = "desktop_arrange", text = "Icons jetzt neu anordnen", clickable = true },
      { id = "desktop_reset", text = self.confirm_desktop_reset and "Desktop wirklich zuruecksetzen?" or "Desktop zuruecksetzen", clickable = true },
    }
    table.insert(rows, { id = "desktop_hint", text = "Bearbeitungsmodus: Icon antippen, Ziel antippen oder ziehen." })
    for _, icon in ipairs(api.listDesktopIcons()) do
      table.insert(rows, {
        id = "desktop_icon",
        icon_id = icon.id,
        x = icon.x,
        y = icon.y,
        text = "Icon " .. tostring(icon.label or icon.id) .. " @ " .. tostring(icon.x) .. "," .. tostring(icon.y),
        clickable = true,
      })
    end
    return rows
  end

  function self:wallpaper_rows()
    local rows = {
      { id = "header", text = t("settings.wallpaper_select", "Wallpaper-Auswahl") .. " (" .. t("settings.back", "R: zurueck") .. ", D " .. t("settings.default", "Standard") .. ", C Save)" },
    }
    local current = api.getWallpaper()
    table.insert(rows, { id = "current", text = t("settings.wallpaper_current", "Aktuell") .. ": " .. tostring(current or "") })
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
    if #rows == 2 then
      table.insert(rows, { id = "empty", text = "(keine Wallpaper gefunden)" })
    end
    return rows
  end

  function self:rows()
    if self.view == "devices" then
      return self:device_rows()
    elseif self.view == "wallpapers" then
      return self:wallpaper_rows()
    elseif self.view == "desktop" then
      return self:desktop_rows()
    end
    return self:main_rows()
  end

  function self:draw_wallpaper_preview(rect, theme)
    if self.view ~= "wallpapers" or rect.w < 42 then
      return
    end
    local current = api.getWallpaper()
    if not current or current == "" then
      return
    end
    local path = api.path(current)
    if not fs.exists(path) then
      return
    end
    local ok, image = pcall(paintutils.loadImage, path)
    if not ok or not image then
      return
    end
    local preview_x = rect.x + math.floor(rect.w / 2) + 2
    local preview_y = rect.y + 2
    term.setCursorPos(preview_x, rect.y)
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(t("settings.wallpaper_preview", "Vorschau"), 1, math.max(1, rect.x + rect.w - preview_x)))
    paintutils.drawImage(image, preview_x, preview_y)
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()
    local visible = math.max(1, rect.h - 1)
    local text_w = rect.w
    if self.view == "wallpapers" and rect.w >= 42 then
      text_w = math.floor(rect.w / 2)
    end
    if self.scroll > math.max(0, #rows - visible) then
      self.scroll = math.max(0, #rows - visible)
    end

    for screen_index = 1, visible do
      local index = self.scroll + screen_index
      local row = rows[index]
      term.setCursorPos(rect.x, rect.y + screen_index - 1)
      term.setBackgroundColor(theme.window)
      if row then
        term.setTextColor(row.disabled and theme.muted or (row.clickable and theme.accent or theme.text))
        term.write(string.sub(row.text, 1, text_w))
      else
        term.write(string.rep(" ", text_w))
      end
    end

    self:draw_wallpaper_preview(rect, theme)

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
    elseif key == keys.a and self.view == "desktop" then
      api.arrangeDesktopIcons()
      self.message = "Desktop neu angeordnet."
      return true
    elseif key == keys.d and self.view == "desktop" then
      if self.confirm_desktop_reset then
        api.resetDesktopIcons()
        api.setSetting("desktop_edit_mode", false)
        self.confirm_desktop_reset = false
        self.message = "Desktop zurueckgesetzt."
      else
        self.confirm_desktop_reset = true
        self.message = "Zum Zuruecksetzen erneut D druecken."
      end
      return true
    elseif key == keys.d and self.view == "wallpapers" then
      local ok, err = api.resetWallpaper()
      self.message = ok and t("settings.wallpaper_restore", "Standard-Wallpaper wiederhergestellt.") or tostring(err)
      return true
    elseif key == keys.c and self.view == "wallpapers" then
      local ok, path_or_err = api.saveCurrentWallpaper()
      self.message = ok and ("Wallpaper gespeichert: " .. tostring(path_or_err)) or tostring(path_or_err)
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
      elseif row.id == "printer" then
        local ok, err = api.setDefaultPrinter(row.printer_id)
        self.message = ok and ("Standarddrucker: " .. row.printer_id) or tostring(err)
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
    elseif self.view == "desktop" then
      if row.id ~= "desktop_reset" then
        self.confirm_desktop_reset = false
      end
      if row.id == "desktop_edit" then
        local value = not api.getSetting("desktop_edit_mode")
        api.setSetting("desktop_edit_mode", value)
        if value then
          api.setSetting("desktop_auto_arrange", false)
        end
        self.message = "Icons frei verschieben: " .. tostring(value)
        return true
      elseif row.id == "desktop_auto" then
        local value = not api.getSetting("desktop_auto_arrange")
        api.setSetting("desktop_auto_arrange", value)
        if value then
          api.setSetting("desktop_edit_mode", false)
          api.arrangeDesktopIcons()
        end
        self.message = "Automatische Sortierung: " .. tostring(value)
        return true
      elseif row.id == "desktop_spacing" then
        local value = next_value(api.getSetting("desktop_icon_spacing"), { 8, 12, 16 })
        api.setSetting("desktop_icon_spacing", value)
        if api.getSetting("desktop_auto_arrange") ~= false then
          api.arrangeDesktopIcons()
        end
        self.message = "Icon-Abstand: " .. spacing_label(value)
        return true
      elseif row.id == "desktop_save" then
        local ok = api.saveDesktopLayout()
        self.message = ok and "Desktop-Layout gespeichert." or "Desktop-Layout konnte nicht gespeichert werden."
        return true
      elseif row.id == "desktop_load" then
        local ok, err = api.loadDesktopLayout()
        self.message = ok and "Desktop-Layout geladen." or tostring(err or "Desktop-Layout konnte nicht geladen werden.")
        return true
      elseif row.id == "desktop_arrange" then
        api.arrangeDesktopIcons()
        self.message = "Desktop neu angeordnet."
        return true
      elseif row.id == "desktop_reset" then
        if self.confirm_desktop_reset then
          api.resetDesktopIcons()
          api.setSetting("desktop_edit_mode", false)
          self.confirm_desktop_reset = false
          self.message = "Desktop zurueckgesetzt."
        else
          self.confirm_desktop_reset = true
          self.message = "Zum Zuruecksetzen erneut klicken."
        end
        return true
      elseif row.id == "desktop_icon" then
        api.setSetting("desktop_auto_arrange", false)
        api.setSetting("desktop_edit_mode", true)
        api.moveDesktopIcon(row.icon_id, (row.x or 2) + 2, (row.y or 5) + 1)
        self.message = "Icon verschoben: " .. tostring(row.icon_id)
        return true
      end
      return row.clickable == true
    end

    if row.id == "language" then
      local value = next_value(api.getLanguage(), { "de", "en" })
      local ok, err = api.setLanguage(value)
      self.message = ok and t("settings.language_changed", "Sprache gespeichert.") or tostring(err)
      return true
    elseif row.id == "ui_scale" then
      local value = next_value(api.getSetting("ui_scale"), { "small", "normal", "large" })
      api.setSetting("ui_scale", value)
      self.message = t("settings.scale_changed", "UI-Skalierung gespeichert.") .. " " .. scale_label(value)
      return true
    elseif row.id == "minecraft_day" then
      local value = api.setMinecraftDay((tonumber(api.getSetting("minecraft_day")) or 0) + 1)
      self.message = t("settings.mc_day_changed", "Minecraft-Tag gespeichert.") .. " " .. tostring(value)
      return true
    elseif row.id == "theme" then
      local ok, err = api.nextTheme()
      local theme = api.getTheme()
      self.message = ok and ("Theme gespeichert: " .. theme.name) or tostring(err)
      api.notify("Theme geaendert.")
      return true
    elseif row.id == "wallpaper" or row.id == "wallpaper_browser" then
      self:set_view("wallpapers", t("settings.wallpaper_hint", "Wallpaper per Klick auswaehlen."))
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
    elseif row.id == "developer_debug" then
      if not api.getSetting("developer_mode") then
        self.message = "Entwicklermodus ist deaktiviert."
        return true
      end
      local value = not api.getSetting("developer_show_debug")
      api.setSetting("developer_show_debug", value)
      self.message = "Debug-Informationen: " .. tostring(value)
      return true
    elseif row.id == "developer_perf" then
      if not api.getSetting("developer_mode") then
        self.message = "Entwicklermodus ist deaktiviert."
        return true
      end
      local value = not (api.getSetting("developer_performance_monitor") ~= false)
      api.setSetting("developer_performance_monitor", value)
      self.message = "Performance-Monitor: " .. tostring(value)
      return true
    elseif row.id == "developer_tools_visible" then
      if not api.getSetting("developer_mode") then
        self.message = "Entwicklermodus ist deaktiviert."
        return true
      end
      local value = not (api.getSetting("developer_tools_visible") ~= false)
      api.setSetting("developer_tools_visible", value)
      self.message = "Developer-Tools-App anzeigen: " .. tostring(value)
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
    elseif row.id == "screensaver_enabled" then
      local value = api.toggleScreensaver()
      self.message = "Bildschirmschoner: " .. tostring(value)
      return true
    elseif row.id == "screensaver" then
      local current = api.getScreensaver()
      local list = api.listScreensavers()
      local ids = {}
      for _, item in ipairs(list) do
        table.insert(ids, item.id)
      end
      local value = next_value(current, ids)
      api.setScreensaver(value)
      self.message = "Bildschirmschoner: " .. screensaver_label(value)
      return true
    elseif row.id == "screensaver_timeout" then
      local value = next_value(api.getSetting("screensaver_timeout"), { 0, 60, 300, 600, 1800 })
      api.setSetting("screensaver_timeout", value)
      self.message = "Bildschirmschoner-Timeout: " .. screensaver_timeout_label(value)
      return true
    elseif row.id == "screensaver_preview" then
      local ok = api.previewScreensaver()
      self.message = ok and "Bildschirmschoner-Vorschau angezeigt." or "Vorschau nicht verfuegbar."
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
    elseif row.id == "taskbar_storage" then
      local value = not api.getSetting("taskbar_storage")
      api.setSetting("taskbar_storage", value)
      self.message = "Taskleisten-Speicheranzeige: " .. tostring(value)
      return true
    elseif row.id == "update_channel" then
      local value = next_value(api.getSetting("update_channel"), { "stable", "beta", "developer" })
      api.setSetting("update_channel", value)
      self.message = "Update-Kanal: " .. tostring(value)
      return true
    elseif row.id == "desktop_settings" then
      self:set_view("desktop", "Desktop-Einstellungen.")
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
    elseif row.id == "displays" or row.id == "peripherals" or row.id == "speakers" or row.id == "printers" then
      api.refreshPeripherals()
      api.refreshPrinters()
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
