local chat = {}

function chat.create(api)
  local self = {
    input = "",
    room = "global",
    message = "Chat bereit. /help fuer Befehle.",
  }

  function self:add(message)
    self.message = tostring(message)
  end

  function self:split(line)
    local result = {}
    for word in string.gmatch(line or "", "%S+") do
      table.insert(result, word)
    end
    return result
  end

  function self:remaining(line, skip)
    local index = 1
    local start_at = 1
    for pos, word in string.gmatch(line, "()(%S+)") do
      if index > skip then
        start_at = pos
        break
      end
      index = index + 1
    end
    if index <= skip then
      return ""
    end
    return string.sub(line, start_at)
  end

  function self:send()
    if self.input == "" then
      return
    end
    local text = self.input
    self.input = ""

    if string.sub(text, 1, 1) == "/" then
      self:command(text)
      return
    end

    local ok, err = api.sendGroupMessage(self.room, text)
    self:add(ok and ("Gesendet an #" .. self.room) or ("Lokal gespeichert: " .. tostring(err)))
  end

  function self:command(line)
    local args = self:split(line)
    local command = args[1]
    if command == "/help" then
      self:add("/contacts /discover /net /to <id> <text> /g <raum> <text>")
    elseif command == "/contacts" then
      local contacts = api.listContacts()
      if #contacts == 0 then
        self:add("Keine Kontakte bekannt.")
      else
        self:add("Kontakte: " .. tostring(#contacts))
      end
    elseif command == "/discover" then
      local ok, err = api.discoverNetwork()
      self:add(ok and "Discovery gesendet." or tostring(err))
    elseif command == "/net" then
      local action = args[2] or "status"
      if action == "start" then
        local ok, err = api.startNetwork()
        self:add(ok and "Netzwerk gestartet." or tostring(err))
      elseif action == "stop" then
        api.stopNetwork()
        self:add("Netzwerk gestoppt.")
      else
        local status = api.getNetworkStatus()
        self:add(status.active and ("Online: " .. tostring(status.modem_side)) or ("Offline: " .. tostring(status.last_error or "kein Modem")))
      end
    elseif command == "/to" and args[2] then
      local body = self:remaining(line, 2)
      if body == "" then
        self:add("Nutzung: /to <id> <text>")
      else
        local ok, err = api.sendDirectMessage(args[2], body)
        self:add(ok and ("Direkt gesendet an " .. args[2]) or ("Lokal gespeichert: " .. tostring(err)))
      end
    elseif command == "/g" and args[2] then
      self.room = args[2]
      local body = self:remaining(line, 2)
      if body ~= "" then
        local ok, err = api.sendGroupMessage(self.room, body)
        self:add(ok and ("Gesendet an #" .. self.room) or ("Lokal gespeichert: " .. tostring(err)))
      else
        self:add("Raum gewechselt: #" .. self.room)
      end
    else
      self:add("Unbekannter Chat-Befehl.")
    end
  end

  function self:rows(rect)
    local rows = {}
    local status = api.getNetworkStatus()
    local contacts = api.listContacts()
    table.insert(rows, api.t("chat.room", "Raum") .. " #" .. self.room .. " | " .. (status.active and api.t("status.online", "online") or api.t("status.offline", "offline")))
    table.insert(rows, api.t("chat.contacts", "Kontakte") .. ": " .. tostring(#contacts))
    for _, contact in ipairs(contacts) do
      table.insert(rows, tostring(contact.id) .. " " .. tostring(contact.nickname) .. " [" .. tostring(contact.status) .. "]")
      if #rows >= 5 then
        break
      end
    end
    table.insert(rows, string.rep("-", math.min(rect.w, 24)))
    local history = api.getGroupChatHistory(self.room)
    local visible = math.max(1, rect.h - #rows - 2)
    local start = math.max(1, #history - visible + 1)
    for index = start, #history do
      local item = history[index]
      local prefix = item.direction == "out" and "Ich" or tostring(item.sender or "?")
      table.insert(rows, prefix .. ": " .. tostring(item.text or ""))
    end
    return rows
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows(rect)
    local y = rect.y
    for index = 1, math.min(#rows, rect.h - 2) do
      term.setCursorPos(rect.x, y)
      term.setTextColor(theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(rows[index], 1, rect.w))
      y = y + 1
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))

    local prompt = "#" .. self.room .. "> " .. self.input
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.accent)
    term.write(string.sub(prompt, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    end
    if event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        self:send()
        return true
      end
    elseif event[1] == "mouse_click" and rect and event[4] == rect.y + rect.h - 1 and api.openKeyboard then
      local ok, value = api.openKeyboard("Chat", self.input)
      if ok then
        self.input = value or ""
        self:send()
      end
      return true
    end
    return false
  end

  return self
end

return chat
