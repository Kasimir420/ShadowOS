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

local root = find_root()
local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Bildschirmtastatur vorhanden", osys.keyboard ~= nil)
check("Bildschirmtastatur A-Mapping", osys.keyboard:key_at(2, 8, 2, 6) == "a")
check("Bildschirmtastatur S-Mapping", osys.keyboard:key_at(3, 8, 2, 6) == "s")
local value, action = osys.keyboard:apply("", "a")
value, action = osys.keyboard:apply(value, "space")
value, action = osys.keyboard:apply(value, "1")
value, action = osys.keyboard:apply(value, "backspace")
check("Bildschirmtastatur Eingabe", value == "a ")
value, action = osys.keyboard:apply(value, "enter")
check("Bildschirmtastatur Enter", action == "enter")
local moved_x, moved_y = osys.keyboard:clamp_position(5, 8)
local ok_keyboard_move = pcall(function()
  osys.keyboard:draw("MoveTest", "a", moved_x, moved_y)
end)
check("Bildschirmtastatur verschiebbar", ok_keyboard_move and moved_x >= 1 and moved_y >= 4)

check("Screensaver Manager vorhanden", osys.screensavers ~= nil)
check("Drei Screensaver vorhanden", #shadow.listScreensavers() == 3)
check("Matrix Screensaver setzbar", shadow.setScreensaver("matrix"))
check("Starfield Screensaver setzbar", shadow.setScreensaver("starfield"))
check("Logo Screensaver setzbar", shadow.setScreensaver("logo"))
local ok_draw = pcall(function()
  osys.screensavers:draw("Test")
end)
check("Screensaver renderbar", ok_draw)

shadow.setSetting("login_enabled", false)
check("PC sperren", shadow.lock())
check("Lock-State gesetzt", shadow.getSystemInfo().locked == true)
local ok_lock_draw = pcall(function()
  osys:draw()
end)
check("Lockscreen renderbar", ok_lock_draw)
check("Lockscreen weckt Bildschirmschoner", osys:handle_event({ "mouse_click", 1, 2, 2 }) and shadow.getSystemInfo().locked == true)
check("Ohne Passwort entsperrbar", osys:handle_event({ "mouse_click", 1, 2, 2 }) and shadow.getSystemInfo().locked == false)

local appmanager_window = osys:launch_app("appmanager")
check("App-Manager startet", appmanager_window ~= nil)
appmanager_window.app.query = "terminal"
local rect = osys.window_manager:content_rect(appmanager_window)
local before_appmanagers = 0
for _, win in ipairs(osys.window_manager:list()) do
  if win.app_id == "appmanager" then
    before_appmanagers = before_appmanagers + 1
  end
end
check("App-Manager Klick startet Terminal", appmanager_window.app:handle_event({ "mouse_click", 1, rect.x + 8, rect.y + 3 }, rect))
local terminal_found = false
local appmanager_count = 0
for _, win in ipairs(osys.window_manager:list()) do
  if win.app_id == "terminal" then
    terminal_found = true
  elseif win.app_id == "appmanager" then
    appmanager_count = appmanager_count + 1
  end
end
check("Terminal durch App-Manager geoeffnet", terminal_found)
check("App-Manager nicht doppelt geoeffnet", appmanager_count == before_appmanagers)

appmanager_window.app.query = "paint"
shadow.hideAppFromDesktop("paint")
check("App-Manager Checkbox Desktop an", appmanager_window.app:handle_event({ "mouse_click", 1, rect.x + 2, rect.y + 3 }, rect))
check("Paint-Icon sichtbar", shadow.isAppOnDesktop("paint"))
check("App-Manager Checkbox Desktop aus", appmanager_window.app:handle_event({ "mouse_click", 1, rect.x + 2, rect.y + 3 }, rect))
check("Paint-Icon ausgeblendet", not shadow.isAppOnDesktop("paint"))

shadow.setSetting("desktop_auto_arrange", true)
shadow.showAppOnDesktop("terminal")
shadow.showAppOnDesktop("settings")
check("Desktop automatisch anordnen", shadow.arrangeDesktopIcons())
local last_key = nil
local no_gap = true
for _, icon in ipairs(shadow.listDesktopIcons()) do
  local key = tostring(icon.x) .. ":" .. tostring(icon.y)
  if key == last_key then
    no_gap = false
  end
  last_key = key
end
check("Desktop Icons eindeutig angeordnet", no_gap)

print("SETUP_TOUCH_ROUND_SMOKE_OK")
os.shutdown()
