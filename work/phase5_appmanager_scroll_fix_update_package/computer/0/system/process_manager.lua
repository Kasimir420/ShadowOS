local process_manager = {}

function process_manager.init(logger)
  local self = {
    logger = logger,
    next_pid = 100,
    processes = {},
  }

  function self:start(name, app_id)
    local pid = self.next_pid
    self.next_pid = self.next_pid + 1
    self.processes[pid] = {
      pid = pid,
      name = name or app_id or "prozess",
      app_id = app_id,
      status = "running",
      start_time = os.clock(),
    }
    if self.logger then
      self.logger:app("Prozess gestartet: " .. tostring(name) .. " PID " .. tostring(pid))
    end
    return pid
  end

  function self:stop(pid)
    local process = self.processes[pid]
    if process then
      process.status = "stopped"
      process.stop_time = os.clock()
      if self.logger then
        self.logger:app("Prozess gestoppt: PID " .. tostring(pid))
      end
    end
  end

  function self:mark_crashed(pid, err)
    local process = self.processes[pid]
    if process then
      process.status = "crashed"
      process.error = tostring(err)
      if self.logger then
        self.logger:error("Prozess abgestuerzt: PID " .. tostring(pid) .. " " .. tostring(err))
      end
    end
  end

  function self:list()
    local result = {}
    for _, process in pairs(self.processes) do
      local item = {}
      for key, value in pairs(process) do
        item[key] = value
      end
      item.uptime = math.max(0, (item.stop_time or os.clock()) - item.start_time)
      table.insert(result, item)
    end
    table.sort(result, function(a, b)
      return a.pid < b.pid
    end)
    return result
  end

  return self
end

return process_manager
