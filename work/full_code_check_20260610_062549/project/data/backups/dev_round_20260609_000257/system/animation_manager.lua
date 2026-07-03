local animation_manager = {}

local function center_text(y, text, color)
  local width = term.getSize()
  term.setTextColor(color or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

local function progress(y, label, steps, color)
  local width = term.getSize()
  local bar_width = math.min(28, math.max(10, width - 14))
  for step = 1, steps do
    term.setCursorPos(math.max(1, math.floor((width - bar_width) / 2) + 1), y)
    term.setTextColor(color or colors.cyan)
    local filled = math.floor((step / steps) * bar_width)
    term.write(string.rep("#", filled) .. string.rep("-", bar_width - filled))
    term.setCursorPos(math.max(1, math.floor((width - #label) / 2) + 1), y + 1)
    term.write(label)
    sleep(0.06)
  end
end

function animation_manager.init(logger)
  local self = {
    logger = logger,
  }

  function self:boot(name)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), tostring(name or "ShadowOS"), colors.cyan)
    progress(math.max(4, math.floor(height / 2)), "System wird gestartet", 12, colors.cyan)
    sleep(0.15)
  end

  function self:shutdown(label)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), "ShadowOS", colors.cyan)
    progress(math.max(4, math.floor(height / 2)), label or "System wird beendet", 10, colors.red)
    sleep(0.15)
  end

  return self
end

return animation_manager
