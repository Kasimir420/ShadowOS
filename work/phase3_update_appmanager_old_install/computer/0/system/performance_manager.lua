local performance_manager = {}

local function copy_counts(source)
  local result = {}
  for key, value in pairs(source) do
    result[key] = value
  end
  return result
end

function performance_manager.init(logger)
  local self = {
    logger = logger,
    started_at = os.clock(),
    event_count = 0,
    draw_count = 0,
    total_draw_duration = 0,
    last_draw_duration = 0,
    max_draw_duration = 0,
    last_draw_reason = "init",
    last_event = nil,
    events_by_name = {},
  }

  function self:record_event(event)
    local name = tostring(event and event[1] or "unknown")
    self.event_count = self.event_count + 1
    self.last_event = name
    self.events_by_name[name] = (self.events_by_name[name] or 0) + 1
  end

  function self:begin_draw(reason)
    self.last_draw_reason = reason or self.last_draw_reason or "draw"
    return os.clock()
  end

  function self:finish_draw(started_at, reason)
    local duration = math.max(0, os.clock() - (started_at or os.clock()))
    self.draw_count = self.draw_count + 1
    self.total_draw_duration = self.total_draw_duration + duration
    self.last_draw_duration = duration
    if duration > self.max_draw_duration then
      self.max_draw_duration = duration
    end
    if reason then
      self.last_draw_reason = reason
    end
  end

  function self:stats()
    local width, height = term.getSize()
    local average = 0
    if self.draw_count > 0 then
      average = self.total_draw_duration / self.draw_count
    end
    return {
      uptime = math.max(0, os.clock() - self.started_at),
      event_count = self.event_count,
      draw_count = self.draw_count,
      average_draw_duration = average,
      last_draw_duration = self.last_draw_duration,
      max_draw_duration = self.max_draw_duration,
      last_draw_reason = self.last_draw_reason,
      last_event = self.last_event,
      events_by_name = copy_counts(self.events_by_name),
      terminal_width = width,
      terminal_height = height,
    }
  end

  return self
end

return performance_manager
