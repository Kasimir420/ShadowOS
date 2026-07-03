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
local demo_meta = fs.combine(root, "apps/notes_demo.app")
local demo_meta_existed = fs.exists(demo_meta)
local demo_meta_content = nil
if demo_meta_existed then
  local handle = fs.open(demo_meta, "r")
  if handle then
    demo_meta_content = handle.readAll()
    handle.close()
  end
else
  fs.delete(demo_meta)
end

local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Permission Manager vorhanden", osys.permissions ~= nil)
check("App Manager vorhanden", osys.app_manager ~= nil)
check("App Store vorhanden", osys.app_store ~= nil)
check("Package Manager vorhanden", osys.package_manager ~= nil)
check("Plugin Manager vorhanden", osys.plugins ~= nil)

local permissions = shadow.listKnownPermissions()
check("Rechte-Liste vorhanden", #permissions >= 7)
check("Terminal-Recht shell", shadow.hasPermission("terminal", "shell"))

local apps = shadow.listInstalledApps()
local seen = {}
for _, app in ipairs(apps) do
  seen[app.id] = app
end
check("Terminal-Metadaten geladen", seen.terminal ~= nil)
check("Package-App geladen", seen.packages ~= nil)
check("Startmenue nutzt aktive Apps", #shadow.listApps() >= 5)

local package_window = osys:launch_app("packages")
check("Package-App startet", package_window ~= nil)

local store = shadow.listStorePackages()
local has_notes_demo = false
for _, package in ipairs(store) do
  if package.id == "notes_demo" then
    has_notes_demo = true
  end
end
check("Lokaler Store enthaelt Notes-Demo", has_notes_demo)

if shadow.getAppMetadata("notes_demo") then
  shadow.removePackage("notes_demo")
end
check("Notes-Demo installierbar", shadow.installPackage("notes_demo"))
check("Notes-Demo-Metadaten vorhanden", shadow.getAppMetadata("notes_demo") ~= nil)
check("Notes-Demo aktiv", shadow.getAppMetadata("notes_demo").active == true)
local notes_window = osys:launch_app("notes_demo")
check("Installierte Notes-Demo startet", notes_window ~= nil)
check("Notes-Demo entfernbar", shadow.removePackage("notes_demo"))
check("Notes-Demo entfernt", shadow.getAppMetadata("notes_demo") == nil)

local plugins = shadow.listPlugins()
local plugin_seen = false
for _, plugin in ipairs(plugins) do
  if plugin.id == "example_tools" then
    plugin_seen = true
  end
end
check("Beispielplugin gefunden", plugin_seen)
check("Plugin aktivierbar", shadow.enablePlugin("example_tools"))
check("Plugin-Kommandos registriert", #shadow.listPluginCommands() >= 1)
check("Plugin-Widgets registriert", #shadow.listPluginWidgets() >= 1)
check("Plugin deaktivierbar", shadow.disablePlugin("example_tools"))

local ok_draw = pcall(function()
  osys:draw()
end)
check("Phase-4-UI renderbar", ok_draw)

if demo_meta_existed then
  local handle = fs.open(demo_meta, "w")
  if handle then
    handle.write(demo_meta_content or "")
    handle.close()
  end
else
  fs.delete(demo_meta)
end

print("PHASE4_SMOKE_OK")
os.shutdown()
