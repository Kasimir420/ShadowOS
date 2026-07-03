local original_peripheral = peripheral
local original_global_peripheral = _G.peripheral
local native = term.current()

local fake_monitor = {
  x = 1,
  y = 1,
  text_color = colors.white,
  background_color = colors.black,
}

function fake_monitor.getSize()
  return 20, 8
end

function fake_monitor.write(_text)
end

function fake_monitor.blit(_text, _fg, _bg)
end

function fake_monitor.clear()
end

function fake_monitor.clearLine()
end

function fake_monitor.setCursorPos(x, y)
  fake_monitor.x = x
  fake_monitor.y = y
end

function fake_monitor.getCursorPos()
  return fake_monitor.x, fake_monitor.y
end

function fake_monitor.setCursorBlink(_blink)
end

function fake_monitor.isColor()
  return true
end

fake_monitor.isColour = fake_monitor.isColor

function fake_monitor.setTextColor(color)
  fake_monitor.text_color = color
end

fake_monitor.setTextColour = fake_monitor.setTextColor

function fake_monitor.getTextColor()
  return fake_monitor.text_color
end

fake_monitor.getTextColour = fake_monitor.getTextColor

function fake_monitor.setBackgroundColor(color)
  fake_monitor.background_color = color
end

fake_monitor.setBackgroundColour = fake_monitor.setBackgroundColor

function fake_monitor.getBackgroundColor()
  return fake_monitor.background_color
end

fake_monitor.getBackgroundColour = fake_monitor.getBackgroundColor

function fake_monitor.scroll(_lines)
end

function fake_monitor.setTextScale(_scale)
end

local fake_peripheral = {
  getNames = function()
    return { "left", "right", "top" }
  end,
  getType = function(name)
    if name == "left" then
      return "monitor"
    elseif name == "right" then
      return "printer"
    elseif name == "top" then
      return "speaker"
    end
    return nil
  end,
  wrap = function(name)
    if name == "left" then
      return fake_monitor
    end
    return {}
  end,
}
peripheral = fake_peripheral
_G.peripheral = fake_peripheral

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
    peripheral = original_peripheral
    _G.peripheral = original_global_peripheral
    term.redirect(native)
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

local function run()
local root = find_root()
local layout_path = fs.combine(root, "data/monitor_layout.cfg")
local original_layout = read_file(layout_path)

local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Peripheral Manager vorhanden", osys.peripherals ~= nil)

local devices = shadow.listPeripherals()
check("Peripherals automatisch erkannt", #devices == 3)

local printers = shadow.listPrinters()
check("Drucker automatisch erkannt", #printers == 1 and printers[1].id == "right")

local monitors = shadow.listMonitors()
local seen_monitor = false
for _, monitor in ipairs(monitors) do
  if monitor.id == "left" and monitor.width == 20 and monitor.height == 8 then
    seen_monitor = true
  end
end
check("Monitor automatisch erkannt", seen_monitor)

local settings_window = osys:launch_app("settings")
check("Settings startet", settings_window ~= nil)

local function find_main_row(id)
  for _, row in ipairs(settings_window.app:main_rows()) do
    if row.id == id then
      return row
    end
  end
  return nil
end

check("Settings oeffnet Geraeteansicht", settings_window.app:activate(find_main_row("peripherals")))
check("Geraeteansicht aktiv", settings_window.app.view == "devices")

local rows = settings_window.app:device_rows()
local monitor_row = nil
for index, row in ipairs(rows) do
  if row.id == "monitor" and row.monitor_id == "left" then
    monitor_row = index
    break
  end
end
check("Monitor in Settings sichtbar", monitor_row ~= nil)

check("Monitorrolle per Settings klickbar", settings_window.app:activate(rows[monitor_row]))
local role = shadow.getMonitorLayout().roles.left
check("Monitorrolle gespeichert", role ~= nil and role ~= "unassigned")

local refreshed = shadow.refreshPeripherals()
check("Peripheral Refresh moeglich", type(refreshed) == "table" and #refreshed == 3)

local ok_draw = pcall(function()
  osys:draw()
end)
check("Settings Peripheral UI renderbar", ok_draw)

if original_layout then
  write_file(layout_path, original_layout)
else
  fs.delete(layout_path)
end

peripheral = original_peripheral
_G.peripheral = original_global_peripheral
term.redirect(native)
print("PERIPHERAL_SETTINGS_SMOKE_OK")
os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  print("PERIPHERAL_SETTINGS_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
