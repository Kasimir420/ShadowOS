local browser = {}

function browser.create(api)
  local self = {
    message = api.t("placeholder.future", "Zukunftsprojekt vorbereitet."),
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("app.browser.name", "Browser"), 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("HTTP, Favoriten, Verlauf und Downloads sind geplant.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return browser
