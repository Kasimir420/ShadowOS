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

local function remember_file(path)
  cleanup_files[path] = read_file(path)
end

local function restore_cleanup_files()
  for path, content in pairs(cleanup_files) do
    if content then
      write_file(path, content)
    end
  end
end

local function check(name, condition)
  if not condition then
    restore_cleanup_files()
    peripheral = original_peripheral
    _G.peripheral = original_global_peripheral
    term.redirect(native)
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

local function setting_row(settings_window, id)
  for _, row in ipairs(settings_window.app:main_rows()) do
    if row.id == id then
      return row
    end
  end
  return nil
end

local function queue_keyboard_text(kind, text, side)
  local origin_x = 2
  local origin_y = 6
  for index = 1, #text do
    local char = string.sub(text, index, index)
    local x = nil
    local y = nil
    if char >= "0" and char <= "9" then
      x = origin_x + (char == "0" and 9 or tonumber(char) - 1)
      y = origin_y
    else
      local rows = {
        "qwertyuiop",
        "asdfghjkl",
        "zxcvbnm.-_",
      }
      for row_index, row in ipairs(rows) do
        local found = string.find(row, char, 1, true)
        if found then
          x = origin_x + found - 1
          y = origin_y + row_index
          break
        end
      end
    end
    if not x or not y then
      error("Nicht unterstuetztes Testzeichen: " .. tostring(char), 0)
    end
    if kind == "monitor" then
      os.queueEvent("monitor_touch", side or "left", x, y)
    else
      os.queueEvent("mouse_click", 1, x, y)
    end
  end
end

local function queue_keyboard_ok(kind, side)
  if kind == "monitor" then
    os.queueEvent("monitor_touch", side or "left", 15, 11)
  else
    os.queueEvent("mouse_click", 1, 15, 11)
  end
end

local function app_index(apps, id)
  for index, app in ipairs(apps or {}) do
    if app.id == id then
      return index
    end
  end
  return nil
end

local function app_file_count(root)
  local dir = fs.combine(root, "apps")
  local count = 0
  for _, file_name in ipairs(fs.list(dir)) do
    if string.sub(file_name, -4) == ".app" then
      count = count + 1
    end
  end
  return count
end

local function notification_visible(osys, text)
  for _, item in ipairs(osys.notifications:visible()) do
    if item.text == text then
      return true
    end
  end
  return false
end

