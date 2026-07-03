local original_shutdown = os.shutdown
local original_reboot = os.reboot
local original_installer_mode = _G.SHADOWOS_INSTALLER_MODE
local original_test_setup = _G.SHADOWOS_TEST_SETUP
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

local function find_installer()
  local candidates = {
    "dist/shadowos_startup_installer.lua",
    "shadowos/dist/shadowos_startup_installer.lua",
  }
  for _, path in ipairs(candidates) do
    if fs.exists(path) then
      return path
    end
  end
  return nil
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

local function restore()
  os.shutdown = original_shutdown
  os.reboot = original_reboot
  _G.SHADOWOS_INSTALLER_MODE = original_installer_mode
  _G.SHADOWOS_TEST_SETUP = original_test_setup
  term.redirect(native)
end

local function check(name, condition)
  if not condition then
    restore()
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function run_installer(path, mode)
  _G.SHADOWOS_INSTALLER_MODE = mode
  _G.SHADOWOS_TEST_SETUP = nil
  os.shutdown = function()
    error("INSTALLER_SHUTDOWN", 0)
  end
  os.reboot = function()
    error("INSTALLER_REBOOT", 0)
  end
  local ok, err = pcall(dofile, path)
  term.redirect(native)
  check("Installer beendet ueber Shutdown (" .. mode .. ")", ok == false and tostring(err) == "INSTALLER_SHUTDOWN")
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

local function assert_user_data_preserved()
  local settings = read_file("data/settings.cfg") or ""
  check("Sprache erhalten", string.find(settings, 'language = "en"', 1, true) ~= nil)
  check("Theme erhalten", string.find(settings, 'theme = "matrix"', 1, true) ~= nil)
  check("Wallpaper erhalten", string.find(settings, 'wallpaper = "data/wallpapers/custom.nfp"', 1, true) ~= nil)
  check("Hostname erhalten", string.find(settings, 'hostname = "base-alpha"', 1, true) ~= nil)
  check("Benutzername erhalten", string.find(settings, 'username = "Kasi"', 1, true) ~= nil)
  check("Passwort erhalten", string.find(settings, 'password = "secret"', 1, true) ~= nil)
  check("Version migriert", string.find(settings, 'version = "0.1.1"', 1, true) ~= nil)
  check("Legacy-Font entfernt", string.find(settings, "font_style", 1, true) == nil)
  check("Desktop-Layout erhalten", string.find(read_file("data/desktop_icons.cfg") or "", "customapp", 1, true) ~= nil)
  check("Kontakte erhalten", string.find(read_file("data/contacts.cfg") or "", "Kasi", 1, true) ~= nil)
  check("Kontakt-Tags erhalten", string.find(read_file("data/contacts.cfg") or "", "Spieler", 1, true) ~= nil)
  check("Kontakt-ShadowNet-ID erhalten", string.find(read_file("data/contacts.cfg") or "", "sn-15", 1, true) ~= nil)
  check("Chatdaten erhalten", string.find(read_file("data/chat_history.cfg") or "", "Hallo", 1, true) ~= nil)
  check("Notizen erhalten", read_file("data/notes/user_note.txt") == "Notiz bleibt erhalten")
  check("Logs erhalten", read_file("data/logs/system.log") == "Log bleibt erhalten")
  check("ShadowNet-Daten erhalten", read_file("data/shadownet/future.cfg") == "ShadowNet bleibt erhalten")
  check("ShadowNet-Profile erhalten", string.find(read_file("data/shadownet/profiles.cfg") or "", "SN-1001", 1, true) ~= nil)
  check("ShadowNet-Firmen erhalten", string.find(read_file("data/shadownet/companies.cfg") or "", "ShadowCorp", 1, true) ~= nil)
  check("ShadowNet-Fraktionen erhalten", string.find(read_file("data/shadownet/factions.cfg") or "", "Basis", 1, true) ~= nil)
  check("ShadowNet-Nachrichten erhalten", string.find(read_file("data/shadownet/messages.cfg") or "", "Bleibt lokal erhalten", 1, true) ~= nil)
  check("Statistik-Daten erhalten", read_file("data/statistics/local.cfg") == "Statistik bleibt erhalten")
  local statistics_cfg = read_file("data/statistics.cfg") or ""
  check("Statistik-Zeitbasis migriert", string.find(statistics_cfg, 'time_basis = "shadowos"', 1, true) ~= nil)
  check("Statistik-Updatezeit geschrieben", string.find(statistics_cfg, "last_update", 1, true) ~= nil)
  check("Statistik ohne Host-Datum", string.find(statistics_cfg, "2026-", 1, true) == nil)
  check("Changelog-Daten erhalten", read_file("data/changelog/local.cfg") == "Changelog bleibt erhalten")
  local changelog_cfg = read_file("data/changelog.cfg") or ""
  check("Changelog-Version migriert", string.find(changelog_cfg, 'current_version = "0.1.1"', 1, true) ~= nil)
  check("Changelog-Updatehistorie geschrieben", string.find(changelog_cfg, 'source = "', 1, true) ~= nil and string.find(changelog_cfg, "Installer", 1, true) ~= nil)
  check("Changelog-alte Daten erhalten", string.find(changelog_cfg, "alter Eintrag bleibt", 1, true) ~= nil)
  check("Changelog-Entwicklernotizen erhalten", string.find(changelog_cfg, "intern bleibt", 1, true) ~= nil)
end

local function run()
  local installer_path = find_installer()
  check("Installer vorhanden", installer_path ~= nil)

  prepare_existing_installation()
  local backups_before = list_count("data/backups")
  local snapshots_before = list_count("data/snapshots")

  run_installer(installer_path, "update")
  check("Kernel aktualisiert", string.find(read_file("system/kernel.lua") or "", "local kernel", 1, true) ~= nil)
  check("Manifest geschrieben", fs.exists("data/update_manifest.cfg"))
  check("Backup vor Update erstellt", list_count("data/backups") > backups_before)
  check("Snapshot vor Update erstellt", list_count("data/snapshots") > snapshots_before)
  assert_user_data_preserved()

  write_file("apps/terminal.lua", "-- repaired target broken\n")
  if fs.exists("system/logger.lua") then
    fs.delete("system/logger.lua")
  end
  local backups_after_update = list_count("data/backups")
  local snapshots_after_update = list_count("data/snapshots")
  run_installer(installer_path, "repair")
  check("Beschädigte App repariert", string.find(read_file("apps/terminal.lua") or "", "function terminal.create", 1, true) ~= nil)
  check("Fehlende Datei wiederhergestellt", fs.exists("system/logger.lua"))
  check("Backup vor Reparatur erstellt", list_count("data/backups") > backups_after_update)
  check("Snapshot vor Reparatur erstellt", list_count("data/snapshots") > snapshots_after_update)
  assert_user_data_preserved()

  restore()
  print("INSTALLER_UPDATE_REPAIR_OK")
  original_shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("INSTALLER_UPDATE_REPAIR_FAIL")
  print(tostring(err))
  original_shutdown()
end
