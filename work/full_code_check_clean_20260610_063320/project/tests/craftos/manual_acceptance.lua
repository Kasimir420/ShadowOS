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

local function trim_right(text)
  local trimmed = tostring(text or ""):gsub("%s+$", "")
  return trimmed
end

local function check(name, condition)
  if not condition then
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local root = find_root()
local report = {
  "# ShadowOS Manueller Abnahmetest",
  "",
  "Ausgefuehrt in CraftOS-PC im Testmodus.",
  "",
}

local function add(line)
  table.insert(report, line or "")
end

local native = term.current()
local width, height = term.getSize()
local screen = window.create(native, 1, 1, width, height, false)

local function snapshot(title, draw_fn)
  term.redirect(screen)
  term.setCursorBlink(false)
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.white)
  term.clear()
  term.setCursorPos(1, 1)
  local ok, err = pcall(draw_fn)
  local lines = {}
  for y = 1, height do
    local text = ""
    if screen.getLine then
      text = select(1, screen.getLine(y)) or ""
    end
    table.insert(lines, trim_right(text))
  end
  term.redirect(native)

  add("## " .. title)
  add("")
  add(ok and "Status: OK" or ("Status: FEHLER - " .. tostring(err)))
  add("")
  add("```text")
  for y = 1, height do
    add(lines[y])
  end
  add("```")
  add("")

  if not ok then
    error("FEHLER: Snapshot " .. title .. ": " .. tostring(err), 0)
  end
end

local function run_acceptance()
local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Bootsequenz abgeschlossen", osys.name == "ShadowOS" and osys.desktop ~= nil)

add("## 1. Bootscreen / Bootsequenz")
add("")
add("Status: OK")
add("")
add("Hinweis: ShadowOS besitzt aktuell keinen separaten animierten Splash-Screen. Die Bootsequenz startet den Kernel direkt und zeigt danach den Desktop.")
add("")
add("```text")
add("ShadowOS Boot startet.")
add("Kernel geladen: " .. tostring(osys.name))
add("Version: " .. tostring(osys.version))
add("Desktop bereit: " .. tostring(osys.desktop ~= nil))
add("```")
add("")

snapshot("2. Desktop", function()
  osys:draw()
end)
check("Desktop renderbar", true)

snapshot("3. Startmenue", function()
  osys.desktop.start_open = true
  osys:draw()
end)
check("Startmenue renderbar", true)

local terminal_window = osys:launch_app("terminal")
check("Terminal geoeffnet", terminal_window ~= nil)
snapshot("4. Terminal geoeffnet", function()
  osys.desktop.start_open = false
  osys:draw()
end)

local settings_window = osys:launch_app("settings")
check("Settings geoeffnet", settings_window ~= nil)
snapshot("5. Settings geoeffnet", function()
  osys:draw()
end)

local files_window = osys:launch_app("files")
check("Datei-Manager geoeffnet", files_window ~= nil)
snapshot("6. Datei-Manager geoeffnet", function()
  osys:draw()
end)

local chat_window = osys:launch_app("chat")
check("Chat-App geoeffnet", chat_window ~= nil)
snapshot("7. Chat-App geoeffnet", function()
  osys:draw()
end)

check("Terminal minimierbar", osys.window_manager:minimize(terminal_window.id))
check("Settings schliessbar", osys.window_manager:close(settings_window.id))
snapshot("8. Fenster minimiert und geschlossen", function()
  osys:draw()
end)

osys:request_reboot()
check("Neustart angefordert", osys.running == false)
local rebooted = kernel.boot({
  root = root,
  test_mode = true,
})
check("Neustart-Boot erfolgreich", rebooted.name == "ShadowOS" and rebooted.desktop ~= nil)
snapshot("9. Neustart getestet", function()
  rebooted:draw()
end)

local boot_log = rebooted:path("data/logs/boot.log")
local system_log = rebooted:path("data/logs/system.log")
local app_log = rebooted:path("data/logs/apps.log")
local error_log = rebooted:path("data/logs/errors.log")
local crashes = shadow.listCrashReports()

check("Boot-Log vorhanden", fs.exists(boot_log))
check("System-Log vorhanden", fs.exists(system_log))
check("App-Log vorhanden", fs.exists(app_log))
check("Error-Log vorhanden", fs.exists(error_log))
check("Crash Reports leer", #crashes == 0)

add("## 10. Logs und Crash Reports")
add("")
add("Status: OK")
add("")
add("```text")
add("boot.log: " .. tostring(fs.exists(boot_log)))
add("system.log: " .. tostring(fs.exists(system_log)))
add("apps.log: " .. tostring(fs.exists(app_log)))
add("errors.log: " .. tostring(fs.exists(error_log)))
add("Crash Reports: " .. tostring(#crashes))
add("```")
add("")

local report_path = fs.combine(root, "tests/reports/manual_acceptance_report.md")
local handle = fs.open(report_path, "w")
if not handle then
  error("FEHLER: Report konnte nicht geschrieben werden.", 0)
end
handle.write(table.concat(report, "\n"))
handle.close()

print("MANUAL_ACCEPTANCE_OK")
print("REPORT=" .. report_path)
os.shutdown()
end

local ok, err = xpcall(run_acceptance, debug.traceback)
if not ok then
  term.redirect(native)
  add("## Fehler")
  add("")
  add("```text")
  add(tostring(err))
  add("```")
  add("")

  local report_path = fs.combine(root, "tests/reports/manual_acceptance_report.md")
  local handle = fs.open(report_path, "w")
  if handle then
    handle.write(table.concat(report, "\n"))
    handle.close()
  end

  print("MANUAL_ACCEPTANCE_FAIL")
  print(tostring(err))
  print("REPORT=" .. report_path)
  os.shutdown()
end
