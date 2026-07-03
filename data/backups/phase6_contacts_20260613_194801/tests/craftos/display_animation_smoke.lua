local original_peripheral = peripheral
local original_global_peripheral = _G.peripheral
local native = term.current()

local fake_monitor = {
  width = 30,
  height = 12,
  text_color = colors.white,
  background_color = colors.black,
  x = 1,
  y = 1,
}

function fake_monitor.getSize()
  return fake_monitor.width, fake_monitor.height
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
      return fake_monitor
    end
    return nil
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
  local handle = fs.open(path, "w")
  if handle then
    handle.write(content or "")
    handle.close()
  end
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

local function run()
  local root = find_root()
  local layout_path = fs.combine(root, "data/monitor_layout.cfg")
  local original_layout = read_file(layout_path)
  write_file(layout_path, [[{
  roles = {
    terminal = "unassigned",
    left = "desktop",
  },
}
]])

  local kernel = dofile(fs.combine(root, "system/kernel.lua"))
  local osys = kernel.boot({
    root = root,
    test_mode = true,
  })

  check("Display Manager vorhanden", osys.display ~= nil)
  check("Monitor als Display aktiv", osys.display:current().id == "left")
  check("Boot Animation Setting vorhanden", shadow.getSetting("boot_animation") ~= nil)
  check("Shutdown Animation Setting vorhanden", shadow.getSetting("shutdown_animation") ~= nil)
  check("Auto-Redraw Setting vorhanden", tonumber(shadow.getSetting("auto_redraw_interval")) ~= nil)

  osys.redraw.dirty = false
  check("Auto-Tick markiert Redraw", osys:auto_tick() and shadow.getRedrawStats().dirty == true)

  local _, monitor_height = term.getSize()
  check("Monitor-Touch wird verarbeitet", osys:handle_event({ "monitor_touch", "left", 1, monitor_height }))
  check("Startmenue per Monitor-Touch", osys.desktop.start_open == true)
  osys.desktop.start_open = false

  local drag_window = osys.window_manager:open({
    app_id = "drag_test",
    title = "Drag",
    app = {
      render = function()
      end,
    },
    width = 12,
    height = 5,
  })
  check("Fenster fuer Monitor-Drag startet", drag_window ~= nil)
  local old_x = drag_window.x
  local old_y = drag_window.y
  check("Monitor-Drag Start", osys:handle_event({ "monitor_touch", "left", drag_window.x + 2, drag_window.y }))
  check("Monitor-Drag bewegt Fenster", osys:handle_event({ "monitor_touch", "left", math.min(20, drag_window.x + 8), math.min(8, drag_window.y + 3) }))
  check("Fenster auf Monitor verschoben", drag_window.x ~= old_x or drag_window.y ~= old_y)

  local settings_window = osys:launch_app("settings")
  check("Settings startet", settings_window ~= nil)

  local function find_settings_row(id)
    for _, row in ipairs(settings_window.app:main_rows()) do
      if row.id == id then
        return row
      end
    end
    return nil
  end

  local old_boot = shadow.getSetting("boot_animation")
  check("Boot-Animation togglebar", settings_window.app:activate(find_settings_row("boot_animation")))
  check("Boot-Animation geaendert", shadow.getSetting("boot_animation") ~= old_boot)

  local old_shutdown = shadow.getSetting("shutdown_animation")
  check("Shutdown-Animation togglebar", settings_window.app:activate(find_settings_row("shutdown_animation")))
  check("Shutdown-Animation geaendert", shadow.getSetting("shutdown_animation") ~= old_shutdown)

  shadow.setSetting("boot_animation", old_boot)
  shadow.setSetting("shutdown_animation", old_shutdown)

  osys.display:restore()
  if original_layout then
    write_file(layout_path, original_layout)
  else
    fs.delete(layout_path)
  end

  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  print("DISPLAY_ANIMATION_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  print("DISPLAY_ANIMATION_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
