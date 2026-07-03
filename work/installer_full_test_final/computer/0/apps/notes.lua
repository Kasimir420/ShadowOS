local notes = {}

function notes.create(api)
  local self = {
    path = api.path("data/notes.txt"),
    input = "",
    message = "Notizen-App aus lokalem Store.",
  }

  function self:ensure()
    local dir = api.path("data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
    if not fs.exists(self.path) then
      local handle = fs.open(self.path, "w")
      if handle then
        handle.write("")
        handle.close()
      end
    end
  end

  function self:read_lines()
    self:ensure()
    local handle = fs.open(self.path, "r")
    if not handle then
      return {}
    end
    local content = handle.readAll() or ""
    handle.close()
    local lines = {}
    for line in string.gmatch(content .. "\n", "([^\n]*)\n") do
      table.insert(lines, line)
    end
    return lines
  end

  function self:add_note(text)
    self:ensure()
    local handle = fs.open(self.path, "a")
    if handle then
      handle.writeLine(text)
      handle.close()
      self.message = "Notiz gespeichert."
      api.notify("Notiz gespeichert.")
    end
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:read_lines()
    local visible = math.max(1, rect.h - 3)
    local start = math.max(1, #rows - visible + 1)
    local y = rect.y
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, y)
    term.write(string.sub("Notizen", 1, rect.w))
    y = y + 1
    for index = start, #rows do
      term.setTextColor(theme.text)
      term.setCursorPos(rect.x, y)
      term.write(string.sub(rows[index], 1, rect.w))
      y = y + 1
      if y >= rect.y + rect.h - 1 then
        break
      end
    end
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub(self.message, 1, rect.w))
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub("Neu> " .. self.input, 1, rect.w))
  end

  function self:handle_event(event)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        if self.input ~= "" then
          self:add_note(self.input)
          self.input = ""
        end
        return true
      end
    end
    return false
  end

  return self
end

return notes
