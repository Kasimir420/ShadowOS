local original_peripheral = peripheral
local original_global_peripheral = _G.peripheral
local native = term.current()
local cleanup_files = {}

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
  error("ShadowOS-Projektwurzel nicht gefunden.", 0)
end

local function read_file(path)
  if not fs.exists(path) or fs.isDir(path) then
    return nil
  end
  local handle = fs.open(path, "r")
  if not handle then
    return nil
  end
  local content = handle.readAll()
  handle.close()
  return content
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not fs.exists(dir) then
    fs.makeDir(dir)
  end
  local handle = fs.open(path, "w")
  if not handle then
    error("Datei konnte nicht geschrieben werden: " .. tostring(path), 0)
  end
  handle.write(content or "")
  handle.close()
end

local function remember_file(path)
  cleanup_files[path] = {
    exists = fs.exists(path),
    content = read_file(path),
  }
end

local function restore()
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  for path, entry in pairs(cleanup_files) do
    if entry.exists then
      write_file(path, entry.content or "")
    elseif fs.exists(path) then
      fs.delete(path)
    end
  end
end

local function check(name, condition)
  if not condition then
    restore()
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function fake_monitor(width, height)
  local monitor = {
    width = width,
    height = height,
    x = 1,
    y = 1,
    text_color = colors.white,
    background_color = colors.black,
  }
  function monitor.getSize()
    return monitor.width, monitor.height
  end
  function monitor.write(_text)
  end
  function monitor.blit(_text, _fg, _bg)
  end
  function monitor.clear()
  end
  function monitor.clearLine()
  end
  function monitor.setCursorPos(x, y)
    monitor.x = x
    monitor.y = y
  end
  function monitor.getCursorPos()
    return monitor.x, monitor.y
  end
  function monitor.setCursorBlink(_blink)
  end
  function monitor.getCursorBlink()
    return false
  end
  function monitor.isColor()
    return true
  end
  monitor.isColour = monitor.isColor
  function monitor.setTextColor(color)
    monitor.text_color = color
  end
  monitor.setTextColour = monitor.setTextColor
  function monitor.getTextColor()
    return monitor.text_color
  end
  monitor.getTextColour = monitor.getTextColor
  function monitor.setBackgroundColor(color)
    monitor.background_color = color
  end
  monitor.setBackgroundColour = monitor.setBackgroundColor
  function monitor.getBackgroundColor()
    return monitor.background_color
  end
  monitor.getBackgroundColour = monitor.getBackgroundColor
  function monitor.scroll(_lines)
  end
  function monitor.setTextScale(_scale)
  end
  return monitor
end

local function fake_peripheral()
  local left = fake_monitor(60, 20)
  return {
    getNames = function()
      return { "left" }
    end,
    getType = function(name)
      if name == "left" then
        return "monitor"
      end
      return nil
    end,
    wrap = function(name)
      if name == "left" then
        return left
      end
      return nil
    end,
  }
end

local function boot(root)
  local kernel = dofile(fs.combine(root, "system/kernel.lua"))
  return kernel.boot({
    root = root,
    test_mode = true,
  })
end

local function count_messages(status, folder)
  local count = 0
  for _, message in ipairs(shadow.listShadowNetMessages()) do
    if (not status or message.status == status) and (not folder or message.folder == folder) then
      count = count + 1
    end
  end
  return count
end

local function find_message(subject)
  for _, message in ipairs(shadow.listShadowNetMessages()) do
    if message.subject == subject then
      return message
    end
  end
  return nil
end

