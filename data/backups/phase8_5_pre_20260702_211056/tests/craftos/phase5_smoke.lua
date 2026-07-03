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

local function run()
  local root = find_root()
  local changelog_path = fs.combine(root, "data/changelog.cfg")
  local monitor_layout_path = fs.combine(root, "data/monitor_layout.cfg")
  remember_file(changelog_path)
  remember_file(monitor_layout_path)

  local osys = boot(root)
  check("Changelog-Manager geladen", osys.changelog ~= nil)
  check("Changelog-Datei angelegt", fs.exists(changelog_path))

  local summary = shadow.getChangelogSummary()
  check("Changelog-Summary vorhanden", type(summary) == "table")
  check("Aktuelle Version korrekt", summary.current_version == osys.version)
  check("Build-Version korrekt", summary.build_version == osys.version)
  check("Display-Version korrekt", summary.display_version == osys.display_version)
  check("Installationsdatum vorhanden", tostring(summary.installed_at or "") ~= "")

  local releases = shadow.listChangelogReleases()
  check("Versionshistorie vorhanden", #releases >= 2)
  local has_current_release = false
  for _, release in ipairs(releases) do
    if release.version == osys.version then
      has_current_release = true
    end
  end
  check("Aktuelle Version in Historie", has_current_release)

  local before_updates = #shadow.listUpdateHistory()
  osys.changelog:record_update("0.1.0", osys.version, "phase5_test", {
    changed = { "system/changelog_manager.lua" },
    added = { "apps/changelog.lua" },
    removed = {},
    note = "Smoke-Test",
  })
  local after_updates = shadow.listUpdateHistory()
  check("Update-Historie schreibt Eintrag", #after_updates == before_updates + 1)
  check("Was-ist-neu pending", shadow.hasPendingWhatsNew() == true)
  check("Was-ist-neu bestaetigbar", shadow.acknowledgeWhatsNew() == true and shadow.hasPendingWhatsNew() == false)

  if osys.statistics then
    osys.statistics.cache = nil
  end
  local stats = shadow.getStatistics()
  local updated_summary = shadow.getChangelogSummary()
  check("Statistics nutzt Changelog-Updatezeit", tostring(stats.last_update) == tostring(updated_summary.last_update))

  local meta = shadow.getAppMetadata("changelog")
  check("Changelog-App registriert", meta ~= nil and meta.entry == "apps/changelog.lua")
  local win = osys:launch_app("changelog")
  check("Changelog-App startet", win ~= nil and win.app ~= nil)
  local rect = {
    x = 2,
    y = 2,
    w = 58,
    h = 16,
  }
  check("Changelog-App rendert", pcall(function()
    win.app:render(rect)
  end))
  check("Changelog-App fuellt Fenster", type(win.app.last_lines) == "table" and win.app.last_lines[1] ~= nil and win.app.last_lines[16] ~= nil)
  local scroll_before = win.app.scroll
  check("Changelog-App Touch-Scroll", win.app:handle_event({ "mouse_click", 1, 20, 13 }, rect) == true and win.app.scroll > scroll_before)
  check("Changelog-App Key-Scroll", win.app:handle_event({ "key", keys.up }, rect) == true)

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
  local monitor_win = monitor_os:launch_app("changelog")
  check("Changelog auf Monitor startet", monitor_win ~= nil and monitor_win.app ~= nil)
  check("Changelog auf Monitor rendert", pcall(function()
    monitor_win.app:render(rect)
  end))

  local update_package = fs.combine(root, "dist/shadowos_update.lua")
  if fs.exists(update_package) then
    local content = read_file(update_package) or ""
    check("Update-Paket enthaelt Changelog-Manager", string.find(content, "system/changelog_manager.lua", 1, true) ~= nil)
    check("Update-Paket enthaelt Changelog-App", string.find(content, "apps/changelog.lua", 1, true) ~= nil)
  end

  restore()
  print("PHASE5_CHANGELOG_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE5_CHANGELOG_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
