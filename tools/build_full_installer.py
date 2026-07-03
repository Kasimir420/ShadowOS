from __future__ import annotations

from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "dist" / "shadowos_startup_installer.lua"
LEGACY_OUTPUT = ROOT / "outputs" / "shadowos_startup_installer.lua"

RUNTIME_FILES = [
    "boot.lua",
    "startup.lua",
    "README.md",
    "system/kernel.lua",
    "system/logger.lua",
    "system/crash_reporter.lua",
    "system/backup_manager.lua",
    "system/recovery_manager.lua",
    "system/developer_tools.lua",
    "system/performance_manager.lua",
    "system/peripheral_manager.lua",
    "system/sound_manager.lua",
    "system/trash_manager.lua",
    "system/printer_manager.lua",
    "system/display_manager.lua",
    "system/animation_manager.lua",
    "system/screensaver_manager.lua",
    "system/statistics_manager.lua",
    "system/changelog_manager.lua",
    "system/on_screen_keyboard.lua",
    "system/monitor_manager.lua",
    "system/settings.lua",
    "system/language_manager.lua",
    "system/minecraft_date.lua",
    "system/message_bus.lua",
    "system/process_manager.lua",
    "system/window_manager.lua",
    "system/permission_manager.lua",
    "system/app_manager.lua",
    "system/app_store.lua",
    "system/package_manager.lua",
    "system/plugin_manager.lua",
    "system/contact_manager.lua",
    "system/shadownet_manager.lua",
    "system/chat_history.lua",
    "system/network_manager.lua",
    "system/theme_manager.lua",
    "system/wallpaper_manager.lua",
    "system/desktop_icons.lua",
    "system/notification_center.lua",
    "system/redraw_manager.lua",
    "system/desktop.lua",
    "system/ui.lua",
    "lib/shadow_api.lua",
    "apps/terminal.lua",
    "apps/file_manager.lua",
    "apps/settings.lua",
    "apps/chat.lua",
    "apps/contacts.lua",
    "apps/shadownet_messages.lua",
    "apps/companies.lua",
    "apps/factions.lua",
    "apps/package_manager.lua",
    "apps/notes.lua",
    "apps/calculator.lua",
    "apps/games.lua",
    "apps/games/snake.lua",
    "apps/app_manager.lua",
    "apps/paint.lua",
    "apps/printer.lua",
    "apps/browser.lua",
    "apps/shadowpaint_pro.lua",
    "apps/wallpaper_platform.lua",
    "apps/dev_tools.lua",
    "apps/statistics.lua",
    "apps/changelog.lua",
    "apps/terminal.app",
    "apps/files.app",
    "apps/settings.app",
    "apps/chat.app",
    "apps/contacts.app",
    "apps/shadownet_messages.app",
    "apps/companies.app",
    "apps/factions.app",
    "apps/packages.app",
    "apps/notes.app",
    "apps/calculator.app",
    "apps/games.app",
    "apps/snake.app",
    "apps/appmanager.app",
    "apps/paint.app",
    "apps/printer.app",
    "apps/browser.app",
    "apps/shadowpaint_pro.app",
    "apps/wallpaper_platform.app",
    "apps/devtools.app",
    "apps/statistics.app",
    "apps/changelog.app",
    "apps/games/.keep",
    "docs/future_projects.md",
    "docs/desktop_editor.md",
    "docs/lock_screensaver.md",
    "docs/update_system.md",
    "docs/changelog_system.md",
    "docs/contacts_system.md",
    "docs/shadownet_architecture.md",
    "docs/developer_tools.md",
    "plugins/example_tools.cfg",
    "data/app_state.cfg",
    "data/app_store.cfg",
    "data/desktop_icons.cfg",
    "data/installed_packages.cfg",
    "data/plugin_state.cfg",
    "data/recovery_state.cfg",
    "data/monitor_layout.cfg",
    "data/settings.cfg",
    "data/contacts.cfg",
    "data/chat_history.cfg",
    "data/lang/de.lua",
    "data/lang/en.lua",
    "data/themes/shadow_dark.cfg",
    "data/themes/kali_inspired.cfg",
    "data/themes/matrix.cfg",
    "data/themes/retro.cfg",
    "data/wallpapers/shadowos.nfp",
    "data/notes/.keep",
    "data/trash/.keep",
    "data/games/.keep",
    "data/paint/.keep",
    "data/changelog/.keep",
    "data/shadownet/.keep",
]

RUNTIME_DIRS = [
    "system",
    "lib",
    "apps",
    "apps/games",
    "docs",
    "plugins",
    "data",
    "data/logs",
    "data/tmp",
    "data/crashes",
    "data/backups",
    "data/snapshots",
    "data/games",
    "data/lang",
    "data/notes",
    "data/paint",
    "data/trash",
    "data/changelog",
    "data/shadownet",
    "data/themes",
    "data/wallpapers",
]

CLEAN_OVERRIDES = {
    "data/settings.cfg": """{
  language = "de",
  ui_scale = "normal",
  username = "user",
  version = "0.1.1",
  developer_mode = false,
  developer_show_debug = false,
  developer_performance_monitor = true,
  developer_tools_visible = true,
  wallpaper = "data/wallpapers/shadowos.nfp",
  network_autostart = false,
  nickname = "Shadow",
  network_status = "offline",
  login_enabled = false,
  hostname = "shadowos",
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
  minecraft_day = 0,
  default_printer = "",
  auto_login = true,
  screensaver_enabled = true,
  screensaver = "matrix",
  screensaver_timeout = 0,
  password = "",
  desktop_auto_arrange = true,
  desktop_icon_spacing = 12,
  desktop_edit_mode = false,
  taskbar_storage = false,
}
""",
    "data/installed_packages.cfg": "{}\n",
    "data/plugin_state.cfg": """{
  example_tools = {
    active = false,
  },
}
""",
    "data/recovery_state.cfg": """{
  last_action = "normal",
  safe_mode = false,
}
""",
    "data/contacts.cfg": "{}\n",
    "data/chat_history.cfg": "{}\n",
}

