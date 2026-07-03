local network_manager = {}

local PROTOCOL = "shadowos"
local VERSION = "0.1.0"

local allowed_types = {
  discovery = true,
  discovery_response = true,
  status = true,
  ping = true,
  pong = true,
  direct_message = true,
  group_message = true,
}

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

function network_manager.init(settings, contacts, history, bus, logger)
  local self = {
    settings = settings,
    contacts = contacts,
    history = history,
    bus = bus,
    logger = logger,
    protocol = PROTOCOL,
    version = VERSION,
    modem_side = nil,
    active = false,
    last_error = nil,
    outbox = {},
  }

  function self:profile(status)
    local id = 0
    if os.getComputerID then
      id = os.getComputerID()
    end
    return {
      id = id,
      hostname = self.settings:get("hostname") or ("computer-" .. tostring(id)),
      nickname = self.settings:get("nickname") or self.settings:get("username") or "Shadow",
      status = status or "online",
    }
  end

  function self:scan_modems()
    local result = {}
    if not peripheral or not peripheral.getNames then
      return result
    end
    for _, side in ipairs(peripheral.getNames()) do
      local ok, kind = pcall(peripheral.getType, side)
      if ok and kind == "modem" then
        table.insert(result, side)
      end
    end
    return result
  end

  function self:start(preferred_side)
    local modems = self:scan_modems()
    local side = preferred_side or self.settings:get("modem_side") or modems[1]
    if not side then
      self.active = false
      self.last_error = "Kein Modem gefunden."
      if self.logger then
        self.logger:write("network", self.last_error)
      end
      return false, self.last_error
    end
    if not rednet or not rednet.open then
      self.active = false
      self.last_error = "Rednet ist nicht verfuegbar."
      return false, self.last_error
    end
    local ok, err = pcall(rednet.open, side)
    if not ok then
      self.active = false
      self.last_error = tostring(err)
      if self.logger then
        self.logger:write("network", "Rednet konnte nicht gestartet werden: " .. self.last_error)
      end
      return false, self.last_error
    end
    self.modem_side = side
    self.active = true
    self.settings:set("modem_side", side)
    if self.logger then
      self.logger:write("network", "Rednet gestartet auf " .. side)
    end
    self:broadcast("status", {
      status = "online",
    })
    return true
  end

  function self:stop()
    if rednet and rednet.close and self.modem_side then
      pcall(rednet.close, self.modem_side)
    end
    self.active = false
    if self.logger then
      self.logger:write("network", "Rednet gestoppt.")
    end
  end

  function self:status()
    return {
      active = self.active,
      modem_side = self.modem_side,
      modems = self:scan_modems(),
      last_error = self.last_error,
      profile = self:profile(self.active and "online" or "offline"),
    }
  end

  function self:build_packet(packet_type, receiver_id, payload)
    local profile = self:profile("online")
    return {
      protocol = PROTOCOL,
      version = VERSION,
      type = packet_type,
      senderId = profile.id,
      senderName = profile.nickname,
      senderHostname = profile.hostname,
      receiverId = receiver_id,
      timestamp = now(),
      payload = payload or {},
    }
  end

  function self:validate_packet(packet)
    if type(packet) ~= "table" then
      return false, "Paket ist keine Tabelle."
    end
    if packet.protocol ~= PROTOCOL then
      return false, "Falsches Protokoll."
    end
    if packet.version ~= VERSION then
      return false, "Falsche Version."
    end
    if type(packet.type) ~= "string" or not allowed_types[packet.type] then
      return false, "Unbekannter Pakettyp."
    end
    if type(packet.senderId) ~= "number" then
      return false, "Sender-ID fehlt."
    end
    if type(packet.payload) ~= "table" then
      return false, "Payload muss eine Tabelle sein."
    end
    return true
  end

  function self:record_outgoing(packet, target)
    table.insert(self.outbox, {
      target = target,
      packet = packet,
    })
    if #self.outbox > 50 then
      table.remove(self.outbox, 1)
    end
  end

  function self:send(receiver_id, packet_type, payload)
    local packet = self:build_packet(packet_type, receiver_id, payload)
    self:record_outgoing(packet, receiver_id)
    if not self.active or not rednet or not rednet.send then
      return false, "Netzwerk ist nicht aktiv."
    end
    local ok, err = pcall(rednet.send, receiver_id, packet, PROTOCOL)
    if not ok then
      if self.logger then
        self.logger:write("network", "Senden fehlgeschlagen: " .. tostring(err))
      end
      return false, tostring(err)
    end
    return true
  end

  function self:broadcast(packet_type, payload)
    local packet = self:build_packet(packet_type, nil, payload)
    self:record_outgoing(packet, "broadcast")
    if not self.active or not rednet or not rednet.broadcast then
      return false, "Netzwerk ist nicht aktiv."
    end
    local ok, err = pcall(rednet.broadcast, packet, PROTOCOL)
    if not ok then
      return false, tostring(err)
    end
    return true
  end

  function self:discover()
    return self:broadcast("discovery", self:profile("online"))
  end

  function self:ping(receiver_id)
    return self:send(receiver_id, "ping", {
      sent = now(),
    })
  end

  function self:send_direct(receiver_id, text)
    self.history:append_direct(receiver_id, {
      direction = "out",
      sender = self:profile().nickname,
      text = text,
    })
    self.bus:broadcast("chat:message", {
      direction = "out",
      peerId = receiver_id,
      text = text,
    })
    return self:send(receiver_id, "direct_message", {
      text = text,
    })
  end

  function self:send_group(room, text)
    room = room or "global"
    self.history:append_group(room, {
      direction = "out",
      room = room,
      sender = self:profile().nickname,
      text = text,
    })
    self.bus:broadcast("chat:message", {
      direction = "out",
      room = room,
      text = text,
    })
    return self:broadcast("group_message", {
      room = room,
      text = text,
    })
  end

  function self:process_packet(sender_id, packet)
    local valid, reason = self:validate_packet(packet)
    if not valid then
      if self.logger then
        self.logger:write("network", "Paket verworfen: " .. tostring(reason))
      end
      return false, reason
    end

    local profile = {
      id = packet.senderId,
      hostname = packet.senderHostname,
      nickname = packet.senderName,
      status = packet.payload.status or "online",
    }
    self.contacts:update(profile)

    if packet.type == "discovery" then
      self:send(packet.senderId, "discovery_response", self:profile("online"))
    elseif packet.type == "discovery_response" or packet.type == "status" then
      self.bus:broadcast("network:contact", profile)
    elseif packet.type == "ping" then
      self:send(packet.senderId, "pong", {
        replyTo = packet.timestamp,
      })
    elseif packet.type == "pong" then
      self.bus:broadcast("network:pong", {
        senderId = packet.senderId,
        timestamp = packet.timestamp,
      })
    elseif packet.type == "direct_message" then
      local text = tostring(packet.payload.text or "")
      self.history:append_direct(packet.senderId, {
        direction = "in",
        sender = packet.senderName,
        text = text,
      })
      self.bus:broadcast("chat:message", {
        direction = "in",
        peerId = packet.senderId,
        sender = packet.senderName,
        text = text,
      })
    elseif packet.type == "group_message" then
      local room = packet.payload.room or "global"
      local text = tostring(packet.payload.text or "")
      self.history:append_group(room, {
        direction = "in",
        room = room,
        sender = packet.senderName,
        text = text,
      })
      self.bus:broadcast("chat:message", {
        direction = "in",
        room = room,
        sender = packet.senderName,
        text = text,
      })
    end

    if self.logger then
      self.logger:write("network", "Paket verarbeitet: " .. packet.type .. " von " .. tostring(packet.senderId))
    end
    return true
  end

  function self:handle_event(event)
    if event[1] ~= "rednet_message" then
      return false
    end
    local sender_id = event[2]
    local packet = event[3]
    local protocol = event[4]
    if protocol ~= PROTOCOL then
      return false
    end
    self:process_packet(sender_id, packet)
    return true
  end

  return self
end

return network_manager
