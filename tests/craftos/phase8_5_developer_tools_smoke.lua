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
  local left = fake_monitor(64, 20)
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

local function app_list_contains(app_id)
  for _, app in ipairs(shadow.listInstalledApps()) do
    if app.id == app_id then
      return true
    end
  end
  return false
end

local function find_log_index(app, name)
  local items = app:selectable_items()
  for index, item in ipairs(items) do
    if item.name == name then
      return index
    end
  end
  return 1
end

local function run()
  local root = find_root()
  local settings_path = fs.combine(root, "data/settings.cfg")
  local contacts_path = fs.combine(root, "data/contacts.cfg")
  local companies_path = fs.combine(root, "data/shadownet/companies.cfg")
  local factions_path = fs.combine(root, "data/shadownet/factions.cfg")
  local messages_path = fs.combine(root, "data/shadownet/messages.cfg")
  local log_path = fs.combine(root, "data/logs/devtools_smoke.log")
  local crash_path = fs.combine(root, "data/crashes/crash_devtools_smoke.log")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")

  remember_file(settings_path)
  remember_file(contacts_path)
  remember_file(companies_path)
  remember_file(factions_path)
  remember_file(messages_path)
  remember_file(log_path)
  remember_file(crash_path)
  remember_file(monitor_layout_path)

  write_file(settings_path, [[{
  language = "de",
  ui_scale = "normal",
  username = "dev",
  version = "0.1.1",
  developer_mode = false,
  developer_show_debug = false,
  developer_performance_monitor = true,
  developer_tools_visible = true,
  wallpaper = "data/wallpapers/shadowos.nfp",
  network_autostart = false,
  nickname = "Dev",
  network_status = "offline",
  login_enabled = false,
  password = "",
  hostname = "shadowos-dev",
  theme = "shadow_dark",
  modem_side = "",
  boot_animation = true,
  boot_animation_duration = 1,
  shutdown_animation = true,
  boot_sound = true,
  shutdown_sound = true,
  lock_sound = true,
  unlock_sound = true,
  system_sound_volume = 1,
  auto_redraw_interval = 1,
  update_channel = "stable",
  minecraft_day = 4,
  default_printer = "",
  auto_login = true,
  screensaver_enabled = true,
  screensaver = "logo",
  screensaver_timeout = 0,
  desktop_auto_arrange = true,
  desktop_icon_spacing = 12,
  desktop_edit_mode = false,
  taskbar_storage = false,
}
]])
  write_file(contacts_path, [[{
  ada = {
    id = "ada",
    name = "Ada",
    shadownet_id = "SN-9001",
    shadownet_name = "ada-dev",
  },
}
]])
  write_file(companies_path, [[{
  badco = {
    id = "badco",
    name = "BadCo",
    owner = "missing-owner",
    faction_id = "missing-faction",
    members = {
      {
        contact_id = "missing-member",
        role = "employee",
      },
    },
  },
}
]])
  write_file(factions_path, [[{
  alpha = {
    id = "alpha",
    name = "Alpha",
    founder = "ada",
    companies = {
      "badco",
      "missing-company",
    },
    members = {
      {
        contact_id = "ada",
        rank = "founder",
      },
    },
  },
}
]])
  write_file(messages_path, [[{
  ["msg-bad"] = {
    id = "msg-bad",
    sender = "",
    recipient = "",
    subject = "Diag",
    text = "Fehler provozieren",
    status = "unread",
  },
}
]])
  write_file(log_path, "DevTools Smoke Log\nZeile 2")
  write_file(crash_path, "ShadowOS Crash Report\nZeit: Test\nFehler: DevTools Smoke Crash\n")

  local osys = boot(root)
  check("DevMode initial aus", shadow.getSetting("developer_mode") == false)
  check("Developer Tools im Normalmodus verborgen", app_list_contains("devtools") == false)
  check("Developer Tools im Normalmodus nicht startbar", osys:launch_app("devtools") == nil)
  check("Developer API im Normalmodus gesperrt", next(shadow.getDeveloperOverview()) == nil)

  shadow.setSetting("developer_mode", true)
  shadow.setSetting("developer_show_debug", true)
  shadow.setSetting("developer_performance_monitor", true)
  shadow.setSetting("developer_tools_visible", true)
  check("DevMode einschaltbar", shadow.isDeveloperMode() == true)
  check("Developer Tools im DevMode sichtbar", app_list_contains("devtools") == true)

  local win = osys:launch_app("devtools")
  check("Developer Tools startet", win ~= nil and win.app ~= nil)
  local rect = osys.window_manager:content_rect(win)
  check("Developer Tools rendert", pcall(function()
    win.app:render(rect)
  end))
  check("Systemuebersicht liefert Apps", tonumber(shadow.getDeveloperOverview().app_count) and shadow.getDeveloperOverview().app_count >= 1)

  win.app:set_tab("logs")
  win.app.selected = find_log_index(win.app, "devtools_smoke.log")
  check("Log Viewer findet Testlog", win.app:selectable_items()[win.app.selected].name == "devtools_smoke.log")
  check("Log oeffnen", win.app:open_selected() == true and win.app.detail_rows ~= nil)
  check("Log loeschen Sicherheitsabfrage", win.app:delete_selected() == true and fs.exists(log_path))
  check("Log loeschen", win.app:delete_selected() == true and not fs.exists(log_path))

  win.app:set_tab("crashes")
  win.app.selected = find_log_index(win.app, "crash_devtools_smoke.log")
  check("Crash Viewer findet Testreport", win.app:selectable_items()[win.app.selected].name == "crash_devtools_smoke.log")
  check("Crash oeffnen", win.app:open_selected() == true and win.app.detail_rows ~= nil)
  check("Crash loeschen Sicherheitsabfrage", win.app:delete_selected() == true and fs.exists(crash_path))
  check("Crash loeschen", win.app:delete_selected() == true and not fs.exists(crash_path))

  local performance = shadow.getDeveloperPerformance()
  check("Performance Monitor Werte", tonumber(performance.registered_apps) and performance.registered_apps >= 1)
  check("Performance offene Fenster", tonumber(performance.windows) and performance.windows >= 1)

  local diagnostics = shadow.getDeveloperShadowNetDiagnostics()
  check("ShadowNet Diagnose meldet Inkonsistenzen", diagnostics.ok == false and #(diagnostics.issues or {}) >= 3)
  local dbcheck = shadow.getDeveloperDatabaseCheck()
  check("Dateipruefung vorhanden", type(dbcheck.checks) == "table" and #dbcheck.checks >= 6)
  check("Dateipruefung meldet ShadowNet-Warnungen", dbcheck.ok == false and tonumber(dbcheck.issue_count) and dbcheck.issue_count >= 1)

  local settings_win = osys:launch_app("settings")
  check("Settings startet", settings_win ~= nil and settings_win.app ~= nil)
  local debug_row = nil
  local perf_row = nil
  local visible_row = nil
  for _, row in ipairs(settings_win.app:main_rows()) do
    if row.id == "developer_debug" then
      debug_row = row
    elseif row.id == "developer_perf" then
      perf_row = row
    elseif row.id == "developer_tools_visible" then
      visible_row = row
    end
  end
  check("DevMode-Settings sichtbar", debug_row and perf_row and visible_row)
  check("Debug-Setting schaltbar", settings_win.app:activate(debug_row) == true and shadow.getSetting("developer_show_debug") == false)
  check("Performance-Setting schaltbar", settings_win.app:activate(perf_row) == true and shadow.getSetting("developer_performance_monitor") == false)
  check("Developer Tools versteckbar", settings_win.app:activate(visible_row) == true and shadow.getSetting("developer_tools_visible") == false)
  check("Developer Tools nach Hide aus App-Liste", app_list_contains("devtools") == false)
  check("Developer Tools nach Hide nicht startbar", osys:launch_app("devtools") == nil)
  settings_win.app:activate(visible_row)
  check("Developer Tools wieder sichtbar", app_list_contains("devtools") == true)

  local rebooted = boot(root)
  check("DevMode persistiert nach Neustart", shadow.isDeveloperMode() == true)
  check("Developer Tools nach Neustart sichtbar", app_list_contains("devtools") == true)
  local reboot_win = rebooted:launch_app("devtools")
  check("Developer Tools nach Neustart startet", reboot_win ~= nil and reboot_win.app ~= nil)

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
  local monitor_win = monitor_os:launch_app("devtools")
  check("Developer Tools Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  local monitor_rect = monitor_os.window_manager:content_rect(monitor_win)
  check("Developer Tools Monitor rendert", pcall(function()
    monitor_win.app:render(monitor_rect)
  end))
  check("Developer Tools Touch verarbeitet", monitor_os:handle_event({ "monitor_touch", "left", monitor_rect.x + 5, monitor_rect.y + 1 }) == true)

  restore()
  print("PHASE8_5_DEVELOPER_TOOLS_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE8_5_DEVELOPER_TOOLS_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
