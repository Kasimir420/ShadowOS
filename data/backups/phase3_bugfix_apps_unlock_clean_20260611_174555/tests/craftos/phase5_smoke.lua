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

local function names(list)
  local result = {}
  for _, item in ipairs(list) do
    result[item.name] = true
  end
  return result
end

local root = find_root()
local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Crash Reporter vorhanden", osys.crashes ~= nil)
check("Backup Manager vorhanden", osys.backups ~= nil)
check("Recovery Manager vorhanden", osys.recovery ~= nil)
check("Developer Tools vorhanden", osys.developer ~= nil)

local backups_before = names(shadow.listBackups())
local crashes_before = names(shadow.listCrashReports())

local crash_path = shadow.createCrashReport({
  module = "phase5_smoke",
  app = "test",
  error = "simulierter Fehler",
  stacktrace = "phase5 stacktrace",
})
check("Crash Report erstellt", crash_path ~= nil and fs.exists(crash_path))
check("Crash Report gelistet", #shadow.listCrashReports() >= 1)

local marker = osys:path("data/phase5_restore_marker.cfg")
local handle = fs.open(marker, "w")
handle.write("original")
handle.close()
local backup_path = osys.backups:create("backup", "phase5_restore", {
  "data/phase5_restore_marker.cfg",
})
check("Backup erstellt", backup_path ~= nil and fs.exists(backup_path))
handle = fs.open(marker, "w")
handle.write("geaendert")
handle.close()
check("Backup wiederherstellbar", shadow.restoreBackup(backup_path))
handle = fs.open(marker, "r")
local restored = handle.readAll()
handle.close()
check("Restore Inhalt korrekt", restored == "original")
fs.delete(marker)

local snapshot_path = shadow.createSnapshot("phase5_manual")
check("Snapshot erstellt", snapshot_path ~= nil and fs.exists(snapshot_path))

local backup_count_before_package = #shadow.listBackups()
shadow.installPackage("notes_demo")
shadow.removePackage("notes_demo")
check("Kritische Package-Aktion erzeugt Snapshot", #shadow.listBackups() >= backup_count_before_package + 2)
check("Demo-App nach Test entfernt", shadow.getAppMetadata("notes_demo") == nil)

local options = shadow.listRecoveryOptions()
check("Recovery Optionen vorhanden", #options >= 8)
check("Safe Mode aktivierbar", shadow.enterSafeMode("phase5_test"))

local safe_kernel = dofile(fs.combine(root, "system/kernel.lua"))
local safe_os = safe_kernel.boot({
  root = root,
  test_mode = true,
  safe_mode = true,
})
check("Safe Mode Boot", safe_os.safe_mode == true)
local safe_apps = safe_os:list_apps()
local allowed = {}
for _, app in ipairs(safe_apps) do
  allowed[app.id] = true
end
check("Safe Mode enthaelt Terminal", allowed.terminal)
check("Safe Mode enthaelt Dateien", allowed.files)
check("Safe Mode blockiert Chat", not allowed.chat and safe_os:launch_app("chat") == nil)
check("Safe Mode deaktivierbar", shadow.exitSafeMode())
_G.shadow = osys.api

osys:handle_event({ "key", keys.a })
local status = shadow.getDeveloperStatus()
check("Developer Status lesbar", type(status) == "table")
check("Event Monitor zeichnet auf", #shadow.listRecentEvents() >= 1)
local dev_window = osys:launch_app("devtools")
check("Dev Tools App startet", dev_window ~= nil)

local ok_draw = pcall(function()
  osys:draw()
end)
check("Phase-5-UI renderbar", ok_draw)

for _, backup in ipairs(shadow.listBackups()) do
  if not backups_before[backup.name] then
    shadow.deleteBackup(backup.path)
  end
end

for _, crash in ipairs(shadow.listCrashReports()) do
  if not crashes_before[crash.name] then
    shadow.deleteCrashReport(crash.path)
  end
end

if fs.exists(osys:path("data/notes.txt")) then
  fs.delete(osys:path("data/notes.txt"))
end

print("PHASE5_SMOKE_OK")
os.shutdown()
