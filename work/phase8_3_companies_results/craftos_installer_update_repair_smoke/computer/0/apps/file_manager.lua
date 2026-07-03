local file_manager = {}

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

local function normalize(path)
  path = tostring(path or "")
  if string.sub(path, 1, 1) == "/" then
    path = string.sub(path, 2)
  end
  if path == "." then
    return ""
  end
  return fs.combine("", path)
end

local function display_path(path)
  path = normalize(path)
  if path == "" then
    return "/"
  end
  return "/" .. path
end

local function parent(path)
  path = normalize(path)
  if path == "" then
    return ""
  end
  local dir = fs.getDir(path)
  if dir == "." then
    return ""
  end
  return dir
end

local function format_bytes(value)
  value = tonumber(value)
  if not value then
    return "-"
  end
  local units = { "B", "KB", "MB", "GB" }
  local index = 1
  while value >= 1024 and index < #units do
    value = value / 1024
    index = index + 1
  end
  if index == 1 then
    return tostring(math.floor(value)) .. " " .. units[index]
  end
  return string.format("%.1f %s", value, units[index])
end

local function extension_type(name, is_dir)
  if is_dir then
    return "Ordner"
  end
  local ext = string.match(string.lower(tostring(name or "")), "%.([%w_%-]+)$")
  if ext == "lua" then
    return "Lua"
  elseif ext == "cfg" then
    return "Config"
  elseif ext == "txt" or ext == "md" then
    return "Text"
  elseif ext == "nfp" then
    return "Bild"
  elseif ext == "log" then
    return "Log"
  elseif ext == "json" then
    return "JSON"
  elseif ext and ext ~= "" then
    return string.upper(ext)
  end
  return "Datei"
end

local function safe_size(path, is_dir)
  if is_dir then
    return nil
  end
  local ok, size = pcall(fs.getSize, path)
  if ok and type(size) == "number" then
    return size
  end
  return nil
end

local function clean_name(name)
  name = trim(name)
  name = string.gsub(name, "[/\\:]", "_")
  name = string.gsub(name, "^%.+$", "")
  return trim(name)
end

