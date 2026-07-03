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
local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Kernel geladen", osys.name == "ShadowOS")
check("Version gesetzt", osys.version == "0.1.1")
check("Logger vorhanden", osys.logger ~= nil)
check("Settings vorhanden", osys.settings ~= nil)
check("Message Bus vorhanden", osys.bus ~= nil)
check("Process Manager vorhanden", osys.process_manager ~= nil)
check("Window Manager vorhanden", osys.window_manager ~= nil)
check("Desktop vorhanden", osys.desktop ~= nil)
check("Shadow API global", shadow ~= nil)

local apps = osys:list_apps()
check("App-Registry enthaelt MVP-Apps", #apps >= 4)

local seen = {}
for _, app in ipairs(apps) do
  seen[app.id] = true
end
check("Terminal registriert", seen.terminal)
check("Dateimanager registriert", seen.files)
check("Einstellungen registriert", seen.settings)
check("Chat registriert", seen.chat)

local terminal_window = osys:launch_app("terminal")
local files_window = osys:launch_app("files")
local settings_window = osys:launch_app("settings")
local chat_window = osys:launch_app("chat")

check("Terminal startet", terminal_window ~= nil)
check("Dateimanager startet", files_window ~= nil)
check("Einstellungen starten", settings_window ~= nil)
check("Chat startet", chat_window ~= nil)
check("Prozesse angelegt", #osys.process_manager:list() >= 4)

shadow.setSetting("phase1_smoke", "ok")
check("Settings schreiben/lesen", shadow.getSetting("phase1_smoke") == "ok")

local bus_count = 0
osys.bus:subscribe("phase1_test", "phase1:event", function(payload)
  if payload and payload.ok then
    bus_count = bus_count + 1
  end
end)
osys.bus:broadcast("phase1:event", {
  ok = true,
})
check("Message Bus broadcast", bus_count == 1)

osys.logger:boot("Phase-1-Smoke-Test Boot-Log.")
osys.logger:info("Phase-1-Smoke-Test System-Log.")
osys.logger:app("Phase-1-Smoke-Test App-Log.")
check("Boot-Log vorhanden", fs.exists(osys:path("data/logs/boot.log")))
check("System-Log vorhanden", fs.exists(osys:path("data/logs/system.log")))
check("App-Log vorhanden", fs.exists(osys:path("data/logs/apps.log")))

local ok, draw_err = pcall(function()
  osys:draw()
end)
check("Desktop und Fenster rendern", ok)
if not ok then
  print(draw_err)
end

print("PHASE1_SMOKE_OK")
os.shutdown()
