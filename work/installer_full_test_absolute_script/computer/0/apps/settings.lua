local settings_app = {}

function settings_app.create(api)
  local self = {
    message = "Klick auf Theme, Wallpaper oder Entwickler-Modus.",
  }

  function self:render(rect)
    local values = api.getSettings()
    local theme = api.getTheme()
    local current_theme = theme and theme.name or tostring(values.theme)
    local rows = {
      "Benutzer: " .. tostring(values.username),
      "Hostname: " .. tostring(values.hostname),
      "Nickname: " .. tostring(values.nickname),
      "Theme: " .. current_theme,
      "Wallpaper: " .. tostring(values.wallpaper or "(kein)"),
      "Sprache: " .. tostring(values.language),
      "Netzwerk-Autostart: " .. tostring(values.network_autostart),
      "Modem: " .. tostring(values.modem_side or ""),
      "Entwickler-Modus: " .. tostring(values.developer_mode),
      "Safe Mode: " .. tostring(api.isSafeMode()),
      "Displays: " .. tostring(#api.listMonitors()),
    }

    for index, row in ipairs(rows) do
      term.setCursorPos(rect.x, rect.y + index - 1)
      term.setTextColor((index == 4 or index == 5 or index == 7) and theme.accent or theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(row, 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] ~= "mouse_click" then
      return false
    end
    local y = event[4]
    local row = y - rect.y + 1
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
      if api.isSafeMode() then
        api.exitSafeMode()
        self.message = "Safe Mode deaktiviert."
      else
        api.enterSafeMode("settings")
        self.message = "Safe Mode fuer naechsten Start aktiviert."
      end
      return true
    end
    return false
  end

  return self
end

return settings_app
