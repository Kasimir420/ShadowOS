local display_manager = {}

local function call_all(targets, method, ...)
  for _, target in ipairs(targets) do
    local fn = target[method]
    if fn then
      pcall(fn, ...)
    end
  end
end

local function make_proxy(targets)
  local primary = targets[1]
  local state = {
    x = 1,
    y = 1,
    text = colors.white,
    background = colors.black,
    blink = false,
  }

  local proxy = {}

  function proxy.write(text)
    call_all(targets, "write", tostring(text or ""))
  end

  function proxy.blit(text, text_colors, background_colors)
    for _, target in ipairs(targets) do
      if target.blit then
        pcall(target.blit, text, text_colors, background_colors)
      elseif target.write then
        pcall(target.write, text)
      end
    end
  end

  function proxy.clear()
    call_all(targets, "clear")
  end

  function proxy.clearLine()
    call_all(targets, "clearLine")
  end

  function proxy.getCursorPos()
    if primary.getCursorPos then
      local ok, x, y = pcall(primary.getCursorPos)
      if ok then
        return x, y
      end
    end
    return state.x, state.y
  end

  function proxy.setCursorPos(x, y)
    state.x = x
    state.y = y
    call_all(targets, "setCursorPos", x, y)
  end

  function proxy.setCursorBlink(blink)
    state.blink = blink
    call_all(targets, "setCursorBlink", blink)
  end

  function proxy.getCursorBlink()
    return state.blink
  end

  function proxy.isColor()
    if primary.isColor then
      local ok, result = pcall(primary.isColor)
      if ok then
        return result
      end
    end
    return true
  end

  proxy.isColour = proxy.isColor

  function proxy.getSize()
    if primary.getSize then
      local ok, width, height = pcall(primary.getSize)
      if ok then
        return width, height
      end
    end
    return 51, 19
  end

  function proxy.scroll(lines)
    call_all(targets, "scroll", lines)
  end

  function proxy.setTextColor(color)
    state.text = color
    call_all(targets, "setTextColor", color)
  end

  proxy.setTextColour = proxy.setTextColor

  function proxy.getTextColor()
    return state.text
  end

  proxy.getTextColour = proxy.getTextColor

  function proxy.setBackgroundColor(color)
    state.background = color
    call_all(targets, "setBackgroundColor", color)
  end

  proxy.setBackgroundColour = proxy.setBackgroundColor

  function proxy.getBackgroundColor()
    return state.background
  end

  proxy.getBackgroundColour = proxy.getBackgroundColor

  function proxy.getPaletteColor(color)
    if primary.getPaletteColor then
      local ok, r, g, b = pcall(primary.getPaletteColor, color)
      if ok then
        return r, g, b
      end
    end
    return 0, 0, 0
  end

  proxy.getPaletteColour = proxy.getPaletteColor

  function proxy.setPaletteColor(color, r, g, b)
    call_all(targets, "setPaletteColor", color, r, g, b)
  end

  proxy.setPaletteColour = proxy.setPaletteColor

  return proxy
end

function display_manager.init(logger)
  local self = {
    logger = logger,
    native = term.current(),
    current_ids = { "terminal" },
    current_target = "terminal",
  }

  function self:restore()
    term.redirect(self.native)
    self.current_ids = { "terminal" }
    self.current_target = "terminal"
  end

  function self:wrap_display(display)
    if display.id == "terminal" then
      return self.native
    end
    if peripheral and peripheral.wrap then
      local wrapped = peripheral.wrap(display.id)
      if wrapped then
        if wrapped.setTextScale then
          pcall(wrapped.setTextScale, 0.5)
        end
        return wrapped
      end
    end
    return nil
  end

  function self:apply(displays)
    local targets = {}
    local ids = {}
    for _, display in ipairs(displays or {}) do
      local wrapped = self:wrap_display(display)
      if wrapped then
        table.insert(targets, wrapped)
        table.insert(ids, display.id)
      end
    end

    if #targets == 0 then
      targets = { self.native }
      ids = { "terminal" }
    end

    if #targets == 1 then
      term.redirect(targets[1])
    else
      term.redirect(make_proxy(targets))
    end

    self.current_ids = ids
    self.current_target = ids[1] or "terminal"
    if self.logger then
      self.logger:boot("Display-Ausgabe: " .. table.concat(ids, ","))
    end
    return true
  end

  function self:current()
    return {
      id = self.current_target,
      ids = self.current_ids,
    }
  end

  function self:accepts_touch(side)
    for _, id in ipairs(self.current_ids) do
      if id == side then
        return true
      end
    end
    return false
  end

  return self
end

return display_manager