local function run()
  local root = find_root()
  local contacts_path = fs.combine(root, "data/contacts.cfg")
  local messages_path = fs.combine(root, "data/shadownet/messages.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(contacts_path)
  remember_file(messages_path)
  remember_file(monitor_layout_path)

  write_file(contacts_path, [[{
  ada = {
    id = "ada",
    name = "Ada Lovelace",
    nickname = "Ada",
    company = "Analytical Engines",
    faction = "Forscher",
    shadownet_id = "SN-2001",
    shadownet_name = "ada-node",
    tags = {
      "Spieler",
    },
  },
  grace = {
    id = "grace",
    name = "Grace Hopper",
    shadownet_id = "SN-2002",
    shadownet_name = "grace-node",
  },
}
]])
  write_file(messages_path, "{}")

  local osys = boot(root)
  check("ShadowNet Messages API vorhanden", type(shadow.saveShadowNetMessage) == "function" and type(shadow.deleteShadowNetMessage) == "function")
  check("ShadowNet Messages App registriert", shadow.getAppMetadata("shadownet_messages") ~= nil)
  check("ShadowNet bleibt lokal", shadow.getShadowNetSummary().network_enabled == false)

  local win = osys:launch_app("shadownet_messages")
  check("ShadowNet Messages startet", win ~= nil and win.app ~= nil)
  local rect = osys.window_manager:content_rect(win)
  check("ShadowNet Messages rendert", pcall(function()
    win.app:render(rect)
  end))

  local prompts = {
    "Phase 8.2 Test",
    "Lokale Nachricht ohne Netzwerk",
  }
  osys.keyboard.input = function(_keyboard, _title, initial)
    return true, table.remove(prompts, 1) or initial or ""
  end
  check("Nachricht erstellen Empfaengerwahl", win.app:begin_compose() == true and win.app.mode == "pick")
  check("Kontakt auswaehlbar", #win.app:contacts() == 2)
  check("Nachricht vorbereiten", win.app:select_contact() == true and win.app.mode == "compose_action")
  check("Nachricht lokal senden", win.app:save_compose(false) == true and count_messages("read", "sent") == 1)
  check("Gesendet-Bereich", win.app.folder == "sent" and find_message("Phase 8.2 Test") ~= nil)

  prompts = {
    "SN-2002",
    "Draft Betreff",
    "Draft Text",
  }
  check("Neuen Entwurf starten", win.app:begin_compose() == true)
  check("Entwurf manuell adressieren", win.app:select_manual_recipient() == true and win.app.mode == "compose_action")
  check("Entwurf speichern", win.app:save_compose(true) == true and count_messages("draft", "drafts") == 1)
  local draft = find_message("Draft Betreff")
  check("Entwurf vorhanden", draft ~= nil and draft.status == "draft")

  prompts = {
    "SN-2002",
    "Draft Bearbeitet",
    "Bearbeiteter Draft Text",
  }
  check("Entwurf bearbeiten starten", win.app:begin_compose(draft) == true)
  check("Entwurf bearbeiten", win.app:select_manual_recipient() == true and win.app:save_compose(true) == true)
  check("Entwurf bearbeitet gespeichert", find_message("Draft Bearbeitet") ~= nil)
  local edited_draft = find_message("Draft Bearbeitet")
  win.app.current_id = edited_draft.id
  win.app.mode = "detail"
  check("Entwurf senden", win.app:handle_event({ "key", keys.s }, rect) == true and count_messages("draft", "drafts") == 0)

  local incoming = shadow.saveShadowNetMessage({
    id = "incoming-1",
    sender = "SN-2001",
    recipient = "shadowos",
    subject = "Eingang",
    text = "Lokale Testnachricht",
    status = "unread",
    folder = "inbox",
  })
  check("Eingehende Nachricht speicherbar", incoming ~= nil and incoming.status == "unread")
  check("Posteingang umschaltbar", win.app:switch_folder("inbox") == true and #win.app:messages() == 1)
  check("Nachricht lesen setzt gelesen", win.app:open_selected() == true and shadow.getShadowNetMessage("incoming-1").status == "read")
  check("Nachricht archivieren", win.app:archive_current() == true and shadow.getShadowNetMessage("incoming-1").status == "archived")

  win.app.query = "Phase"
  win.app:switch_folder("sent")
  check("Suche findet Betreff", #win.app:messages() >= 1)
  win.app.query = "SN-2002"
  check("Suche findet ShadowNet-ID", #win.app:messages() >= 1)
  win.app.query = ""

  for index = 1, 18 do
    shadow.saveShadowNetMessage({
      id = "bulk-" .. tostring(index),
      sender = "shadowos",
      local_sender = "shadowos",
      recipient = "SN-2001",
      subject = "Bulk " .. tostring(index),
      text = "Scrolltest",
      status = "read",
      folder = "sent",
    })
  end
  win.app:switch_folder("sent")
  win.app:render(rect)
  check("Listen-Scroll funktioniert", win.app:handle_event({ "mouse_scroll", 1 }, rect) == true and win.app.scroll > 0)
  check("Listenende erreichbar", win.app:handle_event({ "key", keys["end"] }, rect) == true and win.app.scroll == win.app:max_scroll(rect))

  local delete_target = find_message("Bulk 1")
  win.app.current_id = delete_target.id
  win.app.mode = "detail"
  check("Loeschen bestaetigen", win.app:delete_current() == true and shadow.getShadowNetMessage(delete_target.id) ~= nil)
  check("Nachricht loeschen", win.app:delete_current() == true and shadow.getShadowNetMessage(delete_target.id) == nil)

  local stats = shadow.getStatistics()
  check("Statistics Nachrichten", tonumber(stats.shadownet_message_count) and stats.shadownet_message_count > 0)
  check("Statistics Entwuerfe", tonumber(stats.shadownet_draft_count) == 0)
  check("Statistics Archiv", tonumber(stats.shadownet_archived_message_count) == 1)

  local rebooted = boot(root)
  check("Persistenz nach Neustart", #shadow.listShadowNetMessages() >= 20)
  local reboot_win = rebooted:launch_app("shadownet_messages")
  check("App nach Neustart startet", reboot_win ~= nil and reboot_win.app ~= nil)

  peripheral = fake_peripheral()
  _G.peripheral = peripheral
  term.redirect(native)
  write_file(monitor_layout_path, [[{
  roles = {
    terminal = "unassigned",
    left = "desktop",
  },
}
]])
  local monitor_os = boot(root)
  local monitor_win = monitor_os:launch_app("shadownet_messages")
  check("Messages-App Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  local monitor_rect = monitor_os.window_manager:content_rect(monitor_win)
  check("Messages-App Monitor rendert", pcall(function()
    monitor_win.app:render(monitor_rect)
  end))
  check("Messages-App Monitor-Touch", monitor_os:handle_event({ "monitor_touch", "left", monitor_rect.x + 4, monitor_rect.y + 1 }) == true)

  restore()
  print("PHASE8_2_SHADOWNET_MESSAGES_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE8_2_SHADOWNET_MESSAGES_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
