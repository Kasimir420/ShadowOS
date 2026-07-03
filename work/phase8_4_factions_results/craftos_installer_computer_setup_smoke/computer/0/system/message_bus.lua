local message_bus = {}

function message_bus.init(logger)
  local self = {
    logger = logger,
    subscribers = {},
  }

  function self:subscribe(target, event_type, handler)
    if not self.subscribers[event_type] then
      self.subscribers[event_type] = {}
    end
    table.insert(self.subscribers[event_type], {
      target = target,
      handler = handler,
    })
  end

  function self:unsubscribe(target, event_type)
    local list = self.subscribers[event_type]
    if not list then
      return
    end
    for index = #list, 1, -1 do
      if list[index].target == target then
        table.remove(list, index)
      end
    end
  end

  function self:broadcast(event_type, payload)
    local list = self.subscribers[event_type] or {}
    for _, item in ipairs(list) do
      local ok, err = pcall(item.handler, payload)
      if not ok and self.logger then
        self.logger:error("Message-Bus-Fehler bei " .. tostring(event_type) .. ": " .. tostring(err))
      end
    end
  end

  function self:send_message(target, event_type, payload)
    local list = self.subscribers[event_type] or {}
    for _, item in ipairs(list) do
      if item.target == target then
        local ok, err = pcall(item.handler, payload)
        if not ok and self.logger then
          self.logger:error("Message-Bus-Ziel " .. tostring(target) .. " fehlgeschlagen: " .. tostring(err))
        end
      end
    end
  end

  return self
end

return message_bus
