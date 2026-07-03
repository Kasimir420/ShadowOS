local original_shutdown = os.shutdown
local native = term.current()

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not fs.exists(dir) then
    fs.makeDir(dir)
  end
  local handle = fs.open(path, "w")
  if not handle then
    error("FEHLER: Datei konnte nicht geschrieben werden: " .. path, 0)
  end
  handle.write(content or "")
  handle.close()
end

local function read_file(path)
  if not fs.exists(path) then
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

local function list_count(path, prefix)
  if not fs.exists(path) or not fs.isDir(path) then
    return 0
  end
  local count = 0
  for _, name in ipairs(fs.list(path)) do
    if not prefix or string.sub(name, 1, #prefix) == prefix then
      count = count + 1
    end
  end
  return count
end

local function find_update_package()
  local candidates = {
    "dist/shadowos_update.lua",
    "shadowos/dist/shadowos_update.lua",
    "outputs/shadowos_update.lua",
    "shadowos/outputs/shadowos_update.lua",
  }
  for _, path in ipairs(candidates) do
    if fs.exists(path) then
      return path
    end
  end
  return nil
end

local function restore()
  os.shutdown = original_shutdown
  term.redirect(native)
end

local function check(name, condition)
  if not condition then
    restore()
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function prepare_existing_installation()
  fs.makeDir("system")
  fs.makeDir("apps")
  fs.makeDir("data")
  fs.makeDir("data/notes")
  fs.makeDir("data/logs")
  fs.makeDir("data/shadownet")
  fs.makeDir("data/statistics")
  fs.makeDir("data/changelog")
  write_file("boot.lua", "-- old boot\n")
  write_file("startup", "-- old startup\n")
  write_file("startup.lua", "-- old startup lua\n")
  write_file("system/kernel.lua", "-- broken old kernel\n")
  write_file("apps/terminal.lua", "-- broken terminal\n")
  write_file("data/settings.cfg", [[{
  version = "0.1.0",
  language = "en",
  theme = "matrix",
  wallpaper = "data/wallpapers/custom.nfp",
  hostname = "base-alpha",
  username = "Kasi",
  password = "secret",
  login_enabled = true,
  ui_scale = "large",
  font_style = "legacy",
}]])
  write_file("data/desktop_icons.cfg", [[{
  {
    id = "customapp",
    label = "Custom",
    app_id = "customapp",
    x = 7,
    y = 8,
    symbol = "C",
  },
}]])
  write_file("data/contacts.cfg", [[{
  {
    name = "Kasi",
    nickname = "Kas",
    hostname = "base-alpha",
    id = "15",
    note = "bleibt",
    company = "ShadowCorp",
    faction = "Basis",
    shadownet_id = "sn-15",
    tags = {
      "Spieler",
      "Freund",
    },
  },
}]])
  write_file("data/chat_history.cfg", [[{
  { from = "Kasi", text = "Hallo" },
}]])
  write_file("data/notes/user_note.txt", "Notiz bleibt erhalten")
  write_file("data/logs/system.log", "Log bleibt erhalten")
  write_file("data/shadownet/future.cfg", "ShadowNet bleibt erhalten")
  write_file("data/shadownet/profiles.cfg", [[{
  ["SN-1001"] = {
    shadownet_id = "SN-1001",
    shadownet_name = "base-alpha",
    display_name = "Kasi-PC",
    status = "active",
  },
}]] )
  write_file("data/shadownet/companies.cfg", [[{
  shadowcorp = {
    id = "shadowcorp",
    name = "ShadowCorp",
    owner = "SN-1001",
  },
}]] )
  write_file("data/shadownet/factions.cfg", [[{
  basis = {
    id = "basis",
    name = "Basis",
    members = {
      "SN-1001",
    },
  },
}]] )
  write_file("data/shadownet/messages.cfg", [[{
  ["msg-1"] = {
    id = "msg-1",
    sender = "SN-1001",
    recipient = "SN-1002",
    subject = "Alt",
    text = "Bleibt lokal erhalten",
    status = "unread",
  },
}]] )
  write_file("data/statistics/local.cfg", "Statistik bleibt erhalten")
  write_file("data/changelog/local.cfg", "Changelog bleibt erhalten")
  write_file("data/changelog.cfg", [[{
  current_version = "0.1.0",
  updates = {
    {
      source = "alt",
      note = "alter Eintrag bleibt",
    },
  },
  developer_notes = {
    {
      note = "intern bleibt",
    },
  },
}]])
end

local function assert_preserved()
  local settings = read_file("data/settings.cfg") or ""
  check("Sprache erhalten", string.find(settings, 'language = "en"', 1, true) ~= nil)
  check("Theme erhalten", string.find(settings, 'theme = "matrix"', 1, true) ~= nil)
  check("Wallpaper erhalten", string.find(settings, 'wallpaper = "data/wallpapers/custom.nfp"', 1, true) ~= nil)
  check("Hostname erhalten", string.find(settings, 'hostname = "base-alpha"', 1, true) ~= nil)
  check("Benutzername erhalten", string.find(settings, 'username = "Kasi"', 1, true) ~= nil)
  check("Passwort erhalten", string.find(settings, 'password = "secret"', 1, true) ~= nil)
  check("Version aktualisiert", string.find(settings, 'version = "0.1.1"', 1, true) ~= nil)
  check("Entfernte Settings bereinigt", string.find(settings, "font_style", 1, true) == nil)
  check("Developer Debug Setting migriert", string.find(settings, "developer_show_debug = false", 1, true) ~= nil)
  check("Developer Performance Setting migriert", string.find(settings, "developer_performance_monitor = true", 1, true) ~= nil)
  check("Developer Tools Sichtbarkeit migriert", string.find(settings, "developer_tools_visible = true", 1, true) ~= nil)
  check("Desktop-Konfiguration erhalten", string.find(read_file("data/desktop_icons.cfg") or "", "customapp", 1, true) ~= nil)
  check("Kontakte erhalten", string.find(read_file("data/contacts.cfg") or "", "Kasi", 1, true) ~= nil)
  check("Kontakt-Tags erhalten", string.find(read_file("data/contacts.cfg") or "", "Spieler", 1, true) ~= nil)
  check("Kontakt-ShadowNet-ID erhalten", string.find(read_file("data/contacts.cfg") or "", "sn-15", 1, true) ~= nil)
  check("Chatdaten erhalten", string.find(read_file("data/chat_history.cfg") or "", "Hallo", 1, true) ~= nil)
  check("Notizen erhalten", read_file("data/notes/user_note.txt") == "Notiz bleibt erhalten")
  check("Logs erhalten", read_file("data/logs/system.log") == "Log bleibt erhalten")
  check("ShadowNet erhalten", read_file("data/shadownet/future.cfg") == "ShadowNet bleibt erhalten")
  check("ShadowNet-Profile erhalten", string.find(read_file("data/shadownet/profiles.cfg") or "", "SN-1001", 1, true) ~= nil)
  check("ShadowNet-Firmen erhalten", string.find(read_file("data/shadownet/companies.cfg") or "", "ShadowCorp", 1, true) ~= nil)
  check("ShadowNet-Fraktionen erhalten", string.find(read_file("data/shadownet/factions.cfg") or "", "Basis", 1, true) ~= nil)
  check("ShadowNet-Nachrichten erhalten", string.find(read_file("data/shadownet/messages.cfg") or "", "Bleibt lokal erhalten", 1, true) ~= nil)
  check("Statistik erhalten", read_file("data/statistics/local.cfg") == "Statistik bleibt erhalten")
  local statistics_cfg = read_file("data/statistics.cfg") or ""
  check("Statistik-Zeitbasis migriert", string.find(statistics_cfg, 'time_basis = "shadowos"', 1, true) ~= nil)
  check("Statistik-Updatezeit geschrieben", string.find(statistics_cfg, "last_update", 1, true) ~= nil)
  check("Statistik ohne Host-Datum", string.find(statistics_cfg, "2026-", 1, true) == nil)
  check("Changelog erhalten", read_file("data/changelog/local.cfg") == "Changelog bleibt erhalten")
  local changelog_cfg = read_file("data/changelog.cfg") or ""
  check("Changelog-Version migriert", string.find(changelog_cfg, 'current_version = "0.1.1"', 1, true) ~= nil)
  check("Changelog-Updatehistorie geschrieben", string.find(changelog_cfg, 'source = "update"', 1, true) ~= nil)
  check("Changelog-alte Daten erhalten", string.find(changelog_cfg, "alter Eintrag bleibt", 1, true) ~= nil)
  check("Changelog-Entwicklernotizen erhalten", string.find(changelog_cfg, "intern bleibt", 1, true) ~= nil)
end

local function run()
  local update_path = find_update_package()
  check("Update-Paket vorhanden", update_path ~= nil)

  prepare_existing_installation()
  local backups_before = list_count("data/backups")
  local snapshots_before = list_count("data/snapshots")
  local reports_before = list_count("data/logs", "update_report_")

  os.shutdown = function()
    error("UPDATE_SHUTDOWN", 0)
  end
  local ok, err = pcall(dofile, update_path)
  term.redirect(native)

  check("Update-Paket beendet ueber Shutdown", ok == false and tostring(err) == "UPDATE_SHUTDOWN")
  check("Kernel aktualisiert", string.find(read_file("system/kernel.lua") or "", "local kernel", 1, true) ~= nil)
  check("Terminal aktualisiert", string.find(read_file("apps/terminal.lua") or "", "function terminal.create", 1, true) ~= nil)
  local app_manager = read_file("apps/app_manager.lua") or ""
  check("App-Manager Scroll-Fix aktualisiert", string.find(app_manager, "function self:scroll_by", 1, true) ~= nil)
  check("App-Manager Mausrad-Scroll enthalten", string.find(app_manager, "mouse_scroll", 1, true) ~= nil)
  check("ShadowNet Messages App aktualisiert", string.find(read_file("apps/shadownet_messages.lua") or "", "local shadownet_messages", 1, true) ~= nil)
  check("ShadowNet Messages Metadaten aktualisiert", string.find(read_file("apps/shadownet_messages.app") or "", 'id = "shadownet_messages"', 1, true) ~= nil)
  check("Firmen-App aktualisiert", string.find(read_file("apps/companies.lua") or "", "local companies_app", 1, true) ~= nil)
  check("Firmen-Metadaten aktualisiert", string.find(read_file("apps/companies.app") or "", 'id = "companies"', 1, true) ~= nil)
  check("Fraktionen-App aktualisiert", string.find(read_file("apps/factions.lua") or "", "local factions_app", 1, true) ~= nil)
  check("Fraktionen-Metadaten aktualisiert", string.find(read_file("apps/factions.app") or "", 'id = "factions"', 1, true) ~= nil)
  check("Developer Tools App aktualisiert", string.find(read_file("apps/dev_tools.lua") or "", "local dev_tools", 1, true) ~= nil)
  check("Developer Tools Metadaten aktualisiert", string.find(read_file("apps/devtools.app") or "", "requires_developer = true", 1, true) ~= nil)
  check("Developer Tools System aktualisiert", string.find(read_file("system/developer_tools.lua") or "", "shadownet_diagnostics", 1, true) ~= nil)
  check("Backup erstellt", list_count("data/backups") > backups_before)
  check("Snapshot erstellt", list_count("data/snapshots") > snapshots_before)
  check("Update-Report geschrieben", list_count("data/logs", "update_report_") > reports_before)
  check("Update-Manifest geschrieben", fs.exists("data/update_manifest.cfg"))
  assert_preserved()

  restore()
  print("UPDATE_PACKAGE_SMOKE_OK")
  original_shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("UPDATE_PACKAGE_SMOKE_FAIL")
  print(tostring(err))
  original_shutdown()
end
