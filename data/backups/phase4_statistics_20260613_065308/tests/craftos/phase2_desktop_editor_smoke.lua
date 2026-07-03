local original_peripheral = peripheral
local original_global_peripheral = _G.peripheral
local native = term.current()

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
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not fs.exists(dir) then
    fs.makeDir(dir)
  end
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

local function icon_by_id(icons, id)
  for _, icon in ipairs(icons or {}) do
    if icon.id == id then
      return icon
    end
  end
  return nil
end

local function unique_positions(icons)
  local seen = {}
  for _, icon in ipairs(icons or {}) do
    local key = tostring(icon.x) .. ":" .. tostring(icon.y)
    if seen[key] then
      return false
    end
    seen[key] = true
  end
  return true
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
  local left = fake_monitor(42, 16)
  local right = fake_monitor(36, 14)
  return {
    getNames = function()
      return { "left", "right" }
    end,
    getType = function(name)
      if name == "left" or name == "right" then
        return "monitor"
      end
      return nil
    end,
    wrap = function(name)
      if name == "left" then
        return left
      elseif name == "right" then
        return right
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
  local settings_path = fs.combine(root, "data/settings.cfg")
  local icons_path = fs.combine(root, "data/desktop_icons.cfg")
  local saved_layout_path = fs.combine(root, "data/desktop_layout.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  local original_settings = read_file(settings_path)
  local original_icons = read_file(icons_path)
  local original_saved_layout = read_file(saved_layout_path)
  local original_monitor_layout = read_file(monitor_layout_path)

  write_file(monitor_layout_path, [[{
  roles = {
    terminal = "desktop",
  },
}
]])

  local osys = boot(root)
  check("Desktop-Icons vorhanden", osys.desktop_icons ~= nil and #shadow.listDesktopIcons() > 0)
  local first = shadow.listDesktopIcons()[1]
  check("Erstes Icon vorhanden", first ~= nil)
  local first_x = first.x
  local first_y = first.y

  shadow.setSetting("desktop_auto_arrange", false)
  shadow.setSetting("desktop_edit_mode", true)
  check("Computer-Icon aufnehmen", osys:handle_event({ "mouse_click", 1, first.x, first.y }))
  check("Computer-Icon ziehen", osys:handle_event({ "mouse_drag", 1, 20, 10 }))
  osys:handle_event({ "mouse_up", 1, 20, 10 })
  local moved = icon_by_id(shadow.listDesktopIcons(), first.id)
  check("Computer-Icon frei verschoben", moved and moved.x ~= first_x and moved.y ~= first_y)
  check("Positionen speichern", shadow.saveDesktopLayout())
  check("Layout-Datei angelegt", fs.exists(saved_layout_path))
  local saved_x = moved.x
  local saved_y = moved.y

  check("Icon erneut verschieben", shadow.moveDesktopIcon(first.id, 3, 6))
  check("Layout laden", shadow.loadDesktopLayout())
  local loaded = icon_by_id(shadow.listDesktopIcons(), first.id)
  check("Layout-Position wiederhergestellt", loaded and loaded.x == saved_x and loaded.y == saved_y)
  osys = boot(root)
  local reboot_loaded = icon_by_id(shadow.listDesktopIcons(), first.id)
  check("Layout ueber Neustart geladen", reboot_loaded and reboot_loaded.x == saved_x and reboot_loaded.y == saved_y)

  local settings_window = osys:launch_app("settings")
  check("Settings startet", settings_window ~= nil)
  settings_window.app:set_view("desktop", "Test")
  local function desktop_row(id)
    for _, row in ipairs(settings_window.app:desktop_rows()) do
      if row.id == id then
        return row
      end
    end
    return nil
  end
  check("Desktop-Einstellungen Bearbeitungsmodus vorhanden", desktop_row("desktop_edit") ~= nil)
  check("Layout speichern vorhanden", desktop_row("desktop_save") ~= nil)
  check("Layout laden vorhanden", desktop_row("desktop_load") ~= nil)
  check("Reset braucht erste Bestaetigung", settings_window.app:activate(desktop_row("desktop_reset")))
  local after_first_reset = icon_by_id(shadow.listDesktopIcons(), first.id)
  check("Reset nach erster Bestaetigung noch nicht ausgefuehrt", after_first_reset and after_first_reset.x == loaded.x and after_first_reset.y == loaded.y)
  check("Reset zweite Bestaetigung", settings_window.app:activate(desktop_row("desktop_reset")))
  local reset_icon = icon_by_id(shadow.listDesktopIcons(), first.id)
  check("Desktop zurueckgesetzt", reset_icon and reset_icon.x == 2 and reset_icon.y == 5)

  shadow.setSetting("desktop_auto_arrange", true)
  shadow.setSetting("desktop_icon_spacing", 8)
  check("Auto-Sortierung klein", shadow.arrangeDesktopIcons())
  local small_icons = shadow.listDesktopIcons()
  local small_first = small_icons[1]
  local small_second = small_icons[2]
  local small_gap = small_second and small_first and (small_second.y - small_first.y) or 0
  check("Auto-Sortierung eindeutige Positionen", unique_positions(shadow.listDesktopIcons()))
  shadow.setSetting("desktop_icon_spacing", 16)
  check("Auto-Sortierung gross", shadow.arrangeDesktopIcons())
  local large_icons = shadow.listDesktopIcons()
  local large_first = large_icons[1]
  local large_second = large_icons[2]
  local large_gap = large_second and large_first and (large_second.y - large_first.y) or 0
  check("Icon-Abstand sichtbar angewendet", large_gap > small_gap)
  check("Icon-Abstand gross gespeichert", shadow.getSetting("desktop_icon_spacing") == 16)

  check("Auto-Sortierung ueber Neustart geladen", boot(root).desktop_icons:at(2, 5) ~= nil)

  peripheral = fake_peripheral()
  _G.peripheral = peripheral
  term.redirect(native)
  write_file(monitor_layout_path, [[{
  roles = {
    terminal = "unassigned",
    left = "desktop",
    right = "desktop",
  },
}
]])
  local monitor_os = boot(root)
  check("Mehrfachmonitor aktiv", #monitor_os.display:current().ids >= 2)
  shadow.setSetting("desktop_auto_arrange", false)
  shadow.setSetting("desktop_edit_mode", true)
  local monitor_icon = shadow.listDesktopIcons()[1]
  local monitor_old_x = monitor_icon.x
  local monitor_old_y = monitor_icon.y
  check("Monitor-Icon aufnehmen", monitor_os:handle_event({ "monitor_touch", "left", monitor_icon.x, monitor_icon.y }))
  check("Monitor-Icon per Touch verschieben", monitor_os:handle_event({ "monitor_touch", "left", 18, 9 }))
  local monitor_moved = icon_by_id(shadow.listDesktopIcons(), monitor_icon.id)
  check("Monitor-Iconposition gespeichert", monitor_moved and monitor_moved.x ~= monitor_old_x and monitor_moved.y ~= monitor_old_y)

  term.redirect(native)
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  if original_settings then
    write_file(settings_path, original_settings)
  end
  if original_icons then
    write_file(icons_path, original_icons)
  end
  if original_saved_layout then
    write_file(saved_layout_path, original_saved_layout)
  elseif fs.exists(saved_layout_path) then
    fs.delete(saved_layout_path)
  end
  if original_monitor_layout then
    write_file(monitor_layout_path, original_monitor_layout)
  end

  print("PHASE2_DESKTOP_EDITOR_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  print("PHASE2_DESKTOP_EDITOR_FAIL")
  print(tostring(err))
  os.shutdown()
end
