local function find_root()
  local candidates = {
    "shadowos",
    "",
  }

  for _, root in ipairs(candidates) do
    if fs.exists(fs.combine(root, "system/kernel.lua")) then
      return root
    end
  end

  error("ShadowOS-Projektwurzel nicht gefunden.")
end

local function check(name, condition)
  if not condition then
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local root = find_root()
local contacts_path = fs.combine(root, "data/contacts.cfg")
local history_path = fs.combine(root, "data/chat_history.cfg")

local function read_optional(path)
  if not fs.exists(path) then
    return false, nil
  end
  local handle = fs.open(path, "r")
  if not handle then
    return false, nil
  end
  local content = handle.readAll()
  handle.close()
  return true, content
end

local function write_optional(path, existed, content)
  if existed then
    local handle = fs.open(path, "w")
    if handle then
      handle.write(content or "")
      handle.close()
    end
  elseif fs.exists(path) then
    fs.delete(path)
  end
end

local contacts_existed, contacts_content = read_optional(contacts_path)
local history_existed, history_content = read_optional(history_path)

local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Contact Manager vorhanden", osys.contacts ~= nil)
check("Chat History vorhanden", osys.chat_history ~= nil)
check("Network Manager vorhanden", osys.network ~= nil)

local status = shadow.getNetworkStatus()
check("Netzwerkstatus lesbar", type(status) == "table")
check("Modemscan liefert Tabelle", type(status.modems) == "table")

local start_ok, start_err = shadow.startNetwork()
check("Netzwerkstart stuerzt nicht ab", type(start_ok) == "boolean")
if not start_ok then
  check("Netzwerkstart meldet Grund", type(start_err) == "string")
end

local packet = {
  protocol = "shadowos",
  version = "0.1.0",
  type = "direct_message",
  senderId = 42,
  senderName = "Kasi",
  senderHostname = "base-alpha",
  receiverId = osys.network:profile().id,
  timestamp = 1,
  payload = {
    text = "Hallo ShadowOS",
  },
}

check("Valides Paket akzeptiert", osys.network:validate_packet(packet))
check("Direktnachricht verarbeitet", osys.network:process_packet(42, packet))
check("Kontakt angelegt", shadow.getContact(42) ~= nil)
check("Kontaktname gespeichert", shadow.getContact(42).nickname == "Kasi")
check("Direktverlauf empfangen", #shadow.getDirectChatHistory(42) >= 1)

local bad_packet = {
  protocol = "shadowos",
  version = "0.1.0",
  type = "execute_file",
  senderId = 99,
  payload = {},
}
local valid_bad = osys.network:validate_packet(bad_packet)
check("Unbekannter Pakettyp abgelehnt", not valid_bad)

local group_packet = {
  protocol = "shadowos",
  version = "0.1.0",
  type = "group_message",
  senderId = 43,
  senderName = "Node43",
  senderHostname = "lab-node",
  receiverId = nil,
  timestamp = 2,
  payload = {
    room = "global",
    text = "Gruppenmeldung",
  },
}
check("Gruppennachricht verarbeitet", osys.network:process_packet(43, group_packet))
check("Gruppenverlauf empfangen", #shadow.getGroupChatHistory("global") >= 1)

local send_ok, send_err = shadow.sendDirectMessage(42, "Antwort")
check("Direktnachricht lokal speicherbar", #shadow.getDirectChatHistory(42) >= 2)
check("Direktnachricht ohne Modem meldet Status", type(send_ok) == "boolean" and (send_ok or type(send_err) == "string"))

local group_ok, group_err = shadow.sendGroupMessage("global", "Lokale Gruppe")
check("Gruppennachricht lokal speicherbar", #shadow.getGroupChatHistory("global") >= 2)
check("Gruppennachricht ohne Modem meldet Status", type(group_ok) == "boolean" and (group_ok or type(group_err) == "string"))

local pong_packet = {
  protocol = "shadowos",
  version = "0.1.0",
  type = "pong",
  senderId = 42,
  senderName = "Kasi",
  senderHostname = "base-alpha",
  receiverId = osys.network:profile().id,
  timestamp = 3,
  payload = {
    replyTo = 2,
  },
}
check("Rednet-Event verarbeitet", osys:handle_event({ "rednet_message", 42, pong_packet, "shadowos" }))

local chat_window = osys:launch_app("chat")
check("Chat-App startet", chat_window ~= nil)
local settings_window = osys:launch_app("settings")
check("Settings-App startet", settings_window ~= nil)

local ok_draw = pcall(function()
  osys:draw()
end)
check("Phase-3-UI renderbar", ok_draw)

shadow.stopNetwork()
write_optional(contacts_path, contacts_existed, contacts_content)
write_optional(history_path, history_existed, history_content)

print("PHASE3_SMOKE_OK")
os.shutdown()
