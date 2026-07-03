local dev_tools = {}

function dev_tools.create(api)
  local self = {
    tab = "status",
    message = "D: Status  E: Events  P: Prozesse  B: Backups  C: Crashes  M: Monitore",
  }

  function self:status_rows()
    local status = api.getDeveloperStatus()
    local system = status.system or api.getSystemInfo()
    local net = system.network or status.network or {}
    return {
      "ShadowOS: " .. tostring(system.version),
      "Computer-ID: " .. tostring(system.computer_id or "?"),
      "Hostname: " .. tostring(system.hostname or ""),
      "Uptime: " .. string.format("%.1fs", system.uptime or 0),
      "Speicher frei: " .. tostring(system.free_space),
      "Speicher gesamt: " .. tostring(system.capacity),
      "Dev Mode: " .. tostring(status.enabled),
      "Safe Mode: " .. tostring(status.safe_mode),
      "Update-Kanal: " .. tostring(system.update_channel),
      "Redraws: " .. tostring(status.redraw.draw_count),
      "Draw-Zeit: " .. string.format("%.4f", status.performance.last_draw_duration),
      "Events: " .. tostring(status.performance.event_count),
      "Displays: " .. tostring(#status.monitors),
      "Monitor gefunden: " .. tostring(system.monitor_found),
      "Speaker gefunden: " .. tostring(system.speaker_found),
      "Netzwerk: " .. (net.active and "online" or "offline"),
      "Rednet: " .. tostring(system.rednet),
      "Prozesse: " .. tostring(#status.processes),
      "Offene Fenster: " .. tostring(#(system.windows or {})),
      "Backups: " .. tostring(#status.backups),
      "Crashes: " .. tostring(#status.crashes),
    }
  end

  function self:event_rows()
    local rows = { "Events" }
    for _, event in ipairs(api.listRecentEvents()) do
      table.insert(rows, tostring(event.name) .. " @" .. string.format("%.2f", event.at))
    end
    return rows
  end

  function self:process_rows()
    local rows = { "Prozesse" }
    for _, process in ipairs(api.listProcesses()) do
      table.insert(rows, tostring(process.pid) .. " " .. process.name .. " " .. process.status)
    end
    return rows
  end

  function self:backup_rows()
    local rows = { "Backups" }
    for _, backup in ipairs(api.listBackups()) do
      table.insert(rows, backup.name)
    end
    return rows
  end

  function self:crash_rows()
    local rows = { "Crash Reports" }
    for _, crash in ipairs(api.listCrashReports()) do
      table.insert(rows, crash.name)
    end
    return rows
  end

  function self:monitor_rows()
    local rows = { "Displays" }
    for _, display in ipairs(api.listMonitors()) do
      local size = ""
      if display.width and display.height then
        size = " " .. tostring(display.width) .. "x" .. tostring(display.height)
      end
      table.insert(rows, display.id .. " " .. display.kind .. " " .. display.role .. size)
    end
    return rows
  end

  function self:rows()
    if self.tab == "events" then
      return self:event_rows()
    elseif self.tab == "processes" then
      return self:process_rows()
    elseif self.tab == "backups" then
      return self:backup_rows()
    elseif self.tab == "crashes" then
      return self:crash_rows()
    elseif self.tab == "monitors" then
      return self:monitor_rows()
    end
    return self:status_rows()
  end

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Dev Tools [" .. self.tab .. "]", 1, rect.w))
    local rows = self:rows()
    for index = 1, math.min(#rows, rect.h - 2) do
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == 1 and theme.accent or theme.text)
      term.write(string.sub(rows[index], 1, rect.w))
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event)
    if event[1] ~= "key" then
      return false
    end
    if event[2] == keys.d then
      self.tab = "status"
    elseif event[2] == keys.e then
      self.tab = "events"
    elseif event[2] == keys.p then
      self.tab = "processes"
    elseif event[2] == keys.b then
      self.tab = "backups"
    elseif event[2] == keys.c then
      self.tab = "crashes"
    elseif event[2] == keys.m then
      self.tab = "monitors"
    else
      return false
    end
    return true
  end

  return self
end

return dev_tools
