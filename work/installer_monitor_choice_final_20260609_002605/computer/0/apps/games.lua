local games = {}

function games.create(api)
  local self = {
    message = "Spiele-Bereich vorbereitet.",
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Spiele", 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Dieser Bereich ist fuer Mini-Games vorbereitet.", 1, rect.w))
    term.setCursorPos(rect.x, rect.y + 4)
    term.write(string.sub("/apps/games/ und /data/games/ sind angelegt.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return games
