local animation_manager = {}

local function center_text(y, text, color)
  local width = term.getSize()
  term.setTextColor(color or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

local function progress(y, label, steps, color, duration)
  local width = term.getSize()
  local bar_width = math.min(28, math.max(10, width - 14))
  local delay = tonumber(duration) or 1
  delay = math.max(0, math.min(5, delay))
  delay = steps > 0 and (delay / steps) or 0
  for step = 1, steps do
    term.setCursorPos(math.max(1, math.floor((width - bar_width) / 2) + 1), y)
    term.setTextColor(color or colors.cyan)
    local filled = math.floor((step / steps) * bar_width)
    term.write(string.rep("#", filled) .. string.rep("-", bar_width - filled))
    term.setCursorPos(math.max(1, math.floor((width - #label) / 2) + 1), y + 1)
    term.write(label)
    if delay > 0 then
      sleep(delay)
    end
  end
end

function animation_manager.init(logger)
  local self = {
    logger = logger,
  }

  function self:boot(name, duration)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), tostring(name or "ShadowOS"), colors.cyan)
    progress(math.max(4, math.floor(height / 2)), "System wird gestartet", 12, colors.cyan, duration)
  end

  function self:shutdown(label, duration)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), "ShadowOS", colors.cyan)
    progress(math.max(4, math.floor(height / 2)), label or "System wird beendet", 10, colors.red, duration or 0.6)
  end

  return self
end

return animation_manager
