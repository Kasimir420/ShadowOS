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

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir ~= "." and dir ~= "" and not fs.exists(dir) then
    fs.makeDir(dir)
  end
  local handle = fs.open(path, "w")
  if handle then
    handle.write(content or "")
    handle.close()
  end
end

local root = find_root()
local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Sound Manager vorhanden", osys.sounds ~= nil)
check("Trash Manager vorhanden", osys.trash ~= nil)
check("Systeminfo API vorhanden", type(shadow.getSystemInfo) == "function")
check("Exit API vorhanden", type(shadow.exitShadowOS) == "function")
check("Trash API vorhanden", type(shadow.moveToTrash) == "function")

check("Bootdauer Setting vorhanden", tonumber(shadow.getSetting("boot_animation_duration")) ~= nil)
check("Boot-Sound Setting vorhanden", shadow.getSetting("boot_sound") ~= nil)
check("Shutdown-Sound Setting vorhanden", shadow.getSetting("shutdown_sound") ~= nil)
check("Update-Kanal Setting vorhanden", shadow.getSetting("update_channel") ~= nil)

local old_channel = shadow.getSetting("update_channel")
shadow.setSetting("update_channel", "beta")
check("Update-Kanal speicherbar", shadow.getSystemInfo().update_channel == "beta")
shadow.setSetting("update_channel", old_channel)

local calculator = osys:launch_app("calculator")
check("Rechner startet", calculator ~= nil)
for _, char in ipairs({ "1", "+", "2", "*", "3" }) do
  calculator.app:handle_event({ "char", char })
end
calculator.app:handle_event({ "key", keys.enter })
check("Rechner berechnet sicher", calculator.app.result == "7")

local games = osys:launch_app("games")
check("Spiele-App startet", games ~= nil)

local notes = osys:launch_app("notes")
check("Notizen-App startet", notes ~= nil)
check("Neue Notiz moeglich", notes.app:handle_event({ "key", keys.n }))
for _, char in ipairs({ "H", "a", "l", "l", "o" }) do
  notes.app:handle_event({ "char", char })
end
check("Notiz speicherbar", notes.app:handle_event({ "key", keys.f1 }))
check("Notiz-Datei angelegt", #notes.app:list_notes() >= 1)

local trash_test_rel = "data/trash_feature_round.txt"
local trash_test_full = osys:path(trash_test_rel)
write_file(trash_test_full, "papierkorb")
local moved, move_err = shadow.moveToTrash(trash_test_rel)
check("Datei in Papierkorb verschiebbar", moved and not move_err and not fs.exists(trash_test_full))
local trash_items = shadow.listTrash()
check("Papierkorb listet Datei", #trash_items >= 1)
local restored, restore_err = shadow.restoreTrash(trash_items[1].trash_path)
check("Papierkorb restore moeglich", restored and not restore_err and fs.exists(trash_test_full))
shadow.moveToTrash(trash_test_rel)
check("Papierkorb leerbar", shadow.emptyTrash())

local info = shadow.getSystemInfo()
check("Systeminfo Version", info.version == "0.1.1")
check("Systeminfo Prozesse", type(info.processes) == "table")
check("Systeminfo Fenster", type(info.windows) == "table")
check("Systeminfo Speakerstatus", type(info.speaker_found) == "boolean")
check("Systeminfo Monitorstatus", type(info.monitor_found) == "boolean")

local before_windows = #osys.window_manager:list()
check("Fenster fuer Exit vorhanden", before_windows > 0)
osys.running = true
osys:request_exit_shell()
check("ShadowOS verlassen stoppt Loop", osys.running == false)
check("ShadowOS verlassen schliesst Fenster", #osys.window_manager:list() == 0)

if fs.exists(osys:path("data/notes")) then
  for _, name in ipairs(fs.list(osys:path("data/notes"))) do
    if string.sub(name, -4) == ".txt" then
      fs.delete(fs.combine(osys:path("data/notes"), name))
    end
  end
end

print("FEATURE_ROUND_SMOKE_OK")
os.shutdown()