INSTALLER_HEADER = """-- ShadowOS Vollinstaller
-- Pastebin-Nutzung: pastebin get <code> startup ; reboot
-- Erzeugt ein vollstaendiges lokales ShadowOS und ersetzt sich danach durch den normalen Autostart.

local VERSION = "0.1.1"
local INSTALL_LOG = "data/logs/install.log"

local function println(text)
  print("[ShadowOS Installer] " .. tostring(text))
end

local function dirname(path)
  local dir = fs.getDir(path)
  if dir == "." then
    return ""
  end
  return dir
end

local function ensure_dir(path)
  if path == nil or path == "" then
    return true
  end
  if fs.exists(path) then
    return fs.isDir(path)
  end
  local parent = dirname(path)
  if parent ~= "" then
    ensure_dir(parent)
  end
  fs.makeDir(path)
  return fs.exists(path) and fs.isDir(path)
end

local function write_file(path, content)
  local dir = dirname(path)
  if dir ~= "" then
    ensure_dir(dir)
  end
  local handle = fs.open(path, "w")
  if not handle then
    error("Datei konnte nicht geschrieben werden: " .. path, 0)
  end
  handle.write(content or "")
  handle.close()
end

local function append_log(text)
  ensure_dir("data/logs")
  local handle = fs.open(INSTALL_LOG, "a")
  if handle then
    handle.writeLine("[" .. textutils.formatTime(os.time(), true) .. "] " .. tostring(text))
    handle.close()
  end
end

local function copy_file(source, target)
  local handle = fs.open(source, "r")
  if not handle then
    return false
  end
  local content = handle.readAll() or ""
  handle.close()
  write_file(target, content)
  return true
end

local function copy_tree(source, target)
  if not fs.exists(source) then
    return
  end
  if fs.isDir(source) then
    ensure_dir(target)
    for _, child in ipairs(fs.list(source)) do
      copy_tree(fs.combine(source, child), fs.combine(target, child))
    end
  else
    copy_file(source, target)
  end
end

local function read_file(path)
  local handle = fs.open(path, "r")
  if not handle then
    return nil
  end
  local content = handle.readAll() or ""
  handle.close()
  return content
end

local function read_table(path)
  local content = read_file(path)
  if not content then
    return nil
  end
  local ok, data = pcall(textutils.unserialize, content)
  if ok and type(data) == "table" then
    return data
  end
  return nil
end

local function timestamp()
  return tostring(os.epoch and os.epoch("utc") or math.floor(os.clock() * 100000))
end

local function is_real_timestamp(value)
  return type(value) == "string" and string.match(value, "^%d%d%d%d%-%d%d%-%d%d") ~= nil
end

local function shadow_timestamp()
  local settings = read_table("data/settings.cfg") or {}
  local date = nil
  if fs.exists("system/minecraft_date.lua") then
    local ok_factory, factory = pcall(dofile, "system/minecraft_date.lua")
    if ok_factory and type(factory) == "table" and type(factory.init) == "function" then
      local ok_calendar, calendar = pcall(function()
        return factory.init({
          get = function(_, key)
            return settings[key]
          end,
        })
      end)
      if ok_calendar and type(calendar) == "table" and type(calendar.format) == "function" then
        date = calendar:format()
      end
    end
  end
  if not date then
    date = "Tag " .. tostring(math.floor(tonumber(settings.minecraft_day) or 0))
  end
  return date .. " " .. textutils.formatTime(os.time(), true)
end

local function unique_backup_dir()
  local stamp = "install_" .. timestamp()
  local base = fs.combine("data/backups", stamp)
  local candidate = base
  local index = 1
  while fs.exists(candidate) do
    candidate = base .. "_" .. tostring(index)
    index = index + 1
  end
  return candidate
end

local function unique_snapshot_file(reason)
  local stamp = tostring(reason or "snapshot") .. "_" .. timestamp()
  local base = fs.combine("data/snapshots", stamp .. ".cfg")
  local candidate = base
  local index = 1
  while fs.exists(candidate) do
    candidate = fs.combine("data/snapshots", stamp .. "_" .. tostring(index) .. ".cfg")
    index = index + 1
  end
  return candidate
end

local function backup_existing()
  if not fs.exists("system/kernel.lua") then
    return nil
  end

  local backup_dir = unique_backup_dir()
  ensure_dir(backup_dir)
  local paths = {
    "boot.lua",
    "startup",
    "startup.lua",
    "system",
    "lib",
    "apps",
    "plugins",
    "data/settings.cfg",
    "data/app_state.cfg",
    "data/app_store.cfg",
    "data/desktop_icons.cfg",
    "data/desktop_layout.cfg",
    "data/installed_packages.cfg",
    "data/plugin_state.cfg",
    "data/recovery_state.cfg",
    "data/monitor_layout.cfg",
    "data/update_manifest.cfg",
    "data/contacts.cfg",
    "data/chat_history.cfg",
    "data/logs",
    "data/notes",
    "data/statistics.cfg",
    "data/statistics",
    "data/changelog.cfg",
    "data/changelog",
    "data/shadownet.cfg",
    "data/shadownet",
    "data/network.cfg",
    "data/network",
    "data/public",
    "data/shared",
    "data/themes",
    "data/wallpapers",
    "data/lang",
    "data/paint",
  }
  for _, path in ipairs(paths) do
    if fs.exists(path) then
      copy_tree(path, fs.combine(backup_dir, path))
    end
  end
  append_log("Bestehende Installation gesichert: " .. backup_dir)
  return backup_dir
end

local snapshot_paths = {
  "data/settings.cfg",
  "data/desktop_icons.cfg",
  "data/desktop_layout.cfg",
  "data/app_state.cfg",
  "data/plugin_state.cfg",
  "data/installed_packages.cfg",
  "data/statistics.cfg",
  "data/changelog.cfg",
  "data/contacts.cfg",
  "data/shadownet/metadata.cfg",
  "data/shadownet/profiles.cfg",
  "data/shadownet/messages.cfg",
  "data/shadownet/companies.cfg",
  "data/shadownet/factions.cfg",
  "data/shadownet/permissions.cfg",
  "data/chat_history.cfg",
  "data/monitor_layout.cfg",
  "data/recovery_state.cfg",
}

local preserved_exact = {
  ["data/settings.cfg"] = true,
  ["data/desktop_icons.cfg"] = true,
  ["data/desktop_layout.cfg"] = true,
  ["data/app_state.cfg"] = true,
  ["data/plugin_state.cfg"] = true,
  ["data/installed_packages.cfg"] = true,
  ["data/statistics.cfg"] = true,
  ["data/changelog.cfg"] = true,
  ["data/contacts.cfg"] = true,
  ["data/chat_history.cfg"] = true,
  ["data/monitor_layout.cfg"] = true,
  ["data/recovery_state.cfg"] = true,
}

local preserved_prefixes = {
  "data/logs/",
  "data/backups/",
  "data/snapshots/",
  "data/crashes/",
  "data/tmp/",
  "data/notes/",
  "data/trash/",
  "data/games/",
  "data/paint/",
  "data/statistics/",
  "data/changelog/",
  "data/shadownet/",
  "data/network/",
  "data/public/",
  "data/shared/",
}

local function starts_with(value, prefix)
  return string.sub(value, 1, #prefix) == prefix
end

local function is_preserved_path(path)
  path = tostring(path or "")
  if preserved_exact[path] then
    return true
  end
  for _, prefix in ipairs(preserved_prefixes) do
    if starts_with(path, prefix) then
      return true
    end
  end
  return false
end

local function is_installed()
  return fs.exists("system/kernel.lua") and fs.exists("boot.lua")
end

local function current_version()
  local settings = read_table("data/settings.cfg") or {}
  if settings.version then
    return tostring(settings.version)
  end
  if fs.exists("system/kernel.lua") then
    return "unbekannt"
  end
  return "nicht installiert"
end

local function create_snapshot(reason)
  ensure_dir("data/snapshots")
  local files = {}
  for _, path in ipairs(snapshot_paths) do
    if fs.exists(path) and not fs.isDir(path) then
      files[path] = read_file(path) or ""
    end
  end
  local payload = {
    kind = "installer_snapshot",
    reason = reason or "update",
    version = current_version(),
    created = timestamp(),
    files = files,
  }
  local path = unique_snapshot_file(reason or "update")
  write_file(path, textutils.serialize(payload))
  append_log("Snapshot erstellt: " .. path)
  return path
end

local function restore_backup(backup_dir)
  if not backup_dir or not fs.exists(backup_dir) or not fs.isDir(backup_dir) then
    return false
  end
  for _, child in ipairs(fs.list(backup_dir)) do
    copy_tree(fs.combine(backup_dir, child), child)
  end
  append_log("Backup wiederhergestellt: " .. backup_dir)
  return true
end

local function clean_runtime_paths()
  local paths = {
    "system",
    "lib",
    "apps",
    "plugins",
    "data/themes",
    "data/wallpapers",
    "data/lang",
    "data/paint",
    "boot.lua",
    "startup.lua",
  }
  for _, path in ipairs(paths) do
    if fs.exists(path) then
      fs.delete(path)
    end
  end
end

local function final_startup()
  return [[if shell and shell.run then
  shell.run("/boot.lua")
else
  dofile("boot.lua")
end
]]
end

local function running_from_root_startup()
  if not shell or not shell.getRunningProgram then
    return false
  end
  local running = shell.getRunningProgram() or ""
  local name = fs.getName(running)
  local dir = fs.getDir(running)
  return (name == "startup" or name == "startup.lua") and (dir == "" or dir == ".")
end

local function has_monitor_type(kind)
  if type(kind) == "string" then
    return kind == "monitor"
  end
  if type(kind) == "table" then
    for _, item in ipairs(kind) do
      if item == "monitor" then
        return true
      end
    end
  end
  return false
end

local function list_monitors()
  local result = {}
  if peripheral and peripheral.getNames and peripheral.getType then
    for _, name in ipairs(peripheral.getNames()) do
      local ok, kind = pcall(peripheral.getType, name)
      if ok and has_monitor_type(kind) then
        local width, height = nil, nil
        local monitor = peripheral.wrap(name)
        if monitor and monitor.getSize then
          local ok_size, w, h = pcall(monitor.getSize)
          if ok_size then
            width = w
            height = h
          end
        end
        table.insert(result, {
          id = name,
          width = width,
          height = height,
        })
      end
    end
  end
  table.sort(result, function(a, b)
    return a.id < b.id
  end)
  return result
end

local function choose_monitors()
  local monitors = list_monitors()
  if #monitors == 0 then
    return {}
  end

  println("Angeschlossene Monitore erkannt:")
  for index, monitor in ipairs(monitors) do
    local size = ""
    if monitor.width and monitor.height then
      size = " " .. tostring(monitor.width) .. "x" .. tostring(monitor.height)
    end
    println(tostring(index) .. ": " .. monitor.id .. size)
  end
  println("Setup auf Monitor ausgeben?")
  println("0 = Computer, A = alle, Nummer = Monitor")
  write("> ")
  local choice = string.lower(read() or "")
  if choice == "0" or choice == "n" or choice == "nein" or choice == "" then
    return {}
  end
  if choice == "a" or choice == "alle" then
    local all = {}
    for _, monitor in ipairs(monitors) do
      table.insert(all, monitor.id)
    end
    return all
  end
  local index = tonumber(choice)
  if index and monitors[index] then
    return { monitors[index].id }
  end
  println("Ungueltige Auswahl, Computer-Terminal wird genutzt.")
  return {}
end

local function call_all(targets, method, ...)
  for _, target in ipairs(targets) do
    local fn = target[method]
    if fn then
      pcall(fn, ...)
    end
  end
end

local function make_mirror_terminal(targets)
  local primary = targets[1]
  local proxy = {}
  local text_color = colors.white
  local background_color = colors.black
  local cursor_x, cursor_y = 1, 1

  function proxy.write(text)
    call_all(targets, "write", tostring(text or ""))
  end

  function proxy.blit(text, fg, bg)
    for _, target in ipairs(targets) do
      if target.blit then
        pcall(target.blit, text, fg, bg)
      elseif target.write then
        pcall(target.write, text)
      end
    end
  end

  function proxy.clear()
    call_all(targets, "clear")
  end

  function proxy.clearLine()
    call_all(targets, "clearLine")
  end

  function proxy.getCursorPos()
    return cursor_x, cursor_y
  end

  function proxy.setCursorPos(x, y)
    cursor_x = x
    cursor_y = y
    call_all(targets, "setCursorPos", x, y)
  end

  function proxy.setCursorBlink(blink)
    call_all(targets, "setCursorBlink", blink)
  end

  function proxy.isColor()
    return true
  end

  proxy.isColour = proxy.isColor

  function proxy.getSize()
    if primary and primary.getSize then
      local ok, width, height = pcall(primary.getSize)
      if ok then
        return width, height
      end
    end
    return term.getSize()
  end

  function proxy.scroll(lines)
    call_all(targets, "scroll", lines)
  end

  function proxy.setTextColor(color)
    text_color = color
    call_all(targets, "setTextColor", color)
  end

  proxy.setTextColour = proxy.setTextColor

  function proxy.getTextColor()
    return text_color
  end

  proxy.getTextColour = proxy.getTextColor

  function proxy.setBackgroundColor(color)
    background_color = color
    call_all(targets, "setBackgroundColor", color)
  end

  proxy.setBackgroundColour = proxy.setBackgroundColor

  function proxy.getBackgroundColor()
    return background_color
  end

  proxy.getBackgroundColour = proxy.getBackgroundColor

  return proxy
end

local function apply_installer_display(selected)
  if not selected or #selected == 0 then
    return false
  end
  local targets = {}
  for _, id in ipairs(selected) do
    local monitor = peripheral.wrap(id)
    if monitor then
      if monitor.setTextScale then
        pcall(monitor.setTextScale, 0.5)
      end
      table.insert(targets, monitor)
    end
  end
  if #targets == 0 then
    return false
  end
  if #targets == 1 then
    term.redirect(targets[1])
  else
    term.redirect(make_mirror_terminal(targets))
  end
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.white)
  term.clear()
  term.setCursorPos(1, 1)
  return true
end

local function monitor_layout_content(selected)
  local lines = {
    "{",
    "  roles = {",
  }
  if selected and #selected > 0 then
    table.insert(lines, '    terminal = "unassigned",')
    for _, id in ipairs(selected) do
      table.insert(lines, '    ' .. id .. ' = "desktop",')
    end
  else
    table.insert(lines, '    terminal = "desktop",')
  end
  table.insert(lines, "  },")
  table.insert(lines, "}")
  table.insert(lines, "")
  return table.concat(lines, "\\n")
end

local setup_icons = {
  { id = "terminal", label = "Terminal", app_id = "terminal", symbol = ">" },
  { id = "files", label = "Dateien", app_id = "files", symbol = "#" },
  { id = "settings", label = "Setup", app_id = "settings", symbol = "*" },
  { id = "chat", label = "Chat", app_id = "chat", symbol = "@" },
  { id = "shadownet_messages", label = "Messages", app_id = "shadownet_messages", symbol = "M" },
  { id = "companies", label = "Firmen", app_id = "companies", symbol = "F" },
  { id = "factions", label = "Fraktion", app_id = "factions", symbol = "R" },
  { id = "packages", label = "Pakete", app_id = "packages", symbol = "+" },
  { id = "devtools", label = "Dev", app_id = "devtools", symbol = "D" },
  { id = "notes", label = "Notizen", app_id = "notes", symbol = "N" },
  { id = "calculator", label = "Rechner", app_id = "calculator", symbol = "=" },
  { id = "games", label = "Spiele", app_id = "games", symbol = "G" },
  { id = "appmanager", label = "Apps", app_id = "appmanager", symbol = "A" },
}

local function serialize_value(value)
  if type(value) == "string" then
    return string.format("%q", value)
  elseif type(value) == "boolean" or type(value) == "number" then
    return tostring(value)
  end
  return "nil"
end

local settings_order = {
  "language", "ui_scale", "username", "version", "developer_mode", "developer_show_debug",
  "developer_performance_monitor", "developer_tools_visible", "wallpaper", "taskbar_storage",
  "network_autostart", "nickname", "network_status", "login_enabled", "password", "hostname",
  "theme", "modem_side", "boot_animation", "boot_animation_duration", "shutdown_animation",
  "boot_sound", "shutdown_sound", "lock_sound", "unlock_sound", "system_sound_volume", "auto_redraw_interval", "update_channel",
  "minecraft_day", "default_printer", "auto_login", "screensaver_enabled", "screensaver",
  "screensaver_timeout", "desktop_auto_arrange", "desktop_icon_spacing", "desktop_edit_mode",
}

local function default_settings_values(setup)
  setup = setup or {}
  local sound_enabled = setup.sound_enabled ~= false
  local boot_sound = sound_enabled and setup.boot_sound ~= false
  local shutdown_sound = sound_enabled and setup.shutdown_sound ~= false
  return {
    language = setup.language or "de",
    ui_scale = setup.ui_scale or "normal",
    username = setup.username or "user",
    version = VERSION,
    developer_mode = false,
    developer_show_debug = false,
    developer_performance_monitor = true,
    developer_tools_visible = true,
    taskbar_storage = false,
    wallpaper = setup.wallpaper or "data/wallpapers/shadowos.nfp",
    network_autostart = false,
    nickname = setup.nickname or setup.username or "Shadow",
    network_status = "offline",
    login_enabled = setup.login_enabled == true,
    password = setup.password or "",
    hostname = setup.hostname or "shadowos",
    theme = setup.theme or "shadow_dark",
    modem_side = "",
    boot_animation = setup.boot_animation ~= false,
    boot_animation_duration = 1,
    shutdown_animation = setup.shutdown_animation ~= false,
    boot_sound = boot_sound,
    shutdown_sound = shutdown_sound,
    lock_sound = true,
    unlock_sound = true,
    system_sound_volume = sound_enabled and 1 or 0,
    auto_redraw_interval = 1,
    update_channel = "stable",
    minecraft_day = 0,
    default_printer = "",
    auto_login = setup.login_enabled ~= true,
    screensaver_enabled = setup.screensaver ~= "off",
    screensaver = setup.screensaver == "off" and "logo" or (setup.screensaver or "matrix"),
    screensaver_timeout = 0,
    desktop_auto_arrange = true,
    desktop_icon_spacing = 12,
    desktop_edit_mode = false,
  }
end

local function settings_table_content(values)
  local lines = { "{" }
  for _, key in ipairs(settings_order) do
    table.insert(lines, "  " .. key .. " = " .. serialize_value(values[key]) .. ",")
  end
  table.insert(lines, "}")
  table.insert(lines, "")
  return table.concat(lines, "\\n")
end

local function settings_content(setup)
  return settings_table_content(default_settings_values(setup))
end

local function migrate_settings()
  local existing = read_table("data/settings.cfg") or {}
  local defaults = default_settings_values({})
  local migrated = {}
  for _, key in ipairs(settings_order) do
    if key == "version" then
      migrated[key] = VERSION
    elseif existing[key] ~= nil then
      migrated[key] = existing[key]
    else
      migrated[key] = defaults[key]
    end
  end
  write_file("data/settings.cfg", settings_table_content(migrated))
  append_log("Einstellungen migriert: " .. tostring(existing.version or "unbekannt") .. " -> " .. VERSION)
  return migrated
end

local function migrate_statistics()
  local stats = read_table("data/statistics.cfg") or {}
  if stats.time_basis ~= "shadowos" then
    stats.installed_at = shadow_timestamp()
    if is_real_timestamp(stats.last_boot) then
      stats.last_boot = "unbekannt"
    end
    if is_real_timestamp(stats.last_shutdown) then
      stats.last_shutdown = "unbekannt"
    end
    stats.time_basis = "shadowos"
  end
  if not stats.installed_at or stats.installed_at == "" then
    stats.installed_at = shadow_timestamp()
  end
  stats.last_update = shadow_timestamp()
  stats.update_version = VERSION
  stats.time_basis = "shadowos"
  write_file("data/statistics.cfg", textutils.serialize(stats))
  append_log("Statistik aktualisiert: " .. tostring(stats.last_update))
end

local function migrate_changelog(old_version, new_version, source, report)
  ensure_dir("data/changelog")
  local changelog = read_table("data/changelog.cfg") or {}
  local now = shadow_timestamp()
  changelog.schema_version = 1
  changelog.current_version = tostring(new_version or VERSION)
  changelog.display_version = "ShadowOS Alpha 1.1"
  changelog.build_version = tostring(new_version or VERSION)
  changelog.installed_at = changelog.installed_at or now
  changelog.last_update = now
  changelog.last_seen_version = changelog.last_seen_version or tostring(old_version or new_version or VERSION)
  changelog.pending_whats_new = tostring(old_version or "") ~= tostring(new_version or VERSION)
  changelog.pending_version = changelog.pending_whats_new and tostring(new_version or VERSION) or ""
  if type(changelog.updates) ~= "table" then
    changelog.updates = {}
  end
  if type(changelog.developer_notes) ~= "table" then
    changelog.developer_notes = {}
  end
  table.insert(changelog.updates, {
    from_version = tostring(old_version or "unbekannt"),
    to_version = tostring(new_version or VERSION),
    display_version = "ShadowOS Alpha 1.1",
    installed_at = now,
    source = tostring(source or "installer"),
    changed_count = #(report and report.changed or {}),
    added_count = #(report and report.added or {}),
    removed_count = #(report and report.removed or {}),
    note = source == "install" and "Neuinstallation" or "Installer-" .. tostring(source or "update"),
  })
  write_file("data/changelog.cfg", textutils.serialize(changelog))
  append_log("Changelog aktualisiert: " .. tostring(old_version or "unbekannt") .. " -> " .. tostring(new_version or VERSION))
end

local function desktop_icons_content(selected)
  local filter_enabled = type(selected) == "table" and #selected > 0
  selected = selected or {}
  local enabled = {}
  for _, id in ipairs(selected) do
    enabled[id] = true
  end
  local lines = { "{" }
  local x, y = 2, 5
  for _, icon in ipairs(setup_icons) do
    if not filter_enabled or enabled[icon.id] then
      table.insert(lines, "  {")
      table.insert(lines, "    id = " .. serialize_value(icon.id) .. ",")
      table.insert(lines, "    label = " .. serialize_value(icon.label) .. ",")
      table.insert(lines, "    app_id = " .. serialize_value(icon.app_id) .. ",")
      table.insert(lines, "    x = " .. tostring(x) .. ",")
      table.insert(lines, "    y = " .. tostring(y) .. ",")
      table.insert(lines, "    symbol = " .. serialize_value(icon.symbol) .. ",")
      table.insert(lines, "  },")
      y = y + 3
      if y > 17 then
        y = 5
        x = x + 12
      end
    end
  end
  table.insert(lines, "}")
  table.insert(lines, "")
  return table.concat(lines, "\\n")
end

local function draw_setup(title, lines, buttons)
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.white)
  term.clear()
  term.setCursorPos(2, 1)
  term.setTextColor(colors.cyan)
  term.write("ShadowOS Setup")
  term.setCursorPos(2, 3)
  term.setTextColor(colors.white)
  term.write(title)
  for index, line in ipairs(lines or {}) do
    term.setCursorPos(3, 4 + index)
    term.write(line)
  end
  local _, height = term.getSize()
  local x = 2
  local boxes = {}
  for _, button in ipairs(buttons or {}) do
    local text = "[" .. button.label .. "]"
    term.setCursorPos(x, height - 1)
    term.setBackgroundColor(button.primary and colors.green or colors.gray)
    term.setTextColor(button.primary and colors.black or colors.white)
    term.write(text)
    table.insert(boxes, { id = button.id, x = x, y = height - 1, w = #text })
    x = x + #text + 2
  end
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.white)
  return boxes
end

local function hit_setup_button(boxes, x, y)
  for _, box in ipairs(boxes or {}) do
    if y >= box.y - 1 and y <= box.y + 1 and x >= box.x - 1 and x <= box.x + box.w then
      return box.id
    end
  end
  return nil
end

local function option_step(title, options, current)
  local selected = 1
  for index, option in ipairs(options) do
    if option.value == current then
      selected = index
    end
  end
  while true do
    local lines = {}
    for index, option in ipairs(options) do
      table.insert(lines, (index == selected and "> " or "  ") .. option.label)
    end
    local boxes = draw_setup(title, lines, {
      { id = "back", label = "Zurueck" },
      { id = "next", label = "Weiter", primary = true },
      { id = "cancel", label = "Abbrechen" },
    })
    local event = { os.pullEvent() }
    if event[1] == "key" then
      if event[2] == keys.up then
        selected = math.max(1, selected - 1)
      elseif event[2] == keys.down then
        selected = math.min(#options, selected + 1)
      elseif event[2] == keys.enter then
        return options[selected].value
      elseif event[2] == keys.left then
        return "__back"
      elseif event[2] == keys.escape then
        return "__cancel"
      end
    elseif event[1] == "mouse_click" or event[1] == "monitor_touch" then
      local x = event[3]
      local y = event[4]
      local button = hit_setup_button(boxes, x, y)
      if button == "next" then
        return options[selected].value
      elseif button == "back" then
        return "__back"
      elseif button == "cancel" then
        return "__cancel"
      end
      local row = y - 4
      if row >= 1 and row <= #options then
        selected = row
      end
    end
  end
end

local keyboard_rows = {
  "1234567890",
  "qwertyuiop",
  "asdfghjkl",
  "zxcvbnm.-_",
}

local function keyboard_key(x, y, origin_x, origin_y, compact)
  local row = keyboard_rows[y - origin_y + 1]
  if row then
    local col = x - origin_x + 1
    if col >= 1 and col <= #row then
      return string.sub(row, col, col)
    end
  end
  local by = origin_y + #keyboard_rows + (compact and 0 or 1)
  if y == by then
    if x >= origin_x and x < origin_x + 5 then return "space" end
    if x >= origin_x + 7 and x < origin_x + 11 then return "backspace" end
    if x >= origin_x + 13 and x < origin_x + 18 then return "next" end
    if x >= origin_x + 20 and x < origin_x + 25 then return "cancel" end
  end
  return nil
end

local function text_step(title, current, secret)
  local value = tostring(current or "")
  local origin_x, origin_y = 3, 6
  while true do
    local shown = secret and string.rep("*", #value) or value
    local lines = {
      shown .. "_",
    }
    for _, row in ipairs(keyboard_rows) do
      table.insert(lines, row)
    end
    table.insert(lines, "[spc]  [<-]  [ok]  [esc]")
    local boxes = draw_setup(title, lines, {
      { id = "back", label = "Zurueck" },
      { id = "next", label = "Weiter", primary = true },
      { id = "cancel", label = "Abbrechen" },
    })
    local event = { os.pullEvent() }
    if event[1] == "char" then
      value = value .. tostring(event[2] or "")
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        value = string.sub(value, 1, -2)
      elseif event[2] == keys.enter then
        return value
      elseif event[2] == keys.escape then
        return "__cancel"
      elseif event[2] == keys.left then
        return "__back"
      elseif event[2] == keys.space then
        value = value .. " "
      end
    elseif event[1] == "mouse_click" or event[1] == "monitor_touch" then
      local x, y = event[3], event[4]
      local button = hit_setup_button(boxes, x, y)
      if button == "next" then
        return value
      elseif button == "back" then
        return "__back"
      elseif button == "cancel" then
        return "__cancel"
      end
      local key = keyboard_key(x, y, origin_x, origin_y, true)
      if key == "space" then
        value = value .. " "
      elseif key == "backspace" then
        value = string.sub(value, 1, -2)
      elseif key == "next" then
        return value
      elseif key == "cancel" then
        return "__cancel"
      elseif key then
        value = value .. key
      end
    end
  end
end

local function icon_step(selected)
  selected = selected or {}
  local enabled = {}
  for _, id in ipairs(selected) do
    enabled[id] = true
  end
  for _, icon in ipairs(setup_icons) do
    if enabled[icon.id] == nil then
      enabled[icon.id] = true
    end
  end
  while true do
    local lines = {}
    for _, icon in ipairs(setup_icons) do
      table.insert(lines, (enabled[icon.id] and "[x] " or "[ ] ") .. icon.label)
    end
    local boxes = draw_setup("Desktop-Icons", lines, {
      { id = "back", label = "Zurueck" },
      { id = "next", label = "Weiter", primary = true },
      { id = "cancel", label = "Abbrechen" },
    })
    local event = { os.pullEvent() }
    if event[1] == "key" and event[2] == keys.enter then
      local result = {}
      for _, icon in ipairs(setup_icons) do
        if enabled[icon.id] then
          table.insert(result, icon.id)
        end
      end
      return result
    elseif event[1] == "mouse_click" or event[1] == "monitor_touch" then
      local x, y = event[3], event[4]
      local button = hit_setup_button(boxes, x, y)
      if button == "next" then
        local result = {}
        for _, icon in ipairs(setup_icons) do
          if enabled[icon.id] then
            table.insert(result, icon.id)
          end
        end
        return result
      elseif button == "back" then
        return "__back"
      elseif button == "cancel" then
        return "__cancel"
      end
      local row = y - 4
      if row >= 1 and row <= #setup_icons then
        local id = setup_icons[row].id
        enabled[id] = not enabled[id]
      end
    elseif event[1] == "key" and event[2] == keys.left then
      return "__back"
    elseif event[1] == "key" and event[2] == keys.escape then
      return "__cancel"
    end
  end
end

local function default_setup()
  local icons = {}
  for _, icon in ipairs(setup_icons) do
    table.insert(icons, icon.id)
  end
  return {
    language = "de",
    theme = "shadow_dark",
    wallpaper = "data/wallpapers/shadowos.nfp",
    ui_scale = "normal",
    hostname = "shadowos",
    username = "user",
    nickname = "Shadow",
    login_enabled = false,
    password = "",
    boot_animation = true,
    shutdown_animation = true,
    sound_enabled = true,
    boot_sound = true,
    shutdown_sound = true,
    screensaver = "matrix",
    desktop_icons = icons,
  }
end

local function run_setup_wizard()
  local setup = default_setup()
  if type(_G.SHADOWOS_TEST_SETUP) == "table" then
    for key, value in pairs(_G.SHADOWOS_TEST_SETUP) do
      setup[key] = value
    end
    return setup
  end
  local steps = {
    { key = "language", kind = "option", title = "Sprache", options = { { label = "Deutsch", value = "de" }, { label = "English", value = "en" } } },
    { key = "theme", kind = "option", title = "Theme", options = { { label = "Shadow Dark", value = "shadow_dark" }, { label = "Matrix", value = "matrix" }, { label = "Kali Inspired", value = "kali_inspired" }, { label = "Retro", value = "retro" } } },
    { key = "wallpaper", kind = "option", title = "Wallpaper", options = { { label = "ShadowOS Standard", value = "data/wallpapers/shadowos.nfp" } } },
    { key = "ui_scale", kind = "option", title = "UI-Skalierung", options = { { label = "Klein", value = "small" }, { label = "Normal", value = "normal" }, { label = "Gross", value = "large" } } },
    { key = "hostname", kind = "text", title = "Hostname" },
    { key = "username", kind = "text", title = "Benutzername" },
    { key = "nickname", kind = "text", title = "Anzeigename" },
    { key = "login_enabled", kind = "option", title = "Passwort aktivieren?", options = { { label = "Nein", value = false }, { label = "Ja", value = true } } },
    { key = "password", kind = "password", title = "Passwort" },
    { key = "boot_animation", kind = "option", title = "Startanimation", options = { { label = "Aktiv", value = true }, { label = "Aus", value = false } } },
    { key = "sound_enabled", kind = "option", title = "Sound", options = { { label = "Aktiv", value = true }, { label = "Aus", value = false } } },
    { key = "boot_sound", kind = "option", title = "Boot-Sound", options = { { label = "Aktiv", value = true }, { label = "Aus", value = false } } },
    { key = "shutdown_sound", kind = "option", title = "Shutdown-Sound", options = { { label = "Aktiv", value = true }, { label = "Aus", value = false } } },
    { key = "screensaver", kind = "option", title = "Bildschirmschoner", options = { { label = "Matrix-Rain", value = "matrix" }, { label = "Starfield", value = "starfield" }, { label = "ShadowOS Logo", value = "logo" }, { label = "Aus", value = "off" } } },
    { key = "desktop_icons", kind = "icons", title = "Desktop-Icons" },
  }
  local index = 1
  while index <= #steps do
    local step = steps[index]
    if step.key == "password" and setup.login_enabled ~= true then
      setup.password = ""
      index = index + 1
    else
      local result
      if step.kind == "option" then
        result = option_step(step.title, step.options, setup[step.key])
      elseif step.kind == "text" then
        result = text_step(step.title, setup[step.key])
      elseif step.kind == "password" then
        result = text_step(step.title, setup[step.key], true)
      elseif step.kind == "icons" then
        result = icon_step(setup.desktop_icons)
      end
      if result == "__back" then
        index = math.max(1, index - 1)
      elseif result == "__cancel" then
        return setup
      else
        setup[step.key] = result
        index = index + 1
      end
    end
  end
  return setup
end

local function draw_reboot_button()
  local width, height = term.getSize()
  local button = {
    text = " Neustart ",
    w = 11,
    h = 3,
  }
  button.x = math.max(1, math.floor((width - button.w) / 2) + 1)
  button.y = math.max(1, height - 5)

  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.lime)
  term.clear()
  term.setCursorPos(math.max(1, math.floor((width - 25) / 2) + 1), math.max(2, math.floor(height / 2) - 3))
  term.write("ShadowOS installiert.")
  term.setTextColor(colors.white)
  term.setCursorPos(math.max(1, math.floor((width - 30) / 2) + 1), math.max(3, math.floor(height / 2) - 2))
  term.write("Klicke zum Neustart.")

  term.setBackgroundColor(colors.green)
  term.setTextColor(colors.black)
  for row = 0, button.h - 1 do
    term.setCursorPos(button.x, button.y + row)
    term.write(string.rep(" ", button.w))
  end
  term.setCursorPos(button.x + 1, button.y + 1)
  term.write(button.text)
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.white)
  return button
end

local function wait_for_reboot_button()
  local button = draw_reboot_button()
  while true do
    local event = { os.pullEvent() }
    if event[1] == "key" and event[2] == keys.enter then
      os.reboot()
    elseif event[1] == "mouse_click" then
      local x = event[3]
      local y = event[4]
      if x >= button.x and x < button.x + button.w and y >= button.y and y < button.y + button.h then
        os.reboot()
      end
    elseif event[1] == "monitor_touch" then
      local x = event[3]
      local y = event[4]
      if x >= button.x and x < button.x + button.w and y >= button.y and y < button.y + button.h then
        os.reboot()
      end
    end
  end
end

local function manifest_path()
  return "data/update_manifest.cfg"
end

local function file_map()
  local map = {}
  for _, file in ipairs(FILES or {}) do
    map[file.path] = file
  end
  return map
end

local function read_manifest()
  local data = read_table(manifest_path())
  if type(data) == "table" and type(data.files) == "table" then
    return data
  end
  return { version = "unbekannt", files = {} }
end

local function write_manifest()
  local files = {}
  for _, file in ipairs(FILES or {}) do
    if not is_preserved_path(file.path) then
      files[file.path] = true
    end
  end
  write_file(manifest_path(), textutils.serialize({
    version = VERSION,
    created = timestamp(),
    files = files,
  }))
end

local function sorted_keys(map)
  local result = {}
  for key in pairs(map or {}) do
    table.insert(result, key)
  end
  table.sort(result)
  return result
end

local function collect_change_report(clean_removed)
  local report = {
    old_version = current_version(),
    new_version = VERSION,
    changed = {},
    added = {},
    removed = {},
  }
  local old_manifest = read_manifest()
  local current_files = file_map()

  for _, file in ipairs(FILES or {}) do
    if not is_preserved_path(file.path) then
      local current = read_file(file.path)
      if current == nil then
        table.insert(report.added, file.path)
      elseif current ~= file.content then
        table.insert(report.changed, file.path)
      end
    end
  end

  if clean_removed then
    for path in pairs(old_manifest.files or {}) do
      if not current_files[path] and not is_preserved_path(path) and fs.exists(path) then
        table.insert(report.removed, path)
      end
    end
  end

  table.sort(report.changed)
  table.sort(report.added)
  table.sort(report.removed)
  return report
end

local function print_limited_list(title, list)
  println(title .. ": " .. tostring(#list))
  for index, path in ipairs(list) do
    if index <= 12 then
      println("  " .. path)
    elseif index == 13 then
      println("  ...")
      break
    end
  end
end

local function print_change_report(report)
  println("Alte Version: " .. tostring(report.old_version))
  println("Neue Version: " .. tostring(report.new_version))
  print_limited_list("Geaenderte Dateien", report.changed)
  print_limited_list("Neue Dateien", report.added)
  print_limited_list("Entfernte Dateien", report.removed)
  append_log(
    "Update-Bericht: alt=" .. tostring(report.old_version)
      .. " neu=" .. tostring(report.new_version)
      .. " geaendert=" .. tostring(#report.changed)
      .. " neu=" .. tostring(#report.added)
      .. " entfernt=" .. tostring(#report.removed)
  )
end

local function remove_obsolete_files(report)
  for _, path in ipairs(report.removed or {}) do
    if not is_preserved_path(path) and fs.exists(path) and not fs.isDir(path) then
      fs.delete(path)
      append_log("Veraltete Datei entfernt: " .. path)
    end
  end
end

local function write_runtime_files(mode)
  for _, dir in ipairs(DIRS) do
    ensure_dir(dir)
  end
  for index, file in ipairs(FILES) do
    local preserved = is_preserved_path(file.path)
    if mode == "install" or not preserved or not fs.exists(file.path) then
      write_file(file.path, file.content)
    end
    if index % 10 == 0 then
      println("Dateien verarbeitet: " .. tostring(index) .. "/" .. tostring(#FILES))
    end
  end
  local startup_content = final_startup()
  write_file("startup", startup_content)
  write_file("startup.lua", startup_content)
  write_manifest()
end

local function verify_required()
  local missing = {}
  for _, path in ipairs(REQUIRED) do
    if not fs.exists(path) then
      table.insert(missing, path)
    end
  end
  if #missing > 0 then
    term.setTextColor(colors.red)
    println("ShadowOS unvollstaendig.")
    for _, path in ipairs(missing) do
      println("Fehlt: " .. path)
    end
    term.setTextColor(colors.white)
    return false
  end
  return true
end

local function choose_operation(installed)
  if not installed then
    return "install"
  end
  if type(_G.SHADOWOS_INSTALLER_MODE) == "string" then
    return _G.SHADOWOS_INSTALLER_MODE
  end
  return option_step("ShadowOS ist bereits installiert", {
    { label = "ShadowOS aktualisieren", value = "update" },
    { label = "ShadowOS reparieren", value = "repair" },
    { label = "ShadowOS neu installieren", value = "install" },
  }, "update")
end

local function install_fresh(selected_monitors)
  clean_runtime_paths()
  write_runtime_files("install")
  write_file("data/monitor_layout.cfg", monitor_layout_content(selected_monitors))

  local setup = run_setup_wizard()
  write_file("data/settings.cfg", settings_content(setup))
  write_file("data/desktop_icons.cfg", desktop_icons_content(setup.desktop_icons))
  migrate_statistics()
  migrate_changelog("nicht installiert", VERSION, "install", {
    added = {},
    changed = {},
    removed = {},
  })
  append_log("Setup abgeschlossen: " .. tostring(setup.language) .. " " .. tostring(setup.theme))
  append_log("ShadowOS installiert. Dateien: " .. tostring(#FILES))

  return verify_required()
end

local function update_existing(mode)
  local report = collect_change_report(mode == "update")
  print_change_report(report)
  write_runtime_files(mode)
  migrate_settings()
  migrate_statistics()
  migrate_changelog(report.old_version, VERSION, mode, report)
  if mode == "update" then
    remove_obsolete_files(report)
  end
  write_manifest()
  append_log((mode == "repair" and "ShadowOS repariert." or "ShadowOS aktualisiert.") .. " Dateien: " .. tostring(#FILES))
  return verify_required()
end
"""