local function pad(text, width)
  text = tostring(text or "")
  if #text > width then
    return string.sub(text, 1, math.max(0, width - 1)) .. ">"
  end
  return text .. string.rep(" ", math.max(0, width - #text))
end

function file_manager.create(api)
  local self = {
    path = "",
    view = "files",
    selected = 1,
    scroll = 0,
    confirm_delete = nil,
    confirm_empty = false,
    message = "Enter oeffnet, N Ordner, R umbenennen, D loescht.",
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  function self:storage_line()
    local ok, storage = pcall(api.getStorageInfo)
    storage = ok and storage or {}
    local usage = tostring(storage.percent_text or "unbekannt")
    local free = tostring(storage.free_text or "unbekannt")
    return "Speicher: " .. usage .. " belegt, " .. free .. " frei"
  end

  local function real_path(path)
    if api.path then
      return api.path(normalize(path))
    end
    return normalize(path)
  end

  function self:file_item(name, path, physical_path)
    physical_path = physical_path or real_path(path)
    local is_dir = fs.isDir(physical_path)
    return {
      name = name,
      path = path,
      dir = is_dir,
      type = extension_type(name, is_dir),
      size = safe_size(physical_path, is_dir),
    }
  end

  function self:list_files()
    local items = {}
    local path = normalize(self.path)
    if path ~= "" then
      table.insert(items, {
        name = "..",
        path = parent(path),
        dir = true,
        parent = true,
        type = "Zurueck",
        size = nil,
      })
    end

    local physical_path = real_path(path)
    if fs.exists(physical_path) and fs.isDir(physical_path) then
      local names = fs.list(physical_path)
      table.sort(names, function(a, b)
        local ap = fs.combine(physical_path, a)
        local bp = fs.combine(physical_path, b)
        local ad = fs.isDir(ap)
        local bd = fs.isDir(bp)
        if ad ~= bd then
          return ad
        end
        return string.lower(a) < string.lower(b)
      end)
      for _, name in ipairs(names) do
        local child_path = fs.combine(path, name)
        local child_physical_path = fs.combine(physical_path, name)
        table.insert(items, self:file_item(name, child_path, child_physical_path))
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
        item.type = "Papierkorb"
        item.size = safe_size(item.trash_path, false)
      end
      return items
    end
    return self:list_files()
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:list_items() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:list_items()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
    local visible = self:visible_rows(rect)
    if count > 0 then
      if self.selected < self.scroll + 1 then
        self.scroll = self.selected - 1
      elseif self.selected > self.scroll + visible then
        self.scroll = self.selected - visible
      end
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
  end

  function self:scroll_by(delta, rect)
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local items = self:list_items()
    if #items > 0 then
      local first = self.scroll + 1
      local last = math.min(#items, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:selected_item()
    self:clamp()
    return self:list_items()[self.selected]
  end

  function self:open_selected()
    local item = self:selected_item()
    if not item then
      self.message = "Kein Eintrag ausgewaehlt."
      return true
    end
    self.confirm_delete = nil
    if self.view == "trash" then
      self.message = "R stellt wieder her, E leert Papierkorb."
      return true
    end
    if item.dir then
      self.path = normalize(item.path)
      self.selected = 1
      self.scroll = 0
      self.message = item.parent and "Zurueck: " .. display_path(self.path) or ("Ordner geoeffnet: " .. display_path(self.path))
    else
      self.message = "Datei geoeffnet: " .. tostring(item.name)
      api.openFile(item.path)
    end
    return true
  end

  function self:create_folder()
    if self.view ~= "files" then
      self.message = "Ordner nur in Dateien erstellbar."
      return true
    end
    local ok, value = api.openKeyboard("Neuer Ordner", "Neuer Ordner")
    if not ok then
      self.message = "Ordner-Erstellung abgebrochen."
      return true
    end
    local name = clean_name(value)
    if name == "" then
      self.message = "Ordnername fehlt."
      return true
    end
    local target = fs.combine(normalize(self.path), name)
    local created, err = api.createFolder(target)
    if created then
      self.message = "Ordner erstellt: " .. name
      self.selected = 1
      self.scroll = 0
    else
      self.message = tostring(err or "Ordner konnte nicht erstellt werden.")
    end
    return true
  end

  function self:rename_selected()
    local item = self:selected_item()
    if not item or self.view ~= "files" or item.parent then
      self.message = "Dieser Eintrag kann nicht umbenannt werden."
      return true
    end
    local ok, value = api.openKeyboard("Umbenennen", item.name)
    if not ok then
      self.message = "Umbenennen abgebrochen."
      return true
    end
    local name = clean_name(value)
    if name == "" then
      self.message = "Neuer Name fehlt."
      return true
    end
    local target = fs.combine(parent(item.path), name)
    local renamed, err = api.renamePath(item.path, target)
    if renamed then
      self.message = "Umbenannt: " .. name
      self.confirm_delete = nil
      self:clamp()
    else
      self.message = tostring(err or "Umbenennen fehlgeschlagen.")
    end
    return true
  end

  function self:delete_selected()
    local item = self:selected_item()
    if not item or self.view ~= "files" then
      return false
    end
    if item.parent then
      self.message = "Zurueck-Eintrag kann nicht geloescht werden."
      return true
    end
    if item.dir then
      self.message = "Ordnerloeschen ist noch gesperrt."
      return true
    end
    if self.confirm_delete ~= item.path then
      self.confirm_delete = item.path
      self.message = "Zum Loeschen D erneut druecken: " .. tostring(item.name)
      return true
    end
    local ok, err = api.moveToTrash(item.path)
    self.confirm_delete = nil
    self.message = ok and ("In Papierkorb: " .. item.name) or tostring(err)
    self:clamp()
    return true
  end

  function self:restore_selected()
    local item = self:selected_item()
    if not item or self.view ~= "trash" then
      return false
    end
    local ok, err = api.restoreTrash(item.trash_path)
    self.message = ok and ("Wiederhergestellt: " .. item.name) or tostring(err)
    self:clamp()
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
    self.scroll = 0
    self.confirm_empty = false
    self.confirm_delete = nil
    self.message = self.view == "trash" and "Papierkorb: R Restore, E Leeren." or "Dateien: Enter, N, R, D, T."
    return true
  end

  function self:go_parent()
    if self.view ~= "files" then
      return self:toggle_trash()
    end
    self.path = parent(self.path)
    self.selected = 1
    self.scroll = 0
    self.message = "Pfad: " .. display_path(self.path)
    return true
  end

  function self:paint_line(rect, y, text, color, theme)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(theme.window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:row_text(item, selected, width)
    local marker = selected and ">" or " "
    local icon = item.parent and "<" or (item.dir and "D" or "F")
    local label = item.name or fs.getName(item.path or "")
    if self.view == "trash" then
      icon = "T"
      label = tostring(item.name) .. " -> /" .. tostring(item.original_path)
    end
    local size_text = item.dir and "-" or format_bytes(item.size)
    if width >= 48 then
      local name_width = math.max(10, width - 24)
      return marker .. "[" .. icon .. "] " .. pad(label, name_width) .. " " .. pad(item.type or "", 9) .. " " .. pad(size_text, 8)
    elseif width >= 30 then
      local name_width = math.max(8, width - 13)
      return marker .. "[" .. icon .. "] " .. pad(label, name_width) .. " " .. size_text
    end
    return marker .. "[" .. icon .. "] " .. label
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:clamp(rect)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", theme.text, theme)
    end

    local title = self.view == "trash" and t("files.trash", "Papierkorb") or (t("files.path", "Pfad") .. ": " .. display_path(self.path))
    self:paint_line(rect, rect.y, title, theme.accent, theme)
    self:paint_line(rect, rect.y + 1, self:storage_line(), theme.muted, theme)

    local header = rect.w >= 48 and "    Name" .. string.rep(" ", math.max(1, rect.w - 31)) .. "Typ       Groesse" or "    Name / Groesse"
    self:paint_line(rect, rect.y + 2, header, theme.muted, theme)

    local items = self:list_items()
    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#items, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local item = items[index]
      local y = rect.y + 2 + row
      if item then
        local color = index == self.selected and theme.accent or (item.dir and theme.warning or theme.text)
        self:paint_line(rect, y, self:row_text(item, index == self.selected, rect.w), color, theme)
      else
        self:paint_line(rect, y, "", theme.text, theme)
      end
    end

    if #items == 0 then
      self:paint_line(rect, rect.y + 3, "(leer)", theme.muted, theme)
    elseif first > 1 or last < #items then
      local counter = tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#items)
      self:paint_line(rect, rect.y, title .. "  " .. counter, theme.accent, theme)
    end

    local footer = "Enter Oeffnen  N Ordner  R Umbenennen  D Loeschen  T Papierkorb"
    if self.view == "trash" then
      footer = "R Restore  E Leeren  T Dateien"
    end
    self:paint_line(rect, rect.y + rect.h - 2, footer, theme.muted, theme)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, theme.muted, theme)
  end

  function self:handle_key(key, rect)
    local count = #self:list_items()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.pageUp then
      self.confirm_delete = nil
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      self.confirm_delete = nil
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      self.confirm_delete = nil
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      self.confirm_delete = nil
      return self:create_folder()
    elseif key == keys.r then
      self.confirm_delete = nil
      if self.view == "trash" then
        return self:restore_selected()
      end
      return self:rename_selected()
    elseif key == keys.d then
      return self:delete_selected()
    elseif key == keys.t then
      return self:toggle_trash()
    elseif key == keys.e then
      return self:empty_trash()
    elseif key == keys.backspace or key == keys.left then
      self.confirm_delete = nil
      return self:go_parent()
    end
    return false
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.view == "trash" then
      if rel <= 10 then
        return self:restore_selected()
      elseif rel <= 20 then
        return self:empty_trash()
      end
      return self:toggle_trash()
    end
    if rel <= 8 then
      return self:open_selected()
    elseif rel <= 18 then
      return self:create_folder()
    elseif rel <= 33 then
      return self:rename_selected()
    elseif rel <= 45 then
      return self:delete_selected()
    end
    return self:toggle_trash()
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      return self:handle_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      self.confirm_delete = nil
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y == rect.y and self.view == "files" then
        return self:go_parent()
      end
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if x >= rect.x + rect.w - 2 then
        if y >= rect.y + math.floor(rect.h / 2) then
          return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
        end
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      end
      local row = y - rect.y - 2
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:list_items()[index] then
          self.selected = index
          self.confirm_delete = nil
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return file_manager
