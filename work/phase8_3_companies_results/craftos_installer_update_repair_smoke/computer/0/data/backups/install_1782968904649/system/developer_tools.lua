local developer_tools = {}

function developer_tools.init(kernel)
  local self = {
    kernel = kernel,
    events = {},
    max_events = 40,
  }

  function self:record_event(event)
    table.insert(self.events, {
      name = tostring(event[1]),
      at = os.clock(),
    })
    if #self.events > self.max_events then
      table.remove(self.events, 1)
    end
  end

  function self:list_events()
    return self.events
  end

  function self:status()
    local info = self.kernel:system_info()
    return {
      enabled = self.kernel.settings:get("developer_mode") == true,
      system = info,
      redraw = self.kernel.redraw:stats(),
      performance = self.kernel.performance:stats(),
      monitors = self.kernel.monitors:list(),
      peripherals = self.kernel.peripherals:list(),
      processes = self.kernel.process_manager:list(),
      network = self.kernel.network:status(),
      crashes = self.kernel.crashes:list(),
      backups = self.kernel.backups:list(),
      safe_mode = self.kernel.recovery:is_safe_mode(),
      events = self.events,
    }
  end

  return self
end

return developer_tools
