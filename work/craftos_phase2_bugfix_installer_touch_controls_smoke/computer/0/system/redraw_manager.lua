local redraw_manager = {}

function redraw_manager.init(logger)
  local width, height = term.getSize()
  local self = {
    logger = logger,
    dirty = true,
    reason = "init",
    draw_count = 0,
    width = width,
    height = height,
  }

  function self:mark(reason)
    self.dirty = true
    self.reason = reason or "update"
  end

  function self:needs_draw()
    local current_width, current_height = term.getSize()
    if current_width ~= self.width or current_height ~= self.height then
      self.width = current_width
      self.height = current_height
      self:mark("term_resize")
    end
    return self.dirty
  end

  function self:after_draw()
    self.dirty = false
    self.draw_count = self.draw_count + 1
  end

  function self:stats()
    return {
      dirty = self.dirty,
      reason = self.reason,
      draw_count = self.draw_count,
      width = self.width,
      height = self.height,
    }
  end

  return self
end

return redraw_manager
