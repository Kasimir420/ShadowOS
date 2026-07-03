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

local function restore_cleanup_files()
  for path, entry in pairs(cleanup_files) do
    if entry.exists then
      write_file(path, entry.content or "")
    elseif fs.exists(path) then
      fs.delete(path)
    end
  end
end

local function restore()
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  restore_cleanup_files()
end

local function check(name, condition)
  if not condition then
    restore()
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function is_real_timestamp(value)
  return type(value) == "string" and string.match(value, "^%d%d%d%d%-%d%d%-%d%d") ~= nil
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
  local right = fake_monitor(42, 16)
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

local function setting_row(settings_window, id)
  for _, row in ipairs(settings_window.app:main_rows()) do
    if row.id == id then
      return row
    end
  end
  return nil
end

local function run()
  local root = find_root()
  local settings_path = fs.combine(root, "data/settings.cfg")
  local app_state_path = fs.combine(root, "data/app_state.cfg")
  local statistics_path = fs.combine(root, "data/statistics.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(settings_path)
  remember_file(app_state_path)
  remember_file(statistics_path)
  remember_file(monitor_layout_path)

  local osys = boot(root)
  check("Statistics-Manager geladen", osys.statistics ~= nil)
  check("Statistics-API vorhanden", type(shadow.getStatistics) == "function")

  local stats = shadow.getStatistics()
  check("Version vorhanden", tostring(stats.version or "") ~= "")
  check("Apps gezaehlt", tonumber(stats.app_count) and stats.app_count >= 1)
  check("Dateien gezaehlt", tonumber(stats.file_count) and stats.file_count >= 1)
  check("Themes gezaehlt", tonumber(stats.theme_count) and stats.theme_count >= 1)
  check("Wallpaper gezaehlt", tonumber(stats.wallpaper_count) and stats.wallpaper_count >= 1)
  check("Sprachen gezaehlt", stats.language_count == 2)
  check("Boot-Zaehler vorhanden", tonumber(stats.boot_count) and stats.boot_count >= 1)
  check("Installationsdatum nutzt ShadowOS-Zeit", not is_real_timestamp(stats.installed_at) and string.find(tostring(stats.installed_at or ""), "%.") ~= nil)
  check("Letzter Start nutzt ShadowOS-Zeit", not is_real_timestamp(stats.last_boot) and string.find(tostring(stats.last_boot or ""), "%.") ~= nil)
  check("Letztes Update nutzt keine Host-Zeit", not is_real_timestamp(stats.last_update))
  check("Speicherwerte vorhanden", type(stats.storage) == "table" and tostring(stats.storage.free_text or "") ~= "")
  check("Speicherwarnung gelb", shadow.getStorageWarning(81) == "yellow")
  check("Speicherwarnung rot", shadow.getStorageWarning(91) == "red")
  check("Speicherwarnung normal", shadow.getStorageWarning(50) == nil)
  check("Ordneranalyse vorhanden", type(stats.folders) == "table" and #stats.folders >= 1)

  local found_statistics = false
  for _, app in ipairs(shadow.listInstalledApps()) do
    if app.id == "statistics" then
      found_statistics = true
    end
  end
  check("Statistics im App-Manager registriert", found_statistics)

  local win = osys:launch_app("statistics")
  check("Statistics-App startet", win ~= nil and win.app ~= nil)
  check("Statistics-App nutzt stabilen Renderpfad", win.app.skip_window_clear == true)
  check("Statistics-App rendert", pcall(function()
    win.app:render({
      x = 2,
      y = 2,
      w = 52,
      h = 14,
    })
  end))
  check("Statistics-App Touch-Scroll", win.app:handle_event({ "mouse_click", 1, 5, 12 }, {
    x = 2,
    y = 2,
    w = 52,
    h = 14,
  }) == true)
  local cached_lines = win.app.last_lines
  check("Statistics-App cached Renderzeilen", type(cached_lines) == "table" and next(cached_lines) ~= nil)
  local stats_lines = win.app:rows()
  local shadownet_rows = {
    profile = false,
    company = false,
    faction = false,
  }
  for _, row in ipairs(stats_lines) do
    local text = tostring(row.text or "")
    if string.find(text, "ShadowNet%-Profile", 1, false) then
      shadownet_rows.profile = true
    elseif string.find(text, "Firmen", 1, true) then
      shadownet_rows.company = true
    elseif string.find(text, "Fraktionen", 1, true) then
      shadownet_rows.faction = true
    end
  end
  check("Statistics zeigt ShadowNet-Profile", shadownet_rows.profile)
  check("Statistics zeigt Firmen", shadownet_rows.company)
  check("Statistics zeigt Fraktionen", shadownet_rows.faction)
  local all_rows_filled = true
  for index = 1, 14 do
    if cached_lines[index] == nil then
      all_rows_filled = false
    end
  end
  check("Statistics-App fuellt Fensterflaeche", all_rows_filled)
  while not win.app:find_visible_row("uptime") do
    if not win.app:scroll_by(1) then
      break
    end
    win.app:render({
      x = 2,
      y = 2,
      w = 52,
      h = 14,
    })
  end
  check("Statistics-Uptime sichtbar fuer Teil-Update", win.app:find_visible_row("uptime") ~= nil)
  local timer_before = win.app.uptime_updates or 0
  local timer_id = win.app.uptime_timer
  check("Statistics-Uptime-Timer vorhanden", timer_id ~= nil)
  check("Statistics-Uptime aktualisiert ohne Full-Redraw", win.app:handle_event({ "timer", timer_id }, {
    x = 2,
    y = 2,
    w = 52,
    h = 14,
  }) == false and (win.app.uptime_updates or 0) > timer_before)
  check("Statistics-App schliesst", osys.window_manager:close(win.id) == true)
  local reopened = osys:launch_app("statistics")
  check("Statistics-App erneut geoeffnet", reopened ~= nil and reopened.app ~= nil)
  check("Statistics-App nach erneutem Oeffnen deckend", pcall(function()
    reopened.app:render({
      x = 2,
      y = 2,
      w = 52,
      h = 14,
    })
  end) and reopened.app.last_lines[14] ~= nil)

  osys.statistics:record_shutdown("reboot")
  stats = shadow.getStatistics()
  check("Letzter Shutdown nutzt ShadowOS-Zeit", not is_real_timestamp(stats.last_shutdown) and string.find(tostring(stats.last_shutdown or ""), "%.") ~= nil)
  check("Neustart-Zaehler aktualisiert", tonumber(stats.reboot_count) and stats.reboot_count >= 1)

  local settings_win = osys:launch_app("settings")
  check("Settings-App startet", settings_win ~= nil and settings_win.app ~= nil)
  local row = setting_row(settings_win, "taskbar_storage")
  check("Taskleisten-Speicheroption sichtbar", row ~= nil and row.clickable == true)
  local before = shadow.getSetting("taskbar_storage") == true
  check("Taskleisten-Speicheroption schaltbar", settings_win.app:activate(row) == true and shadow.getSetting("taskbar_storage") == (not before))
  shadow.setSetting("taskbar_storage", true)
  check("Taskleisten-Speichertext kompakt", string.sub(osys.statistics:taskbar_text(), 1, 5) == "DISK ")
  check("Taskleiste mit Speicheranzeige rendert", pcall(function()
    osys.desktop:draw_taskbar()
  end))

  local package_content = read_file(fs.combine(root, "dist/shadowos_update.lua")) or read_file("dist/shadowos_update.lua") or ""
  if package_content ~= "" then
    check("Update-Paket enthaelt Statistics-App", string.find(package_content, "apps/statistics.lua", 1, true) ~= nil)
    check("Update-Paket enthaelt Statistics-Manager", string.find(package_content, "system/statistics_manager.lua", 1, true) ~= nil)
  end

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
  check("Mehrfachmonitor fuer Statistics aktiv", #monitor_os.display:current().ids >= 2)
  local monitor_win = monitor_os:launch_app("statistics")
  check("Statistics auf Monitor startet", monitor_win ~= nil)
  check("Monitor-Touch auf Statistics verarbeitet", monitor_os:handle_event({ "monitor_touch", "left", 5, 10 }) == true)

  restore()
  print("PHASE4_STATISTICS_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE4_STATISTICS_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
