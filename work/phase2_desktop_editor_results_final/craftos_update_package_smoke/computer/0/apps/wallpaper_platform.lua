local wallpaper_platform = {}

function wallpaper_platform.create(api)
  local self = {
    message = api.t("placeholder.future", "Zukunftsprojekt vorbereitet."),
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("app.wallpaper_platform.name", "Wallpaper-Plattform"), 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Upload, Download und Community-Wallpaper sind geplant.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return wallpaper_platform
