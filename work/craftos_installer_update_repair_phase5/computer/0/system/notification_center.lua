local notification_center = {}

function notification_center.init(logger)
  local self = {
    logger = logger,
    items = {},
    history = {},
    ttl = 6,
  }

  function self:add(text, kind)
    local item = {
      text = tostring(text),
      kind = kind or "info",
      created = os.clock(),
    }
    table.insert(self.items, item)
    table.insert(self.history, item)
    if #self.items > 5 then
      table.remove(self.items, 1)
    end
    if #self.history > 50 then
      table.remove(self.history, 1)
    end
    if self.logger then
      self.logger:info("Benachrichtigung: " .. item.text)
    end
  end

  function self:visible()
    local result = {}
    local now = os.clock()
    for _, item in ipairs(self.items) do
      if now - item.created < self.ttl then
        table.insert(result, item)
      end
    end
    return result
  end

  function self:has_visible()
    return #self:visible() > 0
  end

  function self:list_history()
    return self.history
  end

  return self
end

return notification_center
