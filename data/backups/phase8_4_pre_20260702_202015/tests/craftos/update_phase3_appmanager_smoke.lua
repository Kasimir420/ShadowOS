local original_shutdown = os.shutdown
local native = term.current()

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

local function check(name, condition)
  if not condition then
    os.shutdown = original_shutdown
    term.redirect(native)
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function has_app(apps, id)
  for _, app in ipairs(apps or {}) do
    if app.id == id then
      return true
    end
  end
  return false
end

local function app_index(apps, id)
  for index, app in ipairs(apps or {}) do
    if app.id == id then
      return index
    end
  end
  return nil
end

local function run()
  local before_app_manager = read_file("apps/app_manager.lua") or ""
  check("Altstand App-Manager ohne Scroll-Fix", not string.find(before_app_manager, "function self:first_visible", 1, true))
  check("Update-Datei vorhanden", fs.exists("shadowos_update.lua"))

  os.shutdown = function()
    error("UPDATE_SHUTDOWN", 0)
  end
  local update_ok, update_err = pcall(dofile, "shadowos_update.lua")
  os.shutdown = original_shutdown
  check("Update ausgefuehrt", update_ok == false and tostring(update_err) == "UPDATE_SHUTDOWN")

  local after_app_manager = read_file("apps/app_manager.lua") or ""
  local after_kernel = read_file("system/kernel.lua") or ""
  check("App-Manager Scroll-Fix aktualisiert", string.find(after_app_manager, "function self:first_visible", 1, true) ~= nil)
  check("Kernel Lock-Notification entfernt", string.find(after_kernel, "self.api.notify(self.lock_message)", 1, true) == nil)

  local kernel = dofile("system/kernel.lua")
  local osys = kernel.boot({
    root = "",
    test_mode = true,
  })

  local installed = shadow.listInstalledApps()
  check("Terminal registriert", has_app(installed, "terminal"))
  check("Rechner registriert", has_app(installed, "calculator"))
  check("Spiele registriert", has_app(installed, "games"))

  local appmanager_window = osys:launch_app("appmanager")
  check("App-Manager startet nach Update", appmanager_window ~= nil)
  local rect = osys.window_manager:content_rect(appmanager_window)
  appmanager_window.app.query = ""
  appmanager_window.app.category = "all"

  for _, id in ipairs({ "calculator", "games", "terminal" }) do
    local apps = appmanager_window.app:apps()
    local index = app_index(apps, id)
    check(id .. " im App-Manager auffindbar", index ~= nil)
    appmanager_window.app.selected = index
    local max_rows = math.max(0, rect.h - 4)
    local first = appmanager_window.app:first_visible(max_rows)
    local visible = index >= first and index <= first + max_rows - 1
    check(id .. " im sichtbaren Bereich nach Auswahl", visible)
    shadow.hideAppFromDesktop(id)
    local row_y = rect.y + (index - first + 1) + 2
    check(id .. " Desktop einblendbar", appmanager_window.app:handle_event({ "mouse_click", 1, rect.x + 2, row_y }, rect) and shadow.isAppOnDesktop(id))
    check(id .. " Desktop ausblendbar", appmanager_window.app:handle_event({ "mouse_click", 1, rect.x + 2, row_y }, rect) and not shadow.isAppOnDesktop(id))
  end

  print("UPDATE_PHASE3_APPMANAGER_OK")
  original_shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  os.shutdown = original_shutdown
  term.redirect(native)
  print("UPDATE_PHASE3_APPMANAGER_FAIL")
  print(tostring(err))
  original_shutdown()
end
