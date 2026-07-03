local paint_app = {}

local blit_colors = {
  ["0"] = colors.white,
  ["1"] = colors.orange,
  ["2"] = colors.magenta,
  ["3"] = colors.lightBlue,
  ["4"] = colors.yellow,
  ["5"] = colors.lime,
  ["6"] = colors.pink,
  ["7"] = colors.gray,
  ["8"] = colors.lightGray,
  ["9"] = colors.cyan,
  a = colors.purple,
  b = colors.blue,
  c = colors.brown,
  d = colors.green,
  e = colors.red,
  f = colors.black,
}

local palette = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" }

local function repeat_char(char, count)
  return string.rep(char, math.max(0, count))
end

function paint_app.create(api)
  local self = {
    dir = api.path("data/paint"),
    width = 24,
    height = 10,
    color = "f",
    image = {},
    selected_file = nil,
    message = api.t("paint.help", "Maus zeichnet. S speichern, L laden, W Wallpaper, N neu."),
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

  function self:new_image()
    self.image = {}
    for y = 1, self.height do
      self.image[y] = repeat_char("0", self.width)
    end
  end

  function self:resize_image(width, height)
    width = math.max(8, math.min(32, width))
    height = math.max(4, math.min(16, height))
    if width == self.width and height == self.height and self.image[1] then
      return
    end
    local old = self.image
    self.width = width
    self.height = height
    self.image = {}
    for y = 1, height do
      local row = old[y] or ""
      if #row < width then
        row = row .. repeat_char("0", width - #row)
      end
      self.image[y] = string.sub(row, 1, width)
    end
  end

  function self:set_pixel(x, y, color)
    if x < 1 or x > self.width or y < 1 or y > self.height then
      return false
    end
    local row = self.image[y] or repeat_char("0", self.width)
    self.image[y] = string.sub(row, 1, x - 1) .. color .. string.sub(row, x + 1)
    return true
  end

  function self:next_path()
    self:ensure()
    local index = 1
    local path
    repeat
      path = fs.combine(self.dir, "paint_" .. tostring(index) .. ".nfp")
      index = index + 1
    until not fs.exists(path)
    return path
  end

  function self:save()
    self:ensure()
    local path = self.selected_file or self:next_path()
    local handle = fs.open(path, "w")
    if not handle then
      self.message = "Speichern fehlgeschlagen."
      return true
    end
    for y = 1, self.height do
      handle.writeLine(self.image[y] or repeat_char("0", self.width))
    end
    handle.close()
    self.selected_file = path
    self.message = "Gespeichert: " .. fs.getName(path)
    return true
  end

  function self:load_first()
    self:ensure()
    local files = {}
    for _, name in ipairs(fs.list(self.dir)) do
      if string.sub(name, -4) == ".nfp" then
        table.insert(files, name)
      end
    end
    table.sort(files)
    if #files == 0 then
      self.message = "Keine Paint-Datei gefunden."
      return true
    end
    local path = fs.combine(self.dir, files[1])
    local handle = fs.open(path, "r")
    if not handle then
      self.message = "Laden fehlgeschlagen."
      return true
    end
    local image = {}
    while true do
      local line = handle.readLine()
      if line == nil then
        break
      end
      table.insert(image, line)
    end
    handle.close()
    if #image > 0 then
      self.image = image
      self.height = #image
      self.width = image[1] and #image[1] or self.width
      self.selected_file = path
      self.message = "Geladen: " .. files[1]
    else
      self.message = "Laden fehlgeschlagen."
    end
    return true
  end

  function self:set_wallpaper()
    if not self.selected_file then
      self:save()
    end
    if self.selected_file then
      local relative = self.selected_file
      local root = api.getRoot()
      if root ~= "" and string.sub(relative, 1, #root) == root then
        relative = string.sub(relative, #root + 2)
      end
      local ok, err = api.setWallpaper(relative)
      self.message = ok and "Als Wallpaper gesetzt." or tostring(err)
    end
    return true
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:resize_image(math.min(24, rect.w), math.min(10, rect.h - 4))
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("paint.title", "Paint"), 1, rect.w))

    local canvas_x = rect.x
    local canvas_y = rect.y + 2
    for y = 1, self.height do
      local row = self.image[y] or repeat_char("0", self.width)
      for x = 1, self.width do
        local char = string.sub(row, x, x)
        term.setBackgroundColor(blit_colors[char] or colors.black)
        term.setCursorPos(canvas_x + x - 1, canvas_y + y - 1)
        term.write(" ")
      end
    end

    local palette_y = canvas_y + self.height + 1
    for index, char in ipairs(palette) do
      if index <= rect.w then
        term.setBackgroundColor(blit_colors[char] or colors.black)
        term.setCursorPos(rect.x + index - 1, palette_y)
        term.write(self.color == char and "*" or " ")
      end
    end

    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    local canvas_x = rect.x
    local canvas_y = rect.y + 2
    if event[1] == "mouse_click" then
      local x = event[3]
      local y = event[4]
      local palette_y = canvas_y + self.height + 1
      if y == palette_y and x >= rect.x and x < rect.x + #palette then
        self.color = palette[x - rect.x + 1]
        self.message = "Farbe: " .. self.color
        return true
      end
      if self:set_pixel(x - canvas_x + 1, y - canvas_y + 1, self.color) then
        self.message = "Pixel gesetzt."
        return true
      end
    elseif event[1] == "mouse_drag" then
      local x = event[3]
      local y = event[4]
      return self:set_pixel(x - canvas_x + 1, y - canvas_y + 1, self.color)
    elseif event[1] == "key" then
      if event[2] == keys.s then
        return self:save()
      elseif event[2] == keys.l then
        return self:load_first()
      elseif event[2] == keys.w then
        return self:set_wallpaper()
      elseif event[2] == keys.n then
        self:new_image()
        self.selected_file = nil
        self.message = "Neue Leinwand."
        return true
      end
    end
    return false
  end

  self:ensure()
  self:new_image()
  return self
end

return paint_app
