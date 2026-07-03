local file_manager = {}

local function display_path(path)
  if not path or path == "" then
    return "/"
  end
  return "/" .. path
end

local function parent(path)
  if not path or path == "" then
    return ""
  end
  local dir = fs.getDir(path)
  if dir == "." then
    return ""
  end
  return dir
end

function file_manager.create(api)
  local self = {
    path = "",
    view = "files",
    selected = 1,
    confirm_empty = false,
    message = "Enter oeffnet, D loescht, T Papierkorb.",
  }

  function self:list_files()
    local items = {}
    if self.path ~= "" then
      table.insert(items, {
        name = "..",
        path = parent(self.path),
        dir = true,
      })
    end

    if fs.exists(self.path) and fs.isDir(self.path) then
      local names = fs.list(self.path)
      table.sort(names)
      for _, name in ipairs(names) do
        local path = fs.combine(self.path, name)
        table.insert(items, {
          name = name,
          path = path,
          dir = fs.isDir(path),
        })
      end
    end
    return items
  end

  function self:list_items()
    if self.view == "trash" then
      local items = api.listTrash()
      for _, item in ipairs(items) do
        item.dir = false
        item.path = item.trash_path
      end
      return items
    end
    return self:list_files()
  end

  function self:clamp_selection()
    local count = #self:list_items()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
  end

  function self:open_selected()
    local item = self:list_items()[self.selected]
    if not item then
      return false
    end
    if self.view == "trash" then
      self.message = "R stellt wieder her, E leert Papierkorb."
      return true
    end
    if item.dir then
      self.path = item.path
      self.selected = 1
      self.message = "Ordner geoeffnet: " .. display_path(self.path)
    else
      self.message = "Datei angefordert: " .. item.name
      api.openFile(item.path)
    end
    return true
  end

  function self:delete_selected()
    local item = self:list_items()[self.selected]
    if not item or self.view ~= "files" then
      return false
    end
    local ok, err = api.moveToTrash(item.path)
    self.message = ok and ("In Papierkorb: " .. item.name) or tostring(err)
    self:clamp_selection()
    return true
  end

  function self:restore_selected()
    local item = self:list_items()[self.selected]
    if not item or self.view ~= "trash" then
      return false
    end
    local ok, err = api.restoreTrash(item.trash_path)
    self.message = ok and ("Wiederhergestellt: " .. item.name) or tostring(err)
    self:clamp_selection()
    return true
  end

  function self:empty_trash()
    if self.view ~= "trash" then
      return false
    end
    if not self.confirm_empty then
      self.confirm_empty = true
      self.message = "Zum endgueltigen Leeren erneut E druecken."
      return true
    end
    local ok, err = api.emptyTrash()
    self.confirm_empty = false
    self.message = ok and "Papierkorb geleert." or tostring(err)
    return true
  end

  function self:toggle_trash()
    self.view = self.view == "trash" and "files" or "trash"
    self.selected = 1
    self.confirm_empty = false
    self.message = self.view == "trash" and "Papierkorb: R Wiederherstellen, E Leeren." or "Dateien: D loescht in Papierkorb."
    return true
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:clamp_selection()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    local title = self.view == "trash" and api.t("files.trash", "Papierkorb") or (api.t("files.path", "Pfad") .. ": " .. display_path(self.path))
    term.write(string.sub(title, 1, rect.w))

    local items = self:list_items()
    local max_items = rect.h - 3
    for index = 1, math.min(#items, max_items) do
      local item = items[index]
      local marker = index == self.selected and ">" or " "
      local kind = item.dir and "[D] " or "[F] "
      local label = item.name or fs.getName(item.path or "")
      if self.view == "trash" then
        kind = "[T] "
        label = tostring(item.name) .. " -> /" .. tostring(item.original_path)
      end
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == self.selected and theme.accent or (item.dir and theme.warning or theme.text))
      term.write(string.sub(marker .. kind .. label, 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("Enter Oeffnen  D Loeschen  T Papierkorb  R Restore  E Leeren", 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        self.confirm_empty = false
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #self:list_items()), self.selected + 1)
        self.confirm_empty = false
        return true
      elseif event[2] == keys.enter then
        self.confirm_empty = false
        return self:open_selected()
      elseif event[2] == keys.d then
        self.confirm_empty = false
        return self:delete_selected()
      elseif event[2] == keys.t then
        return self:toggle_trash()
      elseif event[2] == keys.r then
        self.confirm_empty = false
        return self:restore_selected()
      elseif event[2] == keys.e then
        return self:empty_trash()
      end
      return false
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    if x < rect.x or x >= rect.x + rect.w or y <= rect.y or y >= rect.y + rect.h - 2 then
      return false
    end
    local index = y - rect.y
    if self:list_items()[index] then
      self.selected = index
      self.confirm_empty = false
      return self:open_selected()
    end
    return false
  end

  return self
end

return file_manager
