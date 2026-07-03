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

local function restore()
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  for path, entry in pairs(cleanup_files) do
    if entry.exists then
      local dir = fs.getDir(path)
      if dir and dir ~= "" and dir ~= "." and not fs.exists(dir) then
        fs.makeDir(dir)
      end
      local handle = fs.open(path, "w")
      if handle then
        handle.write(entry.content or "")
        handle.close()
      end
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

local function app_index(apps, id)
  for index, app in ipairs(apps or {}) do
    if app.id == id then
      return index
    end
  end
  return nil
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
  local left = fake_monitor(50, 18)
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

local function assert_scroll_reaches_end(osys, label, touch_side)
  local win = osys:launch_app("appmanager")
  check(label .. " App-Manager startet", win ~= nil and win.app ~= nil)
  local rect = osys.window_manager:content_rect(win)
  win.app.query = ""
  win.app.category = "all"
  win.app.selected = 1
  win.app.scroll = 0

  local apps = win.app:apps()
  local max_rows = win.app:visible_rows(rect)
  check(label .. " App-Liste laenger als Fenster", #apps > max_rows)
  check(label .. " Changelog vorhanden", app_index(apps, "changelog") ~= nil)
  check(label .. " Statistics vorhanden", app_index(apps, "statistics") ~= nil)

  check(label .. " erste App erreichbar", win.app:first_visible(max_rows) == 1)
  check(label .. " Mausrad scrollt runter", win.app:handle_event({ "mouse_scroll", 1 }, rect) == true and win.app.scroll > 0)
  check(label .. " Mausrad scrollt hoch", win.app:handle_event({ "mouse_scroll", -1 }, rect) == true and win.app.scroll == 0)

  check(label .. " Ende-Taste erreicht Listenende", win.app:handle_event({ "key", keys["end"] }, rect) == true and win.app.scroll == win.app:max_scroll(rect))
  local first_at_end = win.app:first_visible(max_rows)
  local last_visible_y = rect.y + (#apps - first_at_end + 1) + 2
  local last_app = win.app:row_at(last_visible_y, rect)
  check(label .. " letzte App sichtbar", last_app ~= nil and last_app.id == apps[#apps].id)

  win.app.scroll = 0
  win.app.selected = 1
  local guard = 0
  while win.app.scroll < win.app:max_scroll(rect) and guard < 40 do
    win.app:handle_event({ "mouse_click", 1, rect.x + rect.w - 1, rect.y + rect.h - 2 }, rect)
    guard = guard + 1
  end
  check(label .. " Touch-Scrollzone erreicht Listenende", win.app.scroll == win.app:max_scroll(rect))

  if touch_side then
    win.app.scroll = 0
    win.app.selected = 1
    check(label .. " monitor_touch scrollt", osys:handle_event({ "monitor_touch", touch_side, rect.x + rect.w - 1, rect.y + rect.h - 2 }) == true and win.app.scroll > 0)
  end

  for _, id in ipairs({ "changelog", "statistics" }) do
    local index = app_index(apps, id)
    win.app.selected = index
    win.app:ensure_selected_visible(max_rows)
    local first = win.app:first_visible(max_rows)
    check(label .. " " .. id .. " sichtbar nach Auswahl", index >= first and index <= first + max_rows - 1)
  end
end

local function run()
  local root = find_root()
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(monitor_layout_path)
  local osys = boot(root)
  assert_scroll_reaches_end(osys, "Computer")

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
  assert_scroll_reaches_end(monitor_os, "Monitor", "left")

  restore()
  print("PHASE5_APPMANAGER_SCROLL_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE5_APPMANAGER_SCROLL_FAIL")
  print(tostring(err))
  os.shutdown()
end
