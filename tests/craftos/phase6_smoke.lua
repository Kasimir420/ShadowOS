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
  local left = fake_monitor(50, 18)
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

local function has_tag(contact, tag)
  for _, item in ipairs(contact.tags or {}) do
    if item == tag then
      return true
    end
  end
  return false
end

local function run()
  local root = find_root()
  local contacts_path = fs.combine(root, "data/contacts.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(contacts_path)
  remember_file(monitor_layout_path)

  write_file(contacts_path, [[{
  {
    id = "15",
    name = "Kasi-PC",
    nickname = "Kasi",
    company = "ShadowCorp",
    faction = "Basis",
    note = "Altformat bleibt",
    tags = {
      "Spieler",
    },
  },
}
]])

  local osys = boot(root)
  check("Kontakt-Manager vorhanden", osys.contacts ~= nil)
  check("Kontakt-API vorhanden", type(shadow.createContact) == "function" and type(shadow.updateContact) == "function")

  local migrated = shadow.getContact("15")
  check("Altformat migriert", migrated ~= nil and migrated.notes == "Altformat bleibt")
  check("Altformat Tag erhalten", has_tag(migrated, "Spieler"))

  local created = shadow.createContact({
    name = "Ada Lovelace",
    nickname = "Ada",
    description = "Analystin",
    notes = "Erste Notiz",
    location = "Spawn",
    faction = "Forscher",
    company = "ShadowCorp",
    phone = "12345",
    email = "ada@shadow.local",
    shadownet_id = "sn-ada",
    shadownet_name = "ada-node",
    tags = { "Freund", "NPC", "Freund" },
  })
  check("Kontakt erstellen", created ~= nil and created.id ~= nil)
  check("Tags normalisiert", #created.tags == 2 and has_tag(created, "Freund") and has_tag(created, "NPC"))
  check("Suche Name", #shadow.searchContacts("Ada") >= 1)
  check("Suche Firma", #shadow.searchContacts("ShadowCorp") >= 2)
  check("Suche Fraktion", #shadow.searchContacts("Forscher") >= 1)

  local updated = shadow.updateContact(created.id, {
    name = "Ada Byron",
    nickname = "Ada",
    company = "Analytical Engines",
    faction = "Mathe",
    tags = { "Firma", "Spieler" },
  })
  check("Kontakt bearbeiten", updated ~= nil and updated.name == "Ada Byron" and updated.company == "Analytical Engines")
  check("Tag-Bearbeitung", has_tag(updated, "Firma") and has_tag(updated, "Spieler"))
  check("Suche nach Bearbeitung", #shadow.searchContacts("Analytical") == 1)

  local persisted_id = updated.id
  local rebooted = boot(root)
  check("Kontakt nach Neustart erhalten", shadow.getContact(persisted_id).name == "Ada Byron")
  local stats = shadow.getStatistics()
  check("Statistics Kontaktanzahl", tonumber(stats.contact_count) >= 2)

  for index = 1, 14 do
    shadow.createContact({
      name = "Kontakt " .. tostring(index),
      nickname = "K" .. tostring(index),
      description = "Testkontakt",
      company = index % 2 == 0 and "Firma" or "Markt",
      faction = "Test",
      tags = { "Test" },
    })
  end

  local meta = shadow.getAppMetadata("contacts")
  check("Kontakte-App registriert", meta ~= nil and meta.entry == "apps/contacts.lua")
  local win = rebooted:launch_app("contacts")
  check("Kontakte-App startet", win ~= nil and win.app ~= nil)
  local rect = rebooted.window_manager:content_rect(win)
  check("Kontakte-App rendert", pcall(function()
    win.app:render(rect)
  end))
  check("Kontakte-App scrollt per Mausrad", win.app:handle_event({ "mouse_scroll", 1 }, rect) == true and win.app.scroll > 0)
  check("Kontakte-App Ende erreichbar", win.app:handle_event({ "key", keys["end"] }, rect) == true and win.app.scroll == win.app:max_scroll(rect))
  win.app.query = ""
  win.app.selected = 1
  win.app.scroll = 0
  check("Kontakte-App Suche per Zeichen", win.app:handle_event({ "char", "A" }, rect) == true and win.app.query == "A")
  win.app.query = "Ada"
  win.app.selected = 1
  win.app.scroll = 0
  check("Kontakte-App Detailansicht", win.app:handle_event({ "key", keys.enter }, rect) == true and win.app.mode == "detail")
  check("Kontakte-App Detail scrollt", win.app:handle_event({ "mouse_scroll", 1 }, rect) == true)

  local prompts = {
    "Grace Hopper",
    "Grace",
    "Compiler-Pionierin",
    "Notiz ueber Grace",
    "HQ",
    "Forschung",
    "Navy",
    "555",
    "grace@shadow.local",
    "sn-grace",
    "grace-node",
    "Freund, Firma",
  }
  local prompt_index = 0
  rebooted.keyboard.input = function(_keyboard, _title, initial)
    prompt_index = prompt_index + 1
    return true, prompts[prompt_index] or initial or ""
  end
  win.app.mode = "list"
  win.app.query = ""
  check("Kontakte-App erstellt per Bildschirmtastatur", win.app:create_contact() == true and shadow.searchContacts("Grace")[1] ~= nil)

  local grace = shadow.searchContacts("Grace")[1]
  check("Kontakte-App Tags per Bildschirmtastatur", grace ~= nil and has_tag(grace, "Freund") and has_tag(grace, "Firma"))
  check("Kontakt loeschen erster Schritt", shadow.deleteContact(grace.id) == true)
  check("Kontakt geloescht", shadow.getContact(grace.id) == nil)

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
  local monitor_win = monitor_os:launch_app("contacts")
  check("Kontakte-App Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  local monitor_rect = monitor_os.window_manager:content_rect(monitor_win)
  check("Kontakte-App Monitor rendert", pcall(function()
    monitor_win.app:render(monitor_rect)
  end))
  check("Kontakte-App Monitor-Touch", monitor_os:handle_event({ "monitor_touch", "left", monitor_rect.x + monitor_rect.w - 1, monitor_rect.y + monitor_rect.h - 2 }) == true)

  restore()
  print("PHASE6_CONTACTS_SMOKE_OK")
  print("PHASE6_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE6_CONTACTS_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
