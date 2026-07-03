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

local old_language = shadow.getLanguage()
local old_scale = shadow.getSetting("ui_scale")
local old_font = shadow.getSetting("font_style")

local languages = shadow.listLanguages()
check("Nur zwei Sprachen vorhanden", #languages == 2)
check("Deutsch vorhanden", languages[1].id == "de" or languages[2].id == "de")
check("Englisch vorhanden", languages[1].id == "en" or languages[2].id == "en")

check("Deutsch speicherbar", shadow.setLanguage("de"))
check("Deutsch Fallback", shadow.t("start.settings") == "Einstellungen")
check("Englisch speicherbar", shadow.setLanguage("en"))
check("Englische Uebersetzung", shadow.t("start.settings") == "Settings")

local settings_window = osys:launch_app("settings")
check("Settings-Titel lokalisiert", settings_window and settings_window.title == "Settings")
local rows = settings_window.app:main_rows()
local disabled_font_hint_found = false
for _, row in ipairs(rows) do
  if tostring(row.id) == "font_disabled" then
    disabled_font_hint_found = true
  end
end
check("Keine deaktivierte Schrift-Hinweiszeile in Settings", not disabled_font_hint_found)

shadow.setSetting("ui_scale", "normal")
local normal_window = osys:launch_app("terminal")
local normal_w = normal_window.w
osys.window_manager:close(normal_window.id)
shadow.setSetting("ui_scale", "large")
local large_window = osys:launch_app("terminal")
check("UI-Skalierung vergroessert Fenster", large_window.w > normal_w)
osys.window_manager:close(large_window.id)

local apps = shadow.searchApps("paint", "media", true)
check("App-Manager Suche findet Paint", #apps >= 1 and apps[1].id == "paint")
check("App-Kategorien vorhanden", #shadow.listAppCategories() >= 6)

shadow.setLanguage(old_language or "de")
shadow.setSetting("ui_scale", old_scale or "normal")
shadow.setSetting("font_style", old_font or "standard")

print("LANGUAGE_APPS_SMOKE_OK")
os.shutdown()
