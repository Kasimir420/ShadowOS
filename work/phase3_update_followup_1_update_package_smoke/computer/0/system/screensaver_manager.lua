local screensaver_manager = {}

local modes = {
  { id = "matrix", name = "Matrix-Rain" },
  { id = "starfield", name = "Starfield" },
  { id = "logo", name = "ShadowOS Logo" },
}

local function known(id)
  for _, mode in ipairs(modes) do
    if mode.id == id then
      return true
    end
  end
  return false
end

local function copy_modes()
  local result = {}
  for _, mode in ipairs(modes) do
    table.insert(result, {
      id = mode.id,
      name = mode.name,
    })
  end
  return result
end

local function center_text(y, text, fg, bg)
  local width = term.getSize()
  term.setBackgroundColor(bg or colors.black)
  term.setTextColor(fg or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

function screensaver_manager.init(settings, logger)
  local self = {
    settings = settings,
    logger = logger,
    frame = 0,
  }

  function self:list()
    return copy_modes()
  end

  function self:current()
    local id = self.settings:get("screensaver") or "matrix"
    if known(id) then
      return id
    end
    return "matrix"
  end

  function self:set(id)
    if not known(id) then
      return false, "Bildschirmschoner nicht verfuegbar."
    end
    self.settings:set("screensaver", id)
    return true
  end

  function self:enabled()
    return self.settings:get("screensaver_enabled") ~= false
  end

  function self:toggle()
    local value = not self:enabled()
    self.settings:set("screensaver_enabled", value)
    return value
  end

  function self:next()
    local current = self:current()
    for index, mode in ipairs(modes) do
      if mode.id == current then
        local next_index = index + 1
        if next_index > #modes then
          next_index = 1
        end
        self:set(modes[next_index].id)
        return modes[next_index].id
      end
    end
    self:set(modes[1].id)
    return modes[1].id
  end

  function self:draw_matrix(width, height)
    term.setBackgroundColor(colors.black)
    term.clear()
    for x = 1, width, 2 do
      local y = ((x * 3 + self.frame) % math.max(1, height - 2)) + 1
      term.setCursorPos(x, y)
      term.setTextColor(colors.lime)
      term.write(string.char(48 + ((x + self.frame) % 10)))
      if y > 1 then
        term.setCursorPos(x, y - 1)
        term.setTextColor(colors.green)
        term.write("|")
      end
    end
  end

  function self:draw_starfield(width, height)
    term.setBackgroundColor(colors.black)
    term.clear()
    for index = 1, math.floor((width * height) / 22) do
      local x = ((index * 7 + self.frame * 2) % width) + 1
      local y = ((index * 5 + self.frame) % math.max(1, height - 1)) + 1
      term.setCursorPos(x, y)
      term.setTextColor((index + self.frame) % 3 == 0 and colors.lightGray or colors.white)
      term.write((index + self.frame) % 4 == 0 and "+" or ".")
    end
  end

  function self:draw_logo(width, height)
    term.setBackgroundColor(colors.black)
    term.clear()
    local y = math.max(2, math.floor(height / 2) - 2)
    local color = self.frame % 2 == 0 and colors.cyan or colors.blue
    center_text(y, "ShadowOS", color, colors.black)
    center_text(y + 2, "screensaver", colors.lightGray, colors.black)
    local bar = math.min(width - 6, 30)
    local fill = (self.frame % bar) + 1
    term.setCursorPos(math.max(1, math.floor((width - bar) / 2) + 1), y + 4)
    term.setTextColor(colors.cyan)
    term.write(string.rep("#", fill) .. string.rep("-", bar - fill))
  end

  function self:draw(label)
    self.frame = self.frame + 1
    local width, height = term.getSize()
    local mode = self:enabled() and self:current() or "logo"
    if mode == "matrix" then
      self:draw_matrix(width, height)
    elseif mode == "starfield" then
      self:draw_starfield(width, height)
    else
      self:draw_logo(width, height)
    end
    center_text(height, label or "Klicken oder Taste druecken zum Entsperren", colors.white, colors.black)
  end

  return self
end

return screensaver_manager
