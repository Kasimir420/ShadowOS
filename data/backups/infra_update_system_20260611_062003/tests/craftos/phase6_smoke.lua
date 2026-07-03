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
local layout_path = fs.combine(root, "data/monitor_layout.cfg")
local original_layout = read_file(layout_path)
write_file(layout_path, [[{
  roles = {
    terminal = "desktop",
  },
}
]])

local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Performance Manager vorhanden", osys.performance ~= nil)
check("Monitor Manager vorhanden", osys.monitors ~= nil)
check("Performance API vorhanden", type(shadow.getPerformanceStats) == "function")
check("Monitor API vorhanden", type(shadow.listMonitors) == "function")

local monitors = shadow.listMonitors()
check("Display-Liste vorhanden", type(monitors) == "table" and #monitors >= 1)
check("Terminal-Display vorhanden", monitors[1].id == "terminal")
check("Terminal als Desktop", monitors[1].role == "desktop")

local ok_assign, assign_err = shadow.assignMonitor("terminal", "desktop")
check("Monitor-Rolle speicherbar", ok_assign and not assign_err)
local layout = shadow.getMonitorLayout()
check("Monitor-Layout lesbar", layout.roles.terminal == "desktop")
check("Monitor-Refresh moeglich", type(shadow.refreshMonitors()) == "table")

local stats_before = shadow.getPerformanceStats()
check("Performance Stats lesbar", type(stats_before.uptime) == "number")
osys:draw()
local stats_after_draw = shadow.getPerformanceStats()
check("Performance Draw zaehlt", stats_after_draw.draw_count == stats_before.draw_count + 1)
check("Draw-Dauer gespeichert", type(stats_after_draw.last_draw_duration) == "number")

local events_before = stats_after_draw.event_count
check("Resize-Event behandelbar", osys:handle_event({ "term_resize" }))
local stats_after_event = shadow.getPerformanceStats()
check("Performance Event zaehlt", stats_after_event.event_count == events_before + 1)
check("Letztes Event gespeichert", stats_after_event.last_event == "term_resize")

local terminal_window = osys:launch_app("terminal")
check("Terminal startet fuer Resize-Test", terminal_window ~= nil)
terminal_window.x = 999
terminal_window.y = 999
terminal_window.w = 200
terminal_window.h = 100
osys.window_manager:handle_resize()
local screen_w, screen_h = term.getSize()
check("Fensterbreite angepasst", terminal_window.w <= screen_w)
check("Fensterhoehe angepasst", terminal_window.h <= math.max(3, screen_h - 1))
check("Fenster-X angepasst", terminal_window.x <= screen_w)
check("Fenster-Y angepasst", terminal_window.y <= screen_h)

local status = shadow.getDeveloperStatus()
check("Developer Performance sichtbar", type(status.performance) == "table")
check("Developer Monitore sichtbar", type(status.monitors) == "table" and #status.monitors >= 1)

local dev_window = osys:launch_app("devtools")
check("Dev Tools starten", dev_window ~= nil)
check("Dev Tools Monitor-Tab", dev_window.app:handle_event({ "key", keys.m }))

local ok_draw = pcall(function()
  osys:draw()
end)
check("Phase-6-UI renderbar", ok_draw)

if original_layout then
  write_file(layout_path, original_layout)
else
  fs.delete(layout_path)
end

print("PHASE6_SMOKE_OK")
os.shutdown()
