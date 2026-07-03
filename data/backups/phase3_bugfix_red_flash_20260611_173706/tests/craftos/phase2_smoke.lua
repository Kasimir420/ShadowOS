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

check("Theme Manager vorhanden", osys.theme ~= nil)
check("Wallpaper Manager vorhanden", osys.wallpaper ~= nil)
check("Desktop Icons vorhanden", osys.desktop_icons ~= nil)
check("Notification Center vorhanden", osys.notifications ~= nil)
check("Redraw Manager vorhanden", osys.redraw ~= nil)

local old_theme = shadow.getThemeId()
local old_wallpaper = shadow.getWallpaper()
local icons = shadow.listDesktopIcons()
local first_icon = icons[1]
local old_x = first_icon and first_icon.x or 2
local old_y = first_icon and first_icon.y or 5

local themes = shadow.listThemes()
check("Vier Standard-Themes", #themes >= 4)
check("Themewechsel Matrix", shadow.setTheme("matrix"))
check("Theme ID gespeichert", shadow.getThemeId() == "matrix")
check("Theme Tabelle lesbar", shadow.getTheme().name == "Matrix")

local wallpapers = shadow.listWallpapers()
check("Wallpaper vorhanden", #wallpapers >= 1)
check("Wallpaper setzen", shadow.setWallpaper("data/wallpapers/" .. wallpapers[1]))
check("Wallpaper gespeichert", shadow.getWallpaper() == "data/wallpapers/" .. wallpapers[1])
check("Wallpaper Bild ladbar", osys.wallpaper:load_image() ~= nil)

check("Desktop-Icons vorhanden", #icons >= 4)
check("Desktop-Icon verschieben", shadow.moveDesktopIcon(first_icon.id, old_x + 1, old_y + 1))
check("Desktop-Icon Treffer", osys.desktop_icons:at(old_x + 1, old_y + 1) ~= nil)

shadow.notify("Phase-2-Test")
check("Notification History", #shadow.listNotifications() >= 1)
check("Notification sichtbar", osys.notifications:has_visible())

local before_draw = shadow.getRedrawStats().draw_count
osys:draw()
local after_draw = shadow.getRedrawStats().draw_count
check("Redraw zaehlt Zeichnungen", after_draw == before_draw + 1)

local win = osys:launch_app("terminal")
check("Fenster startet", win ~= nil)
check("Fenster maximieren", osys.window_manager:toggle_maximize(win.id))
check("Fenster ist maximiert", osys.window_manager:get(win.id).maximized)
check("Fenster wiederherstellen", osys.window_manager:toggle_maximize(win.id))
check("Fenster minimieren", osys.window_manager:minimize(win.id))
check("Fenster wiederherstellen", osys.window_manager:restore(win.id))
check("Fenster schliessen", osys.window_manager:close(win.id))

osys.desktop.start_open = true
osys:draw()
check("Startmenue renderbar", shadow.getRedrawStats().draw_count >= after_draw + 1)

shadow.setTheme(old_theme)
shadow.setWallpaper(old_wallpaper)
if first_icon then
  shadow.moveDesktopIcon(first_icon.id, old_x, old_y)
end

print("PHASE2_SMOKE_OK")
os.shutdown()
