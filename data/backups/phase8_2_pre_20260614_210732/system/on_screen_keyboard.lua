local on_screen_keyboard = {}

local rows = {
  "1234567890",
  "qwertyuiop",
  "asdfghjkl",
  "zxcvbnm.-_",
}

local function key_at(x, y, origin_x, origin_y)
  local row_index = y - origin_y + 1
  local row = rows[row_index]
  if row then
    local col = x - origin_x + 1
    if col >= 1 and col <= #row then
      return string.sub(row, col, col)
    end
  end
  local button_y = origin_y + #rows + 1
  if y == button_y then
    if x >= origin_x and x < origin_x + 5 then
      return "space"
    elseif x >= origin_x + 7 and x < origin_x + 11 then
      return "backspace"
    elseif x >= origin_x + 13 and x < origin_x + 18 then
      return "enter"
    elseif x >= origin_x + 20 and x < origin_x + 25 then
      return "cancel"
    end
  end
  return nil
end

function on_screen_keyboard.init(logger)
  local self = {
    logger = logger,
  }

  function self:key_at(x, y, origin_x, origin_y)
    return key_at(x, y, origin_x or 2, origin_y or 6)
  end

  function self:draw(title, value, origin_x, origin_y)
    origin_x = origin_x or 2
    origin_y = origin_y or 4
    local width = term.getSize()
    term.setBackgroundColor(colors.gray)
    term.setTextColor(colors.white)
    term.setCursorPos(origin_x, origin_y - 3)
    term.write(string.sub(tostring(title or "Eingabe") .. " [move]", 1, math.max(1, width - origin_x)))
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.lime)
    term.setCursorPos(origin_x, origin_y - 2)
    term.write(string.sub(tostring(value or "") .. "_", 1, math.max(1, width - origin_x)))
    term.setBackgroundColor(colors.gray)
    term.setTextColor(colors.white)
    for index, row in ipairs(rows) do
      term.setCursorPos(origin_x, origin_y + index - 1)
      term.write(row)
    end
    term.setCursorPos(origin_x, origin_y + #rows + 1)
    term.write("[spc]  [<-]  [ok]  [esc]")
  end

  function self:apply(value, key)
    value = tostring(value or "")
    if key == "space" then
      return value .. " ", nil
    elseif key == "backspace" then
      return string.sub(value, 1, -2), nil
    elseif key == "enter" then
      return value, "enter"
    elseif key == "cancel" then
      return value, "cancel"
    elseif type(key) == "string" and #key == 1 then
      return value .. key, nil
    end
    return value, nil
  end

  function self:clamp_position(x, y)
    local width, height = term.getSize()
    local max_x = math.max(1, width - 25)
    local max_y = math.max(4, height - #rows - 2)
    return math.max(1, math.min(max_x, x or 1)), math.max(4, math.min(max_y, y or 4))
  end

  function self:input(title, initial)
    local value = tostring(initial or "")
    local origin_x = 2
    local origin_y = 6
    local moving = false
    while true do
      self:draw(title, value, origin_x, origin_y)
      local event = { os.pullEvent() }
      if event[1] == "char" then
        value = value .. tostring(event[2] or "")
      elseif event[1] == "key" then
        if event[2] == keys.backspace then
          value = string.sub(value, 1, -2)
        elseif event[2] == keys.enter then
          return true, value
        elseif event[2] == keys.escape then
          return false, value
        elseif event[2] == keys.space then
          value = value .. " "
        end
      elseif event[1] == "mouse_click" or event[1] == "monitor_touch" then
        local x = event[1] == "monitor_touch" and event[3] or event[3]
        local y = event[1] == "monitor_touch" and event[4] or event[4]
        if moving then
          origin_x, origin_y = self:clamp_position(x, y + 3)
          moving = false
        elseif y == origin_y - 3 then
          moving = true
          if self.logger then
            self.logger:debug("Bildschirmtastatur-Verschiebung gestartet")
          end
        else
        local key = self:key_at(x, y, origin_x, origin_y)
        local action
        value, action = self:apply(value, key)
        if action == "enter" then
          return true, value
        elseif action == "cancel" then
          return false, value
        end
        end
      end
    end
  end

  return self
end

return on_screen_keyboard