INSTALLER_FOOTER = """
local last_backup_dir = nil
local last_snapshot_path = nil

local function install()
  local selected_monitors = choose_monitors()
  local installer_on_monitor = apply_installer_display(selected_monitors)
  local installed = is_installed()
  local operation = choose_operation(installed)
  if operation == "reinstall" then
    operation = "install"
  end

  term.setTextColor(colors.cyan)
  if operation == "update" then
    println("ShadowOS Update startet.")
  elseif operation == "repair" then
    println("ShadowOS Reparatur startet.")
  else
    println("ShadowOS Vollinstallation startet.")
  end
  term.setTextColor(colors.white)
  println("Aktuelle Version: " .. current_version())
  println("Installer-Version: " .. VERSION)
  if installer_on_monitor then
    println("Setup-Ausgabe auf Monitor: " .. table.concat(selected_monitors, ","))
  end

  ensure_dir("data/logs")
  if installed then
    last_snapshot_path = create_snapshot(operation)
    if last_snapshot_path then
      println("Snapshot erstellt: /" .. last_snapshot_path)
    end
    last_backup_dir = backup_existing()
    if last_backup_dir then
      println("Backup erstellt: /" .. last_backup_dir)
    end
  end

  local success = false
  if operation == "update" or operation == "repair" then
    success = update_existing(operation)
  elseif operation == "install" then
    success = install_fresh(selected_monitors)
  else
    error("Unbekannter Installationsmodus: " .. tostring(operation), 0)
  end

  if not success then
    return false
  end

  term.setTextColor(colors.lime)
  if operation == "update" then
    println("Update erfolgreich.")
  elseif operation == "repair" then
    println("Reparatur erfolgreich.")
  else
    println("Installation erfolgreich.")
  end
  term.setTextColor(colors.white)
  println("ShadowOS ist jetzt lokal bereit.")
  return true
end

local ok, err = xpcall(install, debug.traceback)
if not ok then
  term.setTextColor(colors.red)
  println("FEHLER:")
  print(err)
  term.setTextColor(colors.white)
  pcall(append_log, "Installationsfehler: " .. tostring(err))
  if last_backup_dir then
    println("Backup verfuegbar: /" .. tostring(last_backup_dir))
    if _G.SHADOWOS_AUTO_RESTORE_ON_FAIL == true then
      if restore_backup(last_backup_dir) then
        println("Backup automatisch wiederhergestellt.")
      else
        println("Automatische Wiederherstellung fehlgeschlagen.")
      end
    else
      println("Wiederherstellung moeglich ueber Backup-Pfad.")
    end
  end
  return
end

if running_from_root_startup() then
  wait_for_reboot_button()
else
  println("Zum Starten bitte reboot ausfuehren.")
  if os.shutdown then
    os.shutdown()
  end
end
"""


