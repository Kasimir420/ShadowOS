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
  local left = fake_monitor(66, 20)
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

local function find_contact_index(app, contact_id)
  for index, contact in ipairs(app:contacts()) do
    if contact.id == contact_id then
      return index
    end
  end
  return 1
end

local function find_company_index(app, company_id)
  for index, company in ipairs(app:companies()) do
    if company.id == company_id then
      return index
    end
  end
  return 1
end

local function member_by_contact(faction, contact_id)
  for _, member in ipairs(faction.members or {}) do
    if member.contact_id == contact_id then
      return member
    end
  end
  return nil
end

local function has_company(faction, company_id)
  for _, current_id in ipairs(faction.companies or {}) do
    if current_id == company_id then
      return true
    end
  end
  return false
end

local function faction_count()
  return #shadow.listShadowNetFactions()
end

local function run()
  local root = find_root()
  local contacts_path = fs.combine(root, "data/contacts.cfg")
  local companies_path = fs.combine(root, "data/shadownet/companies.cfg")
  local factions_path = fs.combine(root, "data/shadownet/factions.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(contacts_path)
  remember_file(companies_path)
  remember_file(factions_path)
  remember_file(monitor_layout_path)

  write_file(contacts_path, [[{
  ada = {
    id = "ada",
    name = "Ada Lovelace",
    shadownet_id = "SN-4001",
    shadownet_name = "ada-node",
    tags = {
      "Spieler",
    },
  },
  grace = {
    id = "grace",
    name = "Grace Hopper",
    shadownet_id = "SN-4002",
    shadownet_name = "grace-node",
  },
  linus = {
    id = "linus",
    name = "Linus",
    shadownet_id = "SN-4003",
    shadownet_name = "linus-node",
  },
}
]])
  write_file(companies_path, [[{
  ["ada-engines"] = {
    id = "ada-engines",
    name = "Ada Engines",
    owner = "ada",
    faction_id = "",
    members = {
      {
        contact_id = "ada",
        role = "owner",
      },
    },
    tags = {
      "Tech",
    },
  },
  ["turing-tools"] = {
    id = "turing-tools",
    name = "Turing Tools",
    owner = "grace",
    faction_id = "old-faction",
    members = {
      {
        contact_id = "grace",
        role = "manager",
      },
    },
    tags = {
      "Tools",
    },
  },
}
]])
  write_file(factions_path, [[{
  ["old-faction"] = {
    id = "old-faction",
    name = "Old Faction",
    founder = "linus",
    companies = {
      "turing-tools",
    },
    members = {
      {
        contact_id = "linus",
        rank = "founder",
      },
    },
  },
}
]])

  local osys = boot(root)
  check("Fraktions-API vorhanden", type(shadow.saveShadowNetFaction) == "function" and type(shadow.deleteShadowNetFaction) == "function")
  check("Fraktionen-App registriert", shadow.getAppMetadata("factions") ~= nil)
  check("ShadowNet bleibt lokal", shadow.getShadowNetSummary().network_enabled == false)
  check("Rangmodell vorhanden", #shadow.getShadowNetFactionRanks() >= 6)

  local win = osys:launch_app("factions")
  check("Fraktionen-App startet", win ~= nil and win.app ~= nil)
  local rect = osys.window_manager:content_rect(win)
  check("Fraktionen-App rendert", pcall(function()
    win.app:render(rect)
  end))

  local prompts = {
    "Ada League",
    "Forschungsbund",
    "Lokale Fraktion fuer Organisation und Firmen",
    "SN-4001",
    "Tag 50 09:00",
    "active",
    "Allianz, Forschung",
  }
  osys.keyboard.input = function(_keyboard, _title, initial)
    return true, table.remove(prompts, 1) or initial or ""
  end
  check("Fraktion erstellen", win.app:create_faction() == true and faction_count() == 2)
  local faction = shadow.getShadowNetFaction("ada-league")
  check("Fraktion gespeichert", faction ~= nil and faction.name == "Ada League")
  check("Gruender als Kontakt verknuepft", faction.founder == "ada")
  check("Gruender als Mitglied", member_by_contact(faction, "ada") ~= nil and member_by_contact(faction, "ada").rank == "founder")

  win.app.current_id = faction.id
  check("Mitglied-Auswahl starten", win.app:begin_add_member() == true and win.app.mode == "pick_member")
  win.app.contact_selected = find_contact_index(win.app, "grace")
  prompts = {
    "Offizier",
  }
  check("Mitglied hinzufuegen", win.app:select_member_contact() == true)
  faction = shadow.getShadowNetFaction("ada-league")
  check("Mitglied aus Kontakte verknuepft", member_by_contact(faction, "grace") ~= nil)
  check("ShadowNet-ID aus Kontakt sichtbar", string.find(win.app:member_label(member_by_contact(faction, "grace")), "SN-4002", 1, true) ~= nil)

  win.app.selected_member = 2
  prompts = {
    "Rekrut",
  }
  check("Rang aendern", win.app:change_member_rank() == true and member_by_contact(shadow.getShadowNetFaction("ada-league"), "grace").rank == "recruit")
  check("Mitglied entfernen", win.app:remove_member() == true and member_by_contact(shadow.getShadowNetFaction("ada-league"), "grace") == nil)

  check("Firmen-Auswahl starten", win.app:begin_add_company() == true and win.app.mode == "pick_company")
  win.app.company_selected = find_company_index(win.app, "turing-tools")
  check("Firma zuordnen", win.app:select_company() == true)
  faction = shadow.getShadowNetFaction("ada-league")
  local old_faction = shadow.getShadowNetFaction("old-faction")
  local company = shadow.getShadowNetCompany("turing-tools")
  check("Fraktion verwaltet Firma", has_company(faction, "turing-tools") == true)
  check("Firma zeigt Fraktion", company.faction_id == "ada-league")
  check("Firma maximal eine Fraktion", has_company(old_faction, "turing-tools") == false)

  win.app.query = "Turing"
  check("Suche findet Firma", #win.app:factions() == 1)
  win.app.query = "Allianz"
  check("Suche findet Tag", #win.app:factions() == 1)
  win.app.query = "Ada Lovelace"
  check("Suche findet Mitglied/Gruender", #win.app:factions() == 1)
  win.app.query = ""

  prompts = {
    "Ada League Prime",
    "Forschungsbund Plus",
    "Aktualisierte Fraktionsbeschreibung",
    "Ada Lovelace",
    "Tag 51 10:00",
    "inactive",
    "Allianz, Basis",
  }
  check("Fraktion bearbeiten", win.app:edit_faction() == true)
  faction = shadow.getShadowNetFaction("ada-league")
  check("Fraktion bearbeitet gespeichert", faction.name == "Ada League Prime" and faction.status == "inactive")
  check("Gruendungsdatum gespeichert", faction.founded_at == "Tag 51 10:00")

  local companies_win = osys:launch_app("companies")
  check("Firmen-App startet fuer Integration", companies_win ~= nil and companies_win.app ~= nil)
  check("Firmen-App zeigt Fraktion", companies_win.app:faction_label(shadow.getShadowNetCompany("turing-tools")) == "Ada League Prime")

  win.app.selected_company = 1
  check("Firma entfernen", win.app:remove_company() == true)
  faction = shadow.getShadowNetFaction("ada-league")
  company = shadow.getShadowNetCompany("turing-tools")
  check("Firma aus Fraktion entfernt", has_company(faction, "turing-tools") == false and company.faction_id == "")

  for index = 1, 18 do
    shadow.saveShadowNetFaction({
      id = "bulk-faction-" .. tostring(index),
      name = "Bulk Faction " .. tostring(index),
      founder = "linus",
      short_description = "Scrolltest",
      status = "active",
      members = {
        {
          contact_id = "linus",
          rank = "member",
        },
      },
      tags = {
        "Bulk",
      },
    })
  end
  win.app.mode = "list"
  win.app:render(rect)
  check("Listen-Scroll funktioniert", win.app:handle_event({ "mouse_scroll", 1 }, rect) == true and win.app.scroll > 0)
  check("Listenende erreichbar", win.app:handle_event({ "key", keys["end"] }, rect) == true and win.app.scroll == win.app:max_scroll(rect))

  win.app.current_id = "bulk-faction-1"
  win.app.mode = "detail"
  check("Loeschen bestaetigen", win.app:delete_faction() == true and shadow.getShadowNetFaction("bulk-faction-1") ~= nil)
  check("Fraktion loeschen", win.app:delete_faction() == true and shadow.getShadowNetFaction("bulk-faction-1") == nil)

  win.app.current_id = "ada-league"
  check("Firmen-Auswahl erneut starten", win.app:begin_add_company() == true)
  win.app.company_selected = find_company_index(win.app, "ada-engines")
  check("Zweite Firma zuordnen", win.app:select_company() == true)

  local stats = shadow.getStatistics()
  check("Statistics Fraktionen", tonumber(stats.shadownet_faction_count) and stats.shadownet_faction_count >= 18)
  check("Statistics Fraktionsmitglieder", tonumber(stats.shadownet_faction_member_count) and stats.shadownet_faction_member_count >= 18)
  check("Statistics Fraktionsfirmen", tonumber(stats.shadownet_faction_company_count) and stats.shadownet_faction_company_count >= 1)
  check("Statistics Fraktionsdurchschnitt", tonumber(stats.shadownet_faction_average_members) and stats.shadownet_faction_average_members > 0)

  local rebooted = boot(root)
  check("Persistenz nach Neustart", shadow.getShadowNetFaction("ada-league") ~= nil and shadow.getShadowNetCompany("ada-engines").faction_id == "ada-league")
  local reboot_win = rebooted:launch_app("factions")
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
  local monitor_win = monitor_os:launch_app("factions")
  check("Fraktionen-App Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  local monitor_rect = monitor_os.window_manager:content_rect(monitor_win)
  check("Fraktionen-App Monitor rendert", pcall(function()
    monitor_win.app:render(monitor_rect)
  end))
  check("Fraktionen-App Monitor-Touch", monitor_os:handle_event({ "monitor_touch", "left", monitor_rect.x + 4, monitor_rect.y + 2 }) == true)

  restore()
  print("PHASE8_4_FACTIONS_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE8_4_FACTIONS_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