local function run()
  local root = find_root()
  local settings_path = fs.combine(root, "data/settings.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  local desktop_icons_path = fs.combine(root, "data/desktop_icons.cfg")
  cleanup_files = {}
  remember_file(settings_path)
  remember_file(monitor_layout_path)
  remember_file(desktop_icons_path)

  local osys = boot(root)
  check("Screensaver Manager vorhanden", osys.screensavers ~= nil)
  check("Drei Screensaver vorhanden", #shadow.listScreensavers() == 3)

  check("Matrix Rain setzbar", shadow.setScreensaver("matrix"))
  check("Matrix Rain renderbar", pcall(function() osys.screensavers:draw("Matrix") end))
  check("Starfield setzbar", shadow.setScreensaver("starfield"))
  check("Starfield renderbar", pcall(function() osys.screensavers:draw("Starfield") end))
  check("ShadowOS Logo setzbar", shadow.setScreensaver("logo"))
  check("ShadowOS Logo renderbar", pcall(function() osys.screensavers:draw("Logo") end))

  local settings_window = osys:launch_app("settings")
  check("Settings startet", settings_window ~= nil)
  local timeout_row = setting_row(settings_window, "screensaver_timeout")
  check("Timeout-Einstellung vorhanden", timeout_row ~= nil)
  shadow.setSetting("screensaver_timeout", 0)
  check("Timeout-Einstellung umschaltbar", settings_window.app:activate(timeout_row))
  check("Timeout auf 1 Minute gesetzt", shadow.getSetting("screensaver_timeout") == 60)

  local installed = shadow.listInstalledApps()
  local seen = {}
  local duplicate = false
  for _, app in ipairs(installed) do
    if seen[app.id] then
      duplicate = true
    end
    seen[app.id] = true
  end
  check("Alle App-Metadaten registriert", #installed >= app_file_count(root))
  check("Keine doppelten App-IDs", duplicate == false)
  check("Terminal im App-Manager registriert", seen.terminal == true)
  check("Rechner im App-Manager registriert", seen.calculator == true)
  check("Spiele im App-Manager registriert", seen.games == true)

  local appmanager_window = osys:launch_app("appmanager")
  check("App-Manager startet fuer Registrierungstest", appmanager_window ~= nil)
  local app_rect = osys.window_manager:content_rect(appmanager_window)
  appmanager_window.app.query = ""
  appmanager_window.app.category = "all"
  for _, app_id in ipairs({ "calculator", "games", "terminal" }) do
    local apps = appmanager_window.app:apps()
    local index = app_index(apps, app_id)
    check(app_id .. " im App-Manager auffindbar", index ~= nil)
    appmanager_window.app.selected = index
    appmanager_window.app:render(app_rect)
    local max_rows = math.max(0, app_rect.h - 4)
    local first = appmanager_window.app:first_visible(max_rows)
    local visible = index >= first and index <= first + max_rows - 1
    check(app_id .. " im sichtbaren App-Manager-Bereich", visible)
    local row_y = app_rect.y + (index - first + 1) + 2
    shadow.hideAppFromDesktop(app_id)
    check(app_id .. " ueber App-Manager auf Desktop einblendbar", appmanager_window.app:handle_event({ "mouse_click", 1, app_rect.x + 2, row_y }, app_rect) and shadow.isAppOnDesktop(app_id))
    check(app_id .. " ueber App-Manager vom Desktop ausblendbar", appmanager_window.app:handle_event({ "mouse_click", 1, app_rect.x + 2, row_y }, app_rect) and not shadow.isAppOnDesktop(app_id))
  end

  local terminal_window = osys:launch_app("terminal")
  check("Fenster vor Sperre offen", terminal_window ~= nil and #osys.window_manager:list() >= 1)
  shadow.setSetting("login_enabled", false)
  shadow.setSetting("screensaver_enabled", true)
  shadow.setSetting("screensaver", "matrix")
  osys:draw()
  local _, height = term.getSize()
  check("Startmenue oeffnen", osys:handle_event({ "mouse_click", 1, 2, height }))
  local menu_y = math.max(1, height - 7)
  check("PC sperren ueber Startmenue", osys:handle_event({ "mouse_click", 1, 3, menu_y + 3 }))
  check("Lock-State gesetzt", shadow.getSystemInfo().locked == true)
  check("Screensaver beim Sperren aktiv", shadow.getSystemInfo().screensaver_active == true)
  check("Offene Fenster bleiben erhalten", #osys.window_manager:list() >= 1)
  check("Lock-Screensaver renderbar", pcall(function() osys:draw() end))
  check("Eingabe beendet nur Screensaver", osys:handle_event({ "mouse_click", 1, 2, 2 }) and shadow.getSystemInfo().locked == true and shadow.getSystemInfo().screensaver_active == false)
  check("Ohne Passwort entsperrbar", osys:handle_event({ "mouse_click", 1, 2, 2 }) and shadow.getSystemInfo().locked == false)

  shadow.setSetting("login_enabled", true)
  shadow.setSetting("password", "1234")
  check("Passwort-Sperre starten", shadow.lock())
  check("Passwort-Screensaver aktiv", shadow.getSystemInfo().screensaver_active == true)
  check("Passwort-Screensaver wecken", osys:handle_event({ "key", keys.space }) and shadow.getSystemInfo().locked == true and shadow.getSystemInfo().screensaver_active == false)
  queue_keyboard_text("mouse", "99")
  queue_keyboard_ok("mouse")
  osys:handle_event({ "mouse_click", 1, 2, 2 })
  check("Falsches Passwort bleibt gesperrt", shadow.getSystemInfo().locked == true)
  check("Falsches Passwort meldet Fehler", shadow.getSystemInfo().lock_message_visible == true and shadow.getSystemInfo().lock_message == "Passwort falsch")
  check("Falsches Passwort roter Flash", shadow.getSystemInfo().lock_flash_visible == true)
  check("Falsches Passwort keine Desktop-Notification", not notification_visible(osys, "Passwort falsch"))
  check("Falsches Passwort renderbar", pcall(function() osys:draw() end))
  local first_flash_timer = osys.lock_flash_timer
  check("Roter Flash-Timer gesetzt", type(first_flash_timer) == "number")
  check("Roter Flash endet automatisch", osys:handle_event({ "timer", first_flash_timer }) and shadow.getSystemInfo().lock_flash_visible == false and shadow.getSystemInfo().locked == true)
  check("Fehlermeldung bleibt nach Flash sichtbar", shadow.getSystemInfo().lock_message_visible == true)
  check("Normaler Sperrbildschirm nach Flash renderbar", pcall(function() osys:draw() end))
  queue_keyboard_text("mouse", "98")
  queue_keyboard_ok("mouse")
  osys:handle_event({ "mouse_click", 1, 2, 2 })
  check("Mehrfach falsches Passwort bleibt gesperrt", shadow.getSystemInfo().locked == true and shadow.getSystemInfo().lock_flash_visible == true)
  local second_flash_timer = osys.lock_flash_timer
  check("Zweiter roter Flash endet automatisch", osys:handle_event({ "timer", second_flash_timer }) and shadow.getSystemInfo().lock_flash_visible == false and shadow.getSystemInfo().locked == true)
  osys.lock_message_until = os.clock() - 1
  osys.lock_flash_until = os.clock() - 1
  check("Fehlermeldung bleibt nicht haengen", pcall(function() osys:draw() end) and shadow.getSystemInfo().lock_message_visible == false and shadow.getSystemInfo().lock_flash_visible == false)
  shadow.setLanguage("en")
  osys:handle_event({ "char", "8" })
  osys:handle_event({ "key", keys.enter })
  check("Falsches Passwort Englisch", shadow.getSystemInfo().lock_message == "Wrong password")
  shadow.setLanguage("de")
  shadow.setSetting("password", "1234 ")
  queue_keyboard_text("mouse", "1234")
  queue_keyboard_ok("mouse")
  osys:handle_event({ "mouse_click", 1, 2, 2 })
  check("Richtiges Passwort entsperrt", shadow.getSystemInfo().locked == false)
  check("Unlock loescht Fehlerstatus", shadow.getSystemInfo().lock_message == "" and shadow.getSystemInfo().lock_message_visible == false and shadow.getSystemInfo().lock_flash_visible == false)
  check("Desktop nach Unlock sauber renderbar", pcall(function() osys:draw() end))
  check("Keine alte Passwortmeldung auf Desktop", not notification_visible(osys, "Passwort falsch"))

  shadow.setSetting("login_enabled", false)
  shadow.setSetting("password", "")
  shadow.setSetting("screensaver_timeout", 0)
  osys.last_input_at = os.clock() - 3600
  osys:auto_tick()
  check("Timeout Nie startet nicht", shadow.getSystemInfo().screensaver_active == false)
  shadow.setSetting("screensaver_timeout", 60)
  osys.last_input_at = os.clock() - 61
  osys:auto_tick()
  check("Timeout startet Screensaver", shadow.getSystemInfo().screensaver_active == true and shadow.getSystemInfo().locked == false)
  check("Timeout-Screensaver per Taste beenden", osys:handle_event({ "key", keys.enter }) and shadow.getSystemInfo().screensaver_active == false and shadow.getSystemInfo().locked == false)
  shadow.setSetting("screensaver_timeout", 300)
  osys.last_input_at = os.clock() - 299
  osys:auto_tick()
  check("Timeout 5 Minuten wartet", shadow.getSystemInfo().screensaver_active == false)
  osys.last_input_at = os.clock() - 301
  osys:handle_event({ "key", keys.a })
  osys:auto_tick()
  check("Timeout startet nicht waehrend Eingabe", shadow.getSystemInfo().screensaver_active == false)
  local timeout_window = osys:launch_app("terminal")
  check("Timeout-App-Testfenster offen", timeout_window ~= nil)
  osys.last_input_at = os.clock() - 301
  osys:handle_event({ "mouse_click", 1, timeout_window.x + 1, timeout_window.y + 1 })
  osys:auto_tick()
  check("Timeout startet nicht waehrend App-Interaktion", shadow.getSystemInfo().screensaver_active == false)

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
  shadow.setSetting("login_enabled", false)
  shadow.setSetting("screensaver_enabled", true)
  check("Monitor-PC sperren", shadow.lock())
  check("Monitor-Touch beendet Screensaver", monitor_os:handle_event({ "monitor_touch", "left", 2, 2 }) and shadow.getSystemInfo().locked == true and shadow.getSystemInfo().screensaver_active == false)
  check("Monitor-Touch entsperrt", monitor_os:handle_event({ "monitor_touch", "left", 2, 2 }) and shadow.getSystemInfo().locked == false)
  shadow.setSetting("login_enabled", true)
  shadow.setSetting("password", "1234 ")
  check("Monitor-Passwort-Sperre starten", shadow.lock())
  check("Monitor-Passwort-Screensaver wecken", monitor_os:handle_event({ "monitor_touch", "left", 2, 2 }) and shadow.getSystemInfo().locked == true and shadow.getSystemInfo().screensaver_active == false)
  queue_keyboard_text("monitor", "99", "left")
  queue_keyboard_ok("monitor", "left")
  check("Monitor falsches Passwort bleibt gesperrt", monitor_os:handle_event({ "monitor_touch", "left", 2, 2 }) and shadow.getSystemInfo().locked == true and shadow.getSystemInfo().lock_flash_visible == true)
  local monitor_flash_timer = monitor_os.lock_flash_timer
  check("Monitor roter Flash endet automatisch", monitor_os:handle_event({ "timer", monitor_flash_timer }) and shadow.getSystemInfo().lock_flash_visible == false and shadow.getSystemInfo().locked == true)
  queue_keyboard_text("monitor", "1234", "left")
  queue_keyboard_ok("monitor", "left")
  check("Monitor-Passwort entsperrt", monitor_os:handle_event({ "monitor_touch", "left", 2, 2 }) and shadow.getSystemInfo().locked == false)

  term.redirect(native)
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  restore_cleanup_files()

  print("PHASE3_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore_cleanup_files()
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  term.redirect(native)
  print("PHASE3_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
