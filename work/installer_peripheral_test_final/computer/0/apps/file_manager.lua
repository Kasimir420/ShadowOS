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
    message = "Klick auf Ordner zum Oeffnen.",
  }

  function self:list_items()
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

  function self:render(rect)
    local theme = api.getTheme()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Pfad: " .. display_path(self.path), 1, rect.w))

    local items = self:list_items()
    local max_items = rect.h - 3
    for index = 1, math.min(#items, max_items) do
      local item = items[index]
      local marker = item.dir and "[D] " or "[F] "
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(item.dir and theme.warning or theme.text)
      term.write(string.sub(marker .. item.name, 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    if x < rect.x or x >= rect.x + rect.w or y <= rect.y or y >= rect.y + rect.h - 1 then
      return false
    end
    local index = y - rect.y
    local item = self:list_items()[index]
    if not item then
      return false
    end

    if item.dir then
      self.path = item.path
      self.message = "Ordner geoeffnet: " .. display_path(self.path)
    else
      self.message = "Datei angefordert: " .. item.name
      api.openFile(item.path)
    end
    return true
  end

  return self
end

return file_manager
