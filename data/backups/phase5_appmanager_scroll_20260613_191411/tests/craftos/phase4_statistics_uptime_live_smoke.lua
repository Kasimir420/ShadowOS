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
  local left = fake_monitor(48, 18)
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

local function run()
  local root = find_root()
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(monitor_layout_path)

  local osys = boot(root)
  local win = osys:launch_app("statistics")
  check("Statistics-App startet", win ~= nil and win.app ~= nil)
  local rect = {
    x = 2,
    y = 2,
    w = 52,
    h = 16,
  }
  win.app:render(rect)
  check("Uptime-Zeile initial sichtbar", win.app.last_lines[15] ~= nil)
  local initial_line = win.app.last_lines[15]
  local initial_draw_count = osys.redraw:stats().draw_count
  local start_updates = win.app.uptime_updates or 0

  for _ = 1, 60 do
    local expected_timer = win.app.uptime_timer
    local deadline = os.startTimer(3)
    local delivered = false
    while not delivered do
      local event = { os.pullEvent("timer") }
      if event[2] == expected_timer then
        osys:handle_event(event)
        delivered = true
      elseif event[2] == deadline then
        check("Uptime-Timer liefert Tick", false)
      else
        osys:handle_event(event)
      end
    end
  end

  check("Uptime-Timer 60 Sekunden aktiv", (win.app.uptime_updates or 0) >= start_updates + 50)
  check("Uptime-Zeile hat sich geaendert", win.app.last_lines[15] ~= initial_line)
  check("Uptime ohne Kernel-Full-Redraw", osys.redraw:stats().draw_count == initial_draw_count)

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
  local monitor_win = monitor_os:launch_app("statistics")
  check("Statistics auf Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  monitor_win.app:render(rect)
  local monitor_timer = monitor_win.app.uptime_timer
  local monitor_updates = monitor_win.app.uptime_updates or 0
  check("Monitor-Uptime-Timer aktualisiert", monitor_win.app:handle_event({ "timer", monitor_timer }, rect) == false and (monitor_win.app.uptime_updates or 0) > monitor_updates)

  restore()
  print("PHASE4_STATISTICS_UPTIME_LIVE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE4_STATISTICS_UPTIME_LIVE_FAIL")
  print(tostring(err))
  os.shutdown()
end
