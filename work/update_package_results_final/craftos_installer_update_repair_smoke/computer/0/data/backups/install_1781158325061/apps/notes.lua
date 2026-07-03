local notes = {}

local function sanitize_name(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  text = string.gsub(text, "[^%w%._%- ]", "_")
  text = string.gsub(text, "%s+", "_")
  if text == "" then
    text = "notiz"
  end
  return string.sub(text, 1, 24)
end

function notes.create(api)
  local self = {
    dir = api.path("data/notes"),
    mode = "list",
    selected = 1,
    current_path = nil,
    buffer = "",
    message = "N neue Notiz, Enter bearbeiten, D loeschen.",
  }

  function self:ensure()
    local data_dir = api.path("data")
    if not fs.exists(data_dir) then
      fs.makeDir(data_dir)
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:list_notes()
    self:ensure()
    local result = {}
    for _, name in ipairs(fs.list(self.dir)) do
      local path = fs.combine(self.dir, name)
      if not fs.isDir(path) and string.sub(name, -4) == ".txt" then
        table.insert(result, {
          name = name,
          path = path,
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name < b.name
    end)
    return result
  end

  function self:read_file(path)
    local handle = fs.open(path, "r")
    if not handle then
      return ""
    end
    local content = handle.readAll() or ""
    handle.close()
    return content
  end

  function self:write_file(path, content)
    local handle = fs.open(path, "w")
    if not handle then
      return false
    end
    handle.write(content or "")
    handle.close()
    return true
  end

  function self:new_note()
    self:ensure()
    local index = #self:list_notes() + 1
    local path
    repeat
      path = fs.combine(self.dir, "notiz_" .. tostring(index) .. ".txt")
      index = index + 1
    until not fs.exists(path)
    self.current_path = path
    self.buffer = ""
    self.mode = "edit"
    self.message = "Neue Notiz. F1 speichert, F2 zurueck."
    return true
  end

  function self:open_selected()
    local item = self:list_notes()[self.selected]
    if not item then
      self.message = "Keine Notiz ausgewaehlt."
      return true
    end
    self.current_path = item.path
    self.buffer = self:read_file(item.path)
    self.mode = "edit"
    self.message = "Bearbeiten. F1 speichert, F2 zurueck."
    return true
  end

  function self:save_current()
    self:ensure()
    local path = self.current_path
    if not path then
      local first_line = string.match(self.buffer, "([^\n]+)") or "notiz"
      path = fs.combine(self.dir, sanitize_name(first_line) .. ".txt")
      local index = 1
      while fs.exists(path) do
        path = fs.combine(self.dir, sanitize_name(first_line) .. "_" .. tostring(index) .. ".txt")
        index = index + 1
      end
      self.current_path = path
    end
    local ok = self:write_file(path, self.buffer)
    self.message = ok and "Notiz gespeichert." or "Notiz konnte nicht gespeichert werden."
    if ok then
      api.notify("Notiz gespeichert.")
    end
    return true
  end

  function self:delete_selected()
    local item = self:list_notes()[self.selected]
    if not item then
      self.message = "Keine Notiz ausgewaehlt."
      return true
    end
    fs.delete(item.path)
    self.message = "Notiz geloescht: " .. item.name
    self.selected = math.max(1, math.min(self.selected, #self:list_notes()))
    return true
  end

  function self:render_list(rect, theme)
    local items = self:list_notes()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("notes.title", "Notizen"), 1, rect.w))
    for index = 1, math.min(#items, rect.h - 3) do
      local item = items[index]
      local marker = index == self.selected and ">" or " "
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. item.name, 1, rect.w))
    end
    if #items == 0 then
      term.setCursorPos(rect.x, rect.y + 1)
      term.setTextColor(theme.muted)
      term.write("(keine Notizen)")
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("N Neu  Enter Oeffnen  D Loeschen", 1, rect.w))
  end

  function self:render_edit(rect, theme)
    local title = self.current_path and fs.getName(self.current_path) or "Neue Notiz"
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(title, 1, rect.w))
    local lines = {}
    for line in string.gmatch((self.buffer or "") .. "\n", "([^\n]*)\n") do
      table.insert(lines, line)
    end
    for index = 1, math.min(#lines, rect.h - 3) do
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(theme.text)
      term.write(string.sub(lines[index], 1, rect.w))
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("F1 Speichern  F2 Liste  Enter neue Zeile", 1, rect.w))
  end

  function self:render(rect)
    local theme = api.getTheme()
    if self.mode == "edit" then
      self:render_edit(rect, theme)
    else
      self:render_list(rect, theme)
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if self.mode == "edit" then
      if event[1] == "char" then
        self.buffer = self.buffer .. event[2]
        return true
      elseif event[1] == "key" then
        if event[2] == keys.backspace then
          self.buffer = string.sub(self.buffer, 1, -2)
          return true
        elseif event[2] == keys.enter then
          self.buffer = self.buffer .. "\n"
          return true
        elseif event[2] == keys.f1 then
          return self:save_current()
        elseif event[2] == keys.f2 then
          self.mode = "list"
          self.current_path = nil
          self.buffer = ""
          self.message = "Zurueck zur Liste."
          return true
        end
      end
      if event[1] == "mouse_click" and rect and event[4] >= rect.y + 1 and event[4] <= rect.y + rect.h - 3 and api.openKeyboard then
        local ok, value = api.openKeyboard("Notiz", self.buffer)
        if ok then
          self.buffer = value or ""
          self.message = "Text uebernommen. F1 speichert."
        end
        return true
      end
      return false
    end

    if event[1] == "key" then
      local count = #self:list_notes()
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, count), self.selected + 1)
        return true
      elseif event[2] == keys.n then
        return self:new_note()
      elseif event[2] == keys.enter then
        return self:open_selected()
      elseif event[2] == keys.d then
        return self:delete_selected()
      end
      return false
    elseif event[1] == "mouse_click" then
      local row = event[4] - rect.y
      if row >= 1 and row <= #self:list_notes() then
        self.selected = row
        return self:open_selected()
      end
    end
    return false
  end

  return self
end

return notes