def long_bracket(text: str) -> str:
    for level in range(0, 20):
        eq = "=" * level
        close = f"]{eq}]"
        if close not in text:
            return f"[{eq}[\n{text}]{eq}]"
    raise ValueError("No Lua long-bracket delimiter available")


def read_file(path: str) -> str:
    if path in CLEAN_OVERRIDES:
        return CLEAN_OVERRIDES[path]
    content = (ROOT / path).read_text(encoding="utf-8")
    return content.replace("\r\n", "\n").replace("\r", "\n")


def lua_string(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def build() -> None:
    missing = [path for path in RUNTIME_FILES if path not in CLEAN_OVERRIDES and not (ROOT / path).is_file()]
    if missing:
        raise SystemExit("Missing runtime files: " + ", ".join(missing))

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)

    lines: list[str] = [INSTALLER_HEADER]
    lines.append("DIRS = {")
    for directory in RUNTIME_DIRS:
        lines.append(f"  {lua_string(directory)},")
    lines.append("}\n")

    lines.append("REQUIRED = {")
    for path in [
        "boot.lua",
        "startup",
        "startup.lua",
        "system/kernel.lua",
        "lib/shadow_api.lua",
        "apps/terminal.lua",
        "apps/files.app",
        "data/themes/shadow_dark.cfg",
        "data/wallpapers/shadowos.nfp",
    ]:
        lines.append(f"  {lua_string(path)},")
    lines.append("}\n")

    lines.append("FILES = {")
    for path in RUNTIME_FILES:
        content = read_file(path)
        lines.append("  {")
        lines.append(f"    path = {lua_string(path)},")
        lines.append(f"    content = {long_bracket(content)},")
        lines.append("  },")
    lines.append("}\n")
    lines.append(INSTALLER_FOOTER)

    installer = "\n".join(lines)
    OUTPUT.parent.mkdir(exist_ok=True)
    LEGACY_OUTPUT.parent.mkdir(exist_ok=True)
    OUTPUT.write_text(installer, encoding="utf-8", newline="\n")
    LEGACY_OUTPUT.write_text(installer, encoding="utf-8", newline="\n")

    print(f"Wrote {OUTPUT}")
    print(f"Wrote {LEGACY_OUTPUT}")
    print(f"Runtime files: {len(RUNTIME_FILES)}")
    print(f"Installer bytes: {OUTPUT.stat().st_size}")


if __name__ == "__main__":
    build()
