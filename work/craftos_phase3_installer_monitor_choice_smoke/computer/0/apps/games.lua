local games = {}

function games.create(api)
  local self = {
    selected = 1,
    message = api.t("games.help", "Enter startet das ausgewaehlte Spiel."),
  }

  local function game_list()
    return {
      { id = "snake", name = api.t("app.snake.name", "Snake"), description = "Tastaturspiel" },
    }
  end

  function self:render(rect)
    local theme = api.getTheme()
    local items = game_list()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("games.title", "Spiele"), 1, rect.w))
    for index, item in ipairs(items) do
      if index > rect.h - 3 then
        break
      end
      local marker = index == self.selected and ">" or " "
      term.setCursorPos(rect.x, rect.y + index + 1)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. item.name .. " - " .. item.description, 1, rect.w))
    end
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:launch_selected()
    local item = game_list()[self.selected]
    if item then
      api.launchApp(item.id)
      self.message = "Gestartet: " .. item.name
      return true
    end
    return false
  end

  function self:handle_event(event, rect)
    local items = game_list()
    if event[1] == "key" then
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(#items, self.selected + 1)
        return true
      elseif event[2] == keys.enter then
        return self:launch_selected()
      end
    elseif event[1] == "mouse_click" then
      local row = event[4] - rect.y - 1
      if row >= 1 and row <= #items then
        self.selected = row
        return self:launch_selected()
      end
    end
    return false
  end

  return self
end

return games
