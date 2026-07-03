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
  local left = fake_monitor(64, 20)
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

local function member_by_contact(company, contact_id)
  for _, member in ipairs(company.members or {}) do
    if member.contact_id == contact_id then
      return member
    end
  end
  return nil
end

local function company_count()
  return #shadow.listShadowNetCompanies()
end

local function run()
  local root = find_root()
  local contacts_path = fs.combine(root, "data/contacts.cfg")
  local companies_path = fs.combine(root, "data/shadownet/companies.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(contacts_path)
  remember_file(companies_path)
  remember_file(monitor_layout_path)

  write_file(contacts_path, [[{
  ada = {
    id = "ada",
    name = "Ada Lovelace",
    nickname = "Ada",
    company = "Analytical Engines",
    faction = "Forscher",
    shadownet_id = "SN-3001",
    shadownet_name = "ada-node",
    tags = {
      "Spieler",
    },
  },
  grace = {
    id = "grace",
    name = "Grace Hopper",
    shadownet_id = "SN-3002",
    shadownet_name = "grace-node",
    tags = {
      "Manager",
    },
  },
  linus = {
    id = "linus",
    name = "Linus",
    shadownet_id = "SN-3003",
    shadownet_name = "linus-node",
  },
}
]])
  write_file(companies_path, "{}")

  local osys = boot(root)
  check("Firmen-API vorhanden", type(shadow.saveShadowNetCompany) == "function" and type(shadow.deleteShadowNetCompany) == "function")
  check("Firmen-App registriert", shadow.getAppMetadata("companies") ~= nil)
  check("ShadowNet bleibt lokal", shadow.getShadowNetSummary().network_enabled == false)
  check("Rollenmodell vorhanden", #shadow.getShadowNetCompanyRoles() >= 5)

  local win = osys:launch_app("companies")
  check("Firmen-App startet", win ~= nil and win.app ~= nil)
  local rect = osys.window_manager:content_rect(win)
  check("Firmen-App rendert", pcall(function()
    win.app:render(rect)
  end))

  local prompts = {
    "Ada Engines",
    "Analytical tools",
    "Lokale Firma fuer Analyse und Handel",
    "SN-3001",
    "",
    "Tag 42 12:00",
    "active",
    "Tech, Handel",
  }
  osys.keyboard.input = function(_keyboard, _title, initial)
    return true, table.remove(prompts, 1) or initial or ""
  end
  check("Firma erstellen", win.app:create_company() == true and company_count() == 1)
  local company = shadow.getShadowNetCompany("ada-engines")
  check("Firma gespeichert", company ~= nil and company.name == "Ada Engines")
  check("Eigentuemer als Kontakt verknuepft", company.owner == "ada")
  check("Eigentuemer als Mitglied", member_by_contact(company, "ada") ~= nil and member_by_contact(company, "ada").role == "owner")

  win.app.current_id = company.id
  check("Mitglied-Auswahl starten", win.app:begin_add_member() == true and win.app.mode == "pick_member")
  win.app.contact_selected = find_contact_index(win.app, "grace")
  prompts = {
    "Manager",
  }
  check("Mitglied hinzufuegen", win.app:select_member_contact() == true)
  company = shadow.getShadowNetCompany("ada-engines")
  check("Mitglied aus Kontakte verknuepft", member_by_contact(company, "grace") ~= nil)
  check("ShadowNet-ID aus Kontakt sichtbar", string.find(win.app:member_label(member_by_contact(company, "grace")), "SN-3002", 1, true) ~= nil)

  win.app.query = "Grace"
  check("Suche findet Mitglied", #win.app:companies() == 1)
  win.app.query = "Handel"
  check("Suche findet Tag", #win.app:companies() == 1)
  win.app.query = ""

  win.app.selected_member = 2
  prompts = {
    "Gast",
  }
  check("Rolle aendern", win.app:change_member_role() == true and member_by_contact(shadow.getShadowNetCompany("ada-engines"), "grace").role == "guest")
  check("Mitglied entfernen", win.app:remove_member() == true and member_by_contact(shadow.getShadowNetCompany("ada-engines"), "grace") == nil)

  prompts = {
    "Ada Engines GmbH",
    "Updated",
    "Aktualisierte Beschreibung",
    "Ada Lovelace",
    "",
    "Tag 43 08:00",
    "inactive",
    "Tech, Basis",
  }
  check("Firma bearbeiten", win.app:edit_company() == true)
  company = shadow.getShadowNetCompany("ada-engines")
  check("Firma bearbeitet gespeichert", company.name == "Ada Engines GmbH" and company.status == "inactive")
  check("Gruendungsdatum gespeichert", company.founded_at == "Tag 43 08:00")

  for index = 1, 18 do
    shadow.saveShadowNetCompany({
      id = "bulk-company-" .. tostring(index),
      name = "Bulk Company " .. tostring(index),
      owner = "linus",
      short_description = "Scrolltest",
      status = "active",
      members = {
        {
          contact_id = "linus",
          role = "employee",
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

  win.app.current_id = "bulk-company-1"
  win.app.mode = "detail"
  check("Loeschen bestaetigen", win.app:delete_company() == true and shadow.getShadowNetCompany("bulk-company-1") ~= nil)
  check("Firma loeschen", win.app:delete_company() == true and shadow.getShadowNetCompany("bulk-company-1") == nil)

  local stats = shadow.getStatistics()
  check("Statistics Firmen", tonumber(stats.shadownet_company_count) and stats.shadownet_company_count >= 18)
  check("Statistics Firmenmitglieder", tonumber(stats.shadownet_company_member_count) and stats.shadownet_company_member_count >= 18)
  check("Statistics Durchschnitt", tonumber(stats.shadownet_company_average_members) and stats.shadownet_company_average_members > 0)

  local rebooted = boot(root)
  check("Persistenz nach Neustart", shadow.getShadowNetCompany("ada-engines") ~= nil)
  local reboot_win = rebooted:launch_app("companies")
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
  local monitor_win = monitor_os:launch_app("companies")
  check("Firmen-App Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  local monitor_rect = monitor_os.window_manager:content_rect(monitor_win)
  check("Firmen-App Monitor rendert", pcall(function()
    monitor_win.app:render(monitor_rect)
  end))
  check("Firmen-App Monitor-Touch", monitor_os:handle_event({ "monitor_touch", "left", monitor_rect.x + 4, monitor_rect.y + 2 }) == true)

  restore()
  print("PHASE8_3_COMPANIES_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE8_3_COMPANIES_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
