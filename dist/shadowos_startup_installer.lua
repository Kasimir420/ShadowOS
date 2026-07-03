-- ShadowOS Vollinstaller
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
  return table.concat(lines, "\n")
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
  return table.concat(lines, "\n")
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
  return table.concat(lines, "\n")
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

DIRS = {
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
}

REQUIRED = {
  "boot.lua",
  "startup",
  "startup.lua",
  "system/kernel.lua",
  "lib/shadow_api.lua",
  "apps/terminal.lua",
  "apps/files.app",
  "data/themes/shadow_dark.cfg",
  "data/wallpapers/shadowos.nfp",
}

FILES = {
  {
    path = "boot.lua",
    content = [[
local function detect_root()
  if shell and shell.getRunningProgram then
    local running = shell.getRunningProgram()
    if running and running ~= "" then
      local dir = fs.getDir(running)
      if dir == "." then
        dir = ""
      end
      if fs.exists(fs.combine(dir, "system/kernel.lua")) then
        return dir
      end
    end
  end

  if fs.exists("system/kernel.lua") then
    return ""
  end

  if fs.exists("shadowos/system/kernel.lua") then
    return "shadowos"
  end

  return ""
end

local root = detect_root()
local kernel_path = fs.combine(root, "system/kernel.lua")

if not fs.exists(kernel_path) then
  print("ShadowOS Startfehler: Kernel nicht gefunden.")
  return
end

local ok, err = xpcall(function()
  local kernel = dofile(kernel_path)
  kernel.boot({
    root = root,
    autorun = true,
  })
end, debug.traceback)

if not ok then
  term.setTextColor(colors.red)
  print("ShadowOS Startfehler:")
  term.setTextColor(colors.white)
  print(err)
end
]],
  },
  {
    path = "startup.lua",
    content = [[
if shell and shell.run then
  shell.run("/boot.lua")
else
  dofile("boot.lua")
end
]],
  },
  {
    path = "README.md",
    content = [[
# ShadowOS

ShadowOS ist ein Desktop-Betriebssystem fuer ComputerCraft / CC:Tweaked Advanced Computers.

Aktuelle interne Version: `ShadowOS Alpha 1.1` (`0.1.1`).

## Installation

Kopiere den Projektinhalt auf einen Advanced Computer oder mounte den Projektordner in CraftOS-PC.

Pastebin-Installation fuer Minecraft / CC:Tweaked:

```text
pastebin get <code> startup
reboot
```

Der Pastebin-Code muss auf den Inhalt von `/dist/shadowos_startup_installer.lua` zeigen. Der Installer erstellt ShadowOS vollstaendig lokal und ersetzt sich danach durch den normalen Autostart. Wenn Monitore angeschlossen sind, erkennt der Installer sie automatisch und fragt, ob das Setup auf dem Computer-Terminal, auf einem Monitor oder auf allen Monitoren angezeigt werden soll. Ausgewaehlte Monitore werden dauerhaft als ShadowOS-Desktop-Ziel in `/data/monitor_layout.cfg` gespeichert.

Bei einer bestehenden ShadowOS-Installation unterscheidet der Installer zwischen Aktualisieren, Reparieren und Neuinstallieren. Update und Reparatur erhalten Benutzerdaten wie Sprache, Theme, Wallpaper, Hostname, Benutzername, Passwort, Desktop-Layout, Kontakte, Notizen, Logs, Statistik-, Changelog- und zukuenftige ShadowNet-Daten. Vor Update/Reparatur wird ein Snapshot und ein Backup erstellt. Details stehen in `/docs/update_system.md`.

Fuer bestehende Installationen gibt es zusaetzlich das eigenstaendige Update-Paket `/dist/shadowos_update.lua`. Es kann auf einen ShadowOS-Computer kopiert und dort direkt ausgefuehrt werden, ohne die Ersteinrichtung erneut zu starten. Details stehen in `/docs/update_package.md`.

Wichtige Startdateien:

```text
/startup.lua
/boot.lua
```

## Start

In CraftOS-PC kann Phase 1 ueber den Bootloader gestartet werden:

```text
boot.lua
```

Fuer lokale Tests wird CraftOS-PC mit einem projektinternen Datenverzeichnis gestartet.

## Bedienung

Das MVP enthaelt:

```text
Desktop
Taskleiste
Startmenue
Fenster-System
Terminal
Dateimanager
Einstellungen
Chat-Basis
Logging
```

## Desktop-Editor

Der Desktop kann ueber `Einstellungen -> Desktop-Einstellungen` angepasst werden. Icons lassen sich frei verschieben, Layouts speichern/laden, zuruecksetzen und automatisch sortieren. Details stehen in `/docs/desktop_editor.md`.

Phase 2 ergaenzt:

```text
Themes
Wallpaper
Desktop-Icons
Benachrichtigungen
bessere Fenster
Redraw-System
```

Phase 3 ergaenzt:

```text
Netzwerk-Manager
Modem-Erkennung
Paketvalidierung
Discovery
Ping
Kontakte
Direktnachrichten
Gruppenchat
Chatverlauf
Online-Status
```

Phase 4 ergaenzt:

```text
App-Metadaten
App-Aktivierung und Deaktivierung
Package Manager
lokaler App Store
Plugin-System
vorbereitete Rechte-Struktur
```

Phase 5 ergaenzt:

```text
Crash Reports
Backups
Snapshots vor kritischen Aktionen
Safe Mode
Recovery-Optionen
Entwicklerwerkzeuge
```

Phase 6 ergaenzt:

```text
Performance-Diagnose
Multi-Monitor-Vorbereitung
automatische Peripheral-Erkennung
Monitor- und Druckererkennung in Einstellungen
Monitor-Layout-Datei
Resize-Stabilisierung fuer Fenster
Dev-Tools-Polish
finale Regressionstests
```

Das Startmenue oeffnet Apps. Fenster koennen fokussiert, minimiert und geschlossen werden.
Desktop-Icons starten Apps direkt. Die Einstellungen-App kann Theme und Wallpaper wechseln.
Die Chat-App unterstuetzt `/contacts`, `/discover`, `/net`, `/to <id> <text>` und `/g <raum> <text>`.
Die Paket-App verwaltet lokale Store-Pakete, installierte Apps und Plugins.
Die Dev-Tools-App zeigt Diagnoseinformationen zu Safe Mode, Backups, Crash Reports, Events und Prozessen.
Performance- und Monitorstatus sind ueber Dev Tools, Terminal und die ShadowOS-API abrufbar.
In den Einstellungen kann ueber `Displays` oder `Peripherie` die Geraeteansicht geoeffnet werden. Angeschlossene Monitore, Drucker und weitere Peripherals werden automatisch erkannt; Monitorrollen koennen per Klick gewechselt werden.
Uhrzeit, Minecraft-Datum und Status werden automatisch neu gezeichnet. Boot-Animation, Shutdown-Animation und Auto-Redraw-Intervall sind in den Einstellungen hinterlegt.

Aktuelle Erweiterungsrunde:

```text
Monitor-Fenster koennen per zweitem Monitor-Touch verschoben werden
Startmenue enthaelt ShadowOS verlassen fuer Rueckkehr zur CraftOS-Shell
Bootanimation mit einstellbarer Dauer und Vorschau
optionale Boot-/Shutdown-Sounds ueber Speaker
Spiele-Bereich als vorbereitete App und Ordnerstruktur
Notizen-App mit einzelnen Dateien unter /data/notes/
Papierkorb fuer Dateien unter /data/trash/
anklickbare Taskleisten-Uhr mit Systeminfo-Popup
sicherer Rechner fuer Grundrechenarten
Wallpaper-Auswahl in den Einstellungen
erweiterte Systeminformationen
vorbereiteter Update-Kanal stable/beta/developer
Sperrbildschirm mit Passwort-Unterstuetzung
Bildschirmschoner Matrix-Rain, Starfield und ShadowOS Logo
Bildschirmschoner-Timeout Nie/1/5/10/30 Minuten
Monitor-Touch-Unterstuetzung fuer Sperrbildschirm und Bildschirmschoner
```

Alpha 1.1 ergaenzt:

```text
Sprachsystem mit /data/lang/de.lua und /data/lang/en.lua
Spracheinstellung Deutsch/Englisch mit dauerhafter Speicherung
UI-Skalierung klein/normal/gross
Minecraft-Datum ab 01.01.2000 mit einstellbarem MC-Tag
vereinfachtes Startmenue mit Systemaktionen, Settings und App-Manager
App-Manager mit Suche, Kategorien, Filter und Desktop-Icon-Schalter
Snake als eigenstaendige Spiel-App unter /apps/games/snake.lua
Paint-App mit .nfp-Speichern, Laden und Als-Wallpaper-setzen
Drucker-App mit Erkennung, Standarddrucker, Text- und Dateidruck
erweitertes Wallpaper-System mit Auswahl, Vorschau und Standard-Wiederherstellung
Platzhalter fuer Browser, ShadowPaint Pro und Wallpaper-Plattform
```

## Entwicklung

Kernmodule liegen unter:

```text
/system
/lib
```

Apps liegen unter:

```text
/apps
```

Apps sollen ueber die oeffentliche ShadowOS-API arbeiten und nicht direkt auf Kernel-Interna zugreifen.

## Tests

Phase-1-Tests:

```text
/tools/project_validator.py
/tests/craftos/phase1_smoke.lua
```

Phase-2-Tests:

```text
/tests/craftos/phase2_smoke.lua
```

Phase-3-Tests:

```text
/tests/craftos/phase3_smoke.lua
```

Phase-4-Tests:

```text
/tests/craftos/phase4_smoke.lua
```

Phase-5-Tests:

```text
/tests/craftos/phase5_smoke.lua
```

Phase-6-Tests:

```text
/tests/craftos/phase6_smoke.lua
```

Display-/Installer-Erweiterungen:

```text
/tests/craftos/display_animation_smoke.lua
/tests/craftos/installer_monitor_choice_smoke.lua
/tests/craftos/installer_reboot_button_startup.lua
/tests/craftos/feature_round_smoke.lua
/tests/craftos/language_apps_smoke.lua
/tests/craftos/setup_touch_round_smoke.lua
```

## Bekannte Einschraenkungen

Recovery und Backups arbeiten lokal mit definierten Dateien und App-Zustand, aber noch nicht als vollstaendiges Systemabbild. Safe Mode reduziert Apps, Autostarts und Plugins, ersetzt aber keine harte Sandbox. Multi-Monitor erkennt Monitor-Peripherals und kann ShadowOS auf ausgewaehlte Desktop-Monitore ausgeben; mehrere Desktop-Monitore werden aktuell gespiegelt und noch nicht als getrennte Arbeitsflaechen betrieben. Monitor-Fensterdrag nutzt auf Monitoren eine Zweitouch-Bedienung: Titel antippen, Zielposition antippen. Drucker werden erkannt und koennen ueber die Drucker-App genutzt werden, benoetigen aber echte CC:Tweaked-Drucker mit Papier und Tinte. Netzwerkkommunikation benoetigt in echter Nutzung ein verfuegbares Modem. Das Rechte-System validiert Metadaten, setzt Rechte aber noch nicht hart zur Laufzeit durch.
]],
  },
  {
    path = "system/kernel.lua",
    content = [[
local kernel_module = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function safe_make_dir(path)
  if not path or path == "" or path == "." then
    return true
  end
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    safe_make_dir(parent)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path) and safe_is_dir(path)
end

local function safe_list(path)
  if not safe_exists(path) or not safe_is_dir(path) then
    return {}
  end
  local ok, result = pcall(fs.list, path)
  if ok and type(result) == "table" then
    return result
  end
  return {}
end

local function safe_delete(path)
  if not safe_exists(path) then
    return true
  end
  local ok = pcall(fs.delete, path)
  return ok
end

local function storage_number(method, path)
  if not fs[method] then
    return "unbekannt"
  end
  local ok, value = pcall(fs[method], path)
  if ok and type(value) == "number" then
    return value
  end
  return "unbekannt"
end

local function is_input_event(event)
  if not event then
    return false
  end
  local name = event[1]
  return name == "key"
    or name == "char"
    or name == "mouse_click"
    or name == "mouse_drag"
    or name == "mouse_up"
    or name == "monitor_touch"
    or name == "paste"
end

local function center_text(y, text, fg, bg)
  local width = term.getSize()
  text = tostring(text or "")
  term.setBackgroundColor(bg or colors.black)
  term.setTextColor(fg or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

local function normalize_password(value)
  value = tostring(value or "")
  value = string.gsub(value, "%c", "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

function kernel_module.boot(options)
  options = options or {}

  local self = {
    name = "ShadowOS",
    version = "0.1.1",
    display_version = "ShadowOS Alpha 1.1",
    root = options.root or "",
    modules = {},
    running = false,
    test_mode = options.test_mode or false,
    storage_status = nil,
    locked = false,
    screensaver_active = false,
    screensaver_reason = "",
    last_input_at = os.clock(),
    unlock_buffer = "",
    lock_message = "",
    lock_message_until = 0,
    lock_flash_until = 0,
    lock_flash_timer = nil,
  }

  function self:path(path)
    return combine(self.root, path)
  end

  function self:load(path)
    if self.modules[path] then
      return self.modules[path]
    end
    local full_path = self:path(path)
    if not fs.exists(full_path) then
      error("Modul nicht gefunden: " .. full_path, 2)
    end
    local module = dofile(full_path)
    self.modules[path] = module
    return module
  end

  function self:check_storage()
    local probe = self.root ~= "" and self.root or "/"
    local free_space = storage_number("getFreeSpace", probe)
    local capacity = storage_number("getCapacity", probe)
    local low_space = type(free_space) == "number" and free_space <= 32768
    return {
      free_space = free_space,
      capacity = capacity,
      low_space = low_space,
      warning = low_space and "Speicher fast voll" or nil,
    }
  end

  function self:cleanup_tmp()
    local tmp_dir = self:path("data/tmp")
    local deleted = 0
    if safe_exists(tmp_dir) and not safe_is_dir(tmp_dir) then
      safe_delete(tmp_dir)
    end
    safe_make_dir(tmp_dir)
    for _, child in ipairs(safe_list(tmp_dir)) do
      if safe_delete(fs.combine(tmp_dir, child)) then
        deleted = deleted + 1
      end
    end
    return deleted
  end

  local logger_factory = self:load("system/logger.lua")
  self.logger = logger_factory.init(self.root)
  self.storage_status = self:check_storage()
  self.storage_status.tmp_deleted = self:cleanup_tmp()
  local refreshed_storage = self:check_storage()
  refreshed_storage.tmp_deleted = self.storage_status.tmp_deleted
  self.storage_status = refreshed_storage
  self.logger:boot("ShadowOS Boot startet.")

  local crash_factory = self:load("system/crash_reporter.lua")
  self.crashes = crash_factory.init(self.root, self.logger)

  local backup_factory = self:load("system/backup_manager.lua")
  self.backups = backup_factory.init(self.root, self.logger)

  local permission_factory = self:load("system/permission_manager.lua")
  self.permissions = permission_factory.init(self.logger)

  local settings_factory = self:load("system/settings.lua")
  self.settings = settings_factory.init(self.root, self.logger)

  local language_factory = self:load("system/language_manager.lua")
  self.language = language_factory.init(self.root, self.settings, self.logger)

  local recovery_factory = self:load("system/recovery_manager.lua")
  self.recovery = recovery_factory.init(self.root, self.settings, self.backups, self.logger)
  self.safe_mode = options.safe_mode == true or self.recovery:is_safe_mode()

  local theme_factory = self:load("system/theme_manager.lua")
  self.theme = theme_factory.init(self.root, self.settings, self.logger)

  local wallpaper_factory = self:load("system/wallpaper_manager.lua")
  self.wallpaper = wallpaper_factory.init(self.root, self.settings, self.logger)

  local icons_factory = self:load("system/desktop_icons.lua")
  self.desktop_icons = icons_factory.init(self.root, self.logger)

  local bus_factory = self:load("system/message_bus.lua")
  self.bus = bus_factory.init(self.logger)

  local contacts_factory = self:load("system/contact_manager.lua")
  self.contacts = contacts_factory.init(self.root, self.logger)

  local shadownet_factory = self:load("system/shadownet_manager.lua")
  self.shadownet = shadownet_factory.init(self.root, self.contacts, self.logger)

  local chat_history_factory = self:load("system/chat_history.lua")
  self.chat_history = chat_history_factory.init(self.root, self.logger)

  local notification_factory = self:load("system/notification_center.lua")
  self.notifications = notification_factory.init(self.logger)

  local performance_factory = self:load("system/performance_manager.lua")
  self.performance = performance_factory.init(self.logger)

  local peripheral_factory = self:load("system/peripheral_manager.lua")
  self.peripherals = peripheral_factory.init(self.logger)

  local sound_factory = self:load("system/sound_manager.lua")
  self.sounds = sound_factory.init(self.settings, self.logger)

  local printer_factory = self:load("system/printer_manager.lua")
  self.printers = printer_factory.init(self.settings, self.sounds, self.logger)

  local monitor_factory = self:load("system/monitor_manager.lua")
  self.monitors = monitor_factory.init(self.root, self.settings, self.logger)

  local display_factory = self:load("system/display_manager.lua")
  self.display = display_factory.init(self.logger)
  self.display:apply(self.monitors:desktop_targets())

  local redraw_factory = self:load("system/redraw_manager.lua")
  self.redraw = redraw_factory.init(self.logger)

  local animation_factory = self:load("system/animation_manager.lua")
  self.animations = animation_factory.init(self.logger)

  local screensaver_factory = self:load("system/screensaver_manager.lua")
  self.screensavers = screensaver_factory.init(self.settings, self.logger)

  local keyboard_factory = self:load("system/on_screen_keyboard.lua")
  self.keyboard = keyboard_factory.init(self.logger)

  local trash_factory = self:load("system/trash_manager.lua")
  self.trash = trash_factory.init(self.root, self.logger)

  local minecraft_date_factory = self:load("system/minecraft_date.lua")
  self.minecraft_date = minecraft_date_factory.init(self.settings)

  local network_factory = self:load("system/network_manager.lua")
  self.network = network_factory.init(self.settings, self.contacts, self.chat_history, self.bus, self.logger)

  local app_manager_factory = self:load("system/app_manager.lua")
  self.app_manager = app_manager_factory.init(self.root, self.permissions, self.logger, self.settings)

  local store_factory = self:load("system/app_store.lua")
  self.app_store = store_factory.init(self.root, self.logger)

  local package_factory = self:load("system/package_manager.lua")
  self.package_manager = package_factory.init(self.root, self.app_store, self.app_manager, self.logger)

  local plugin_factory = self:load("system/plugin_manager.lua")
  self.plugins = plugin_factory.init(self.root, self.app_manager, self.logger, self.safe_mode)

  local process_factory = self:load("system/process_manager.lua")
  self.process_manager = process_factory.init(self.logger)

  local statistics_factory = self:load("system/statistics_manager.lua")
  self.statistics = statistics_factory.init(self)

  local changelog_factory = self:load("system/changelog_manager.lua")
  self.changelog = changelog_factory.init(self)

  local api_factory = self:load("lib/shadow_api.lua")
  self.api = api_factory.create(self)
  _G.shadow = self.api

  if self.storage_status and self.storage_status.low_space and not self.test_mode then
    self.api.notify("Speicher fast voll")
  end

  local window_factory = self:load("system/window_manager.lua")
  self.window_manager = window_factory.init(self)

  local desktop_factory = self:load("system/desktop.lua")
  self.desktop = desktop_factory.init(self)

  if self.settings:get("desktop_auto_arrange") ~= false then
    local width, height = term.getSize()
    self.desktop_icons:arrange(width, height, self.settings:get("desktop_icon_spacing"))
  end

  local developer_factory = self:load("system/developer_tools.lua")
  self.developer = developer_factory.init(self)

  if self.statistics and self.statistics.record_boot then
    self.statistics:record_boot()
  end

  self.bus:subscribe("kernel", "chat:message", function(payload)
    if payload and payload.direction == "in" then
      self.api.notify("Neue Nachricht von " .. tostring(payload.sender or payload.peerId))
    end
    self.redraw:mark("chat_message")
  end)

  self.bus:subscribe("kernel", "network:contact", function(payload)
    if payload and payload.nickname then
      self.api.notify("Kontakt online: " .. tostring(payload.nickname))
    end
    self.redraw:mark("network_contact")
  end)

  function self:list_apps(category)
    local result = {}
    for _, app in ipairs(self.app_manager:list(false)) do
      local app_category = app.category or "main"
      if (not category or app_category == category) and (not self.safe_mode or app.id == "terminal" or app.id == "files") then
      table.insert(result, {
        id = app.id,
        name = self.language:app_name(app),
        icon = app.icon,
        active = app.active,
        category = app_category,
      })
      end
    end
    return result
  end

  function self:load_app(app)
    if app.module then
      return app.module
    end
    app.module = self:load(app.entry)
    return app.module
  end

  function self:launch_app(app_id)
    local app = self.app_manager:get(app_id)
    if not app or not app.active then
      self.logger:error("Unbekannte App: " .. tostring(app_id))
      self.api.notify("App nicht gefunden: " .. tostring(app_id))
      return nil
    end
    if not self.app_manager:is_visible(app) then
      self.logger:info("App im aktuellen Modus verborgen: " .. tostring(app_id))
      self.api.notify("App nicht verfuegbar: " .. tostring(app_id))
      return nil
    end
    if self.safe_mode and app.id ~= "terminal" and app.id ~= "files" then
      self.logger:info("App im Safe Mode blockiert: " .. tostring(app_id))
      self.api.notify("Safe Mode: App blockiert.")
      return nil
    end

    local ok, instance_or_err = xpcall(function()
      local module = self:load_app(app)
      return module.create(self.api, {
        app_id = app.id,
        name = self.language:app_name(app),
      })
    end, debug.traceback)

    if not ok then
      self.logger:error("App konnte nicht gestartet werden: " .. tostring(app_id) .. " " .. tostring(instance_or_err))
      self.crashes:create({
        module = "kernel.launch_app",
        app = app_id,
        error = instance_or_err,
        stacktrace = instance_or_err,
      })
      self.api.notify("App-Start fehlgeschlagen: " .. tostring(app_id))
      return nil
    end

    local win = self.window_manager:open({
      app_id = app.id,
      title = self.language:app_name(app),
      app = instance_or_err,
      width = app.width or 48,
      height = app.height or 16,
    })
    self.redraw:mark("app_open")
    return win
  end

  function self:screensaver_timeout()
    local value = tonumber(self.settings:get("screensaver_timeout")) or 0
    if value <= 0 then
      return 0
    elseif value <= 60 then
      return 60
    elseif value <= 300 then
      return 300
    elseif value <= 600 then
      return 600
    end
    return 1800
  end

  function self:start_screensaver(reason)
    if self.screensavers and self.screensavers:enabled() then
      self.screensaver_active = true
      self.screensaver_reason = reason or "manual"
      self.redraw:mark("screensaver_start")
      return true
    end
    return false
  end

  function self:stop_screensaver(reason)
    if self.screensaver_active then
      self.screensaver_active = false
      self.screensaver_reason = ""
      self.last_input_at = os.clock()
      self.redraw:mark(reason or "screensaver_stop")
      return true
    end
    return false
  end

  function self:wrong_password_text()
    return self.language:t("lock.wrong_password", self.language:current() == "en" and "Wrong password" or "Passwort falsch")
  end

  function self:reject_unlock()
    self.unlock_buffer = ""
    self.lock_message = self:wrong_password_text()
    self.lock_message_until = os.clock() + 2
    self.lock_flash_until = os.clock() + 0.3
    self.lock_flash_timer = os.startTimer(0.3)
    if self.logger and self.logger.info then
      self.logger:info("Entsperren abgelehnt: falsches Passwort.")
    end
    self.redraw:mark("unlock_rejected")
    return true
  end

  function self:finish_lock_flash()
    if (self.lock_flash_until or 0) ~= 0 then
      self.lock_flash_until = 0
      self.lock_flash_timer = nil
      self.redraw:mark("unlock_flash_end")
      return true
    end
    self.lock_flash_timer = nil
    return false
  end

  function self:draw_lock_screen()
    local width, height = term.getSize()
    local now = os.clock()
    local flash = now < (self.lock_flash_until or 0)
    local background = flash and colors.red or colors.black
    term.setCursorBlink(false)
    term.setBackgroundColor(background)
    term.setTextColor(colors.white)
    term.clear()
    local password = normalize_password(self.settings:get("password"))
    local password_required = self.settings:get("login_enabled") == true and password ~= ""
    local y = math.max(2, math.floor(height / 2) - 3)
    center_text(y, "ShadowOS", flash and colors.white or colors.cyan, background)
    center_text(y + 2, "System gesperrt", colors.white, background)
    if password_required then
      center_text(y + 4, "Passwort eingeben und Enter druecken", flash and colors.white or colors.lightGray, background)
      center_text(y + 5, string.rep("*", #self.unlock_buffer), flash and colors.white or colors.lime, background)
    else
      center_text(y + 4, "Klicken oder Taste druecken zum Entsperren", flash and colors.white or colors.lightGray, background)
    end
    if self.lock_message and self.lock_message ~= "" and now < (self.lock_message_until or 0) then
      center_text(math.min(height - 1, y + 7), self.lock_message, flash and colors.white or colors.red, background)
    end
    center_text(height, "ShadowOS bleibt aktiv", flash and colors.white or colors.gray, background)
  end

  function self:draw()
    local draw_started = self.performance:begin_draw(self.redraw.reason)
    if self.screensaver_active then
      local label = "Klicken oder Taste druecken zum Fortfahren"
      if self.locked then
        label = "Klicken oder Taste druecken zum Sperrbildschirm"
      end
      self.screensavers:draw(label)
      self.redraw:after_draw()
      self.performance:finish_draw(draw_started, "screensaver")
      return
    end
    if self.locked then
      local label = "ShadowOS gesperrt"
      if self.settings:get("login_enabled") and tostring(self.settings:get("password") or "") ~= "" then
        label = "Passwort eingeben, Enter zum Entsperren"
      else
        label = "Klicken oder Taste druecken zum Entsperren"
      end
      self:draw_lock_screen(label)
      self.redraw:after_draw()
      self.performance:finish_draw(draw_started, "lock_screen")
      return
    end
    self.desktop:draw_base()
    self.window_manager:draw()
    self.desktop:draw_panels()
    local draw_reason = self.redraw.reason
    self.redraw:after_draw()
    self.performance:finish_draw(draw_started, draw_reason)
  end

  function self:refresh_display(reason)
    self.peripherals:refresh()
    self.monitors:refresh()
    self.sounds:scan()
    self.printers:scan()
    self.display:apply(self.monitors:desktop_targets())
    if self.desktop_icons and self.settings:get("desktop_auto_arrange") ~= false then
      local width, height = term.getSize()
      self.desktop_icons:arrange(width, height, self.settings:get("desktop_icon_spacing"))
    end
    self.window_manager:handle_resize()
    self.redraw:mark(reason or "display")
  end

  function self:redraw_interval()
    local interval = tonumber(self.settings:get("auto_redraw_interval")) or 1
    if interval < 0.2 then
      interval = 0.2
    end
    return interval
  end

  function self:auto_tick()
    if (self.lock_flash_until or 0) > 0 and os.clock() >= (self.lock_flash_until or 0) then
      self:finish_lock_flash()
    end
    if not self.locked and not self.screensaver_active and self.screensavers and self.screensavers:enabled() then
      local timeout = self:screensaver_timeout()
      if timeout > 0 and os.clock() - (self.last_input_at or os.clock()) >= timeout then
        self:start_screensaver("timeout")
      end
    end
    self.redraw:mark("auto_tick")
    return true
  end

  function self:translate_monitor_touch(event)
    if event[1] ~= "monitor_touch" or not self.display:accepts_touch(event[2]) then
      return event, false
    end
    local side = event[2]
    local x = event[3]
    local y = event[4]
    if self.window_manager and self.window_manager:has_dragging_from(side) then
      return { "mouse_drag", 1, x, y, side }, true
    end
    if self.desktop and self.desktop.has_dragging_from and self.desktop:has_dragging_from(side) then
      return { "mouse_drag", 1, x, y, side }, true
    end
    return { "mouse_click", 1, x, y, side }, false
  end

  function self:handle_event(event)
    if event[1] == "timer" and self.lock_flash_timer and event[2] == self.lock_flash_timer then
      return self:finish_lock_flash()
    end
    self.performance:record_event(event)
    self.developer:record_event(event)
    local monitor_drag = false
    event, monitor_drag = self:translate_monitor_touch(event)
    if is_input_event(event) then
      if self.screensaver_active then
        self:stop_screensaver("screensaver_wake")
        return true
      end
      self.last_input_at = os.clock()
    end
    if self.locked then
      return self:handle_lock_event(event)
    end
    if event[1] == "term_resize" then
      self:refresh_display("term_resize")
      return true
    end
    if event[1] == "peripheral" or event[1] == "peripheral_detach" or event[1] == "monitor_resize" then
      self:refresh_display(event[1])
      return true
    end
    if self.network:handle_event(event) then
      self.redraw:mark("network")
      return true
    end
    if self.desktop:handle_event(event) then
      if monitor_drag then
        self.window_manager:release_drag()
        if self.desktop and self.desktop.release_drag then
          self.desktop:release_drag()
        end
      end
      self.redraw:mark(event[1])
      return true
    end
    local handled = self.window_manager:handle_event(event)
    if monitor_drag then
      self.window_manager:release_drag()
      if self.desktop and self.desktop.release_drag then
        self.desktop:release_drag()
      end
    end
    if handled then
      self.redraw:mark(event[1])
    end
    return handled
  end

  function self:close_apps_for_exit()
    if self.window_manager and self.window_manager.close_all then
      self.window_manager:close_all()
    end
  end

  function self:request_lock()
    self.locked = true
    self.screensaver_active = self.screensavers and self.screensavers:enabled() == true
    self.screensaver_reason = self.screensaver_active and "lock" or ""
    self.unlock_buffer = ""
    self.lock_message = ""
    self.lock_message_until = 0
    self.lock_flash_until = 0
    self.lock_flash_timer = nil
    self.desktop.start_open = false
    self.desktop.clock_open = false
    if not self.test_mode and self.sounds and self.sounds.lock then
      self.sounds:lock()
    end
    self.logger:boot("ShadowOS gesperrt.")
    self.redraw:mark("lock")
    return true
  end

  function self:unlock()
    self.locked = false
    self.screensaver_active = false
    self.screensaver_reason = ""
    self.last_input_at = os.clock()
    self.unlock_buffer = ""
    self.lock_message = ""
    self.lock_message_until = 0
    self.lock_flash_until = 0
    self.lock_flash_timer = nil
    if not self.test_mode and self.sounds and self.sounds.unlock then
      self.sounds:unlock()
    end
    self.logger:boot("ShadowOS entsperrt.")
    self.redraw:mark("unlock")
    return true
  end

  function self:handle_lock_event(event)
    local password = normalize_password(self.settings:get("password"))
    local password_required = self.settings:get("login_enabled") == true and password ~= ""
    if not password_required then
      if event[1] == "mouse_click" or event[1] == "key" or event[1] == "char" then
        return self:unlock()
      end
      return true
    end
    if event[1] == "char" then
      self.unlock_buffer = self.unlock_buffer .. tostring(event[2] or "")
      self.redraw:mark("unlock_input")
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.unlock_buffer = string.sub(self.unlock_buffer, 1, -2)
      elseif event[2] == keys.enter then
        if normalize_password(self.unlock_buffer) == password then
          return self:unlock()
        end
        return self:reject_unlock()
      end
      self.redraw:mark("unlock_key")
      return true
    elseif event[1] == "mouse_click" and self.keyboard then
      local ok, value = self.keyboard:input("Passwort", "")
      if ok and normalize_password(value) == password then
        return self:unlock()
      end
      if ok then
        return self:reject_unlock()
      end
      self.redraw:mark("unlock_keyboard")
      return true
    end
    return true
  end

  function self:request_shutdown()
    self.logger:boot("Herunterfahren angefordert.")
    if self.statistics and self.statistics.record_shutdown then
      self.statistics:record_shutdown("shutdown")
    end
    self.running = false
    self:close_apps_for_exit()
    if not self.test_mode then
      self.sounds:shutdown()
    end
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("System wird beendet")
    end
    if not self.test_mode then
      os.shutdown()
    end
  end

  function self:request_reboot()
    self.logger:boot("Neustart angefordert.")
    if self.statistics and self.statistics.record_shutdown then
      self.statistics:record_shutdown("reboot")
    end
    self.running = false
    self:close_apps_for_exit()
    if not self.test_mode then
      self.sounds:shutdown()
    end
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("Neustart wird vorbereitet")
    end
    if not self.test_mode then
      os.reboot()
    end
  end

  function self:request_exit_shell()
    self.logger:boot("ShadowOS verlassen angefordert.")
    if self.statistics and self.statistics.record_shutdown then
      self.statistics:record_shutdown("exit")
    end
    self.running = false
    self:close_apps_for_exit()
    if not self.test_mode then
      self.sounds:shutdown()
    end
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("ShadowOS wird verlassen")
    end
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.clear()
    term.setCursorPos(1, 1)
    print("ShadowOS beendet. Zurueck in CraftOS.")
  end

  function self:system_info()
    local width, height = term.getSize()
    local free_space = "unbekannt"
    local capacity = "unbekannt"
    if fs.getFreeSpace then
      local ok, value = pcall(fs.getFreeSpace, "/")
      if ok then
        free_space = value
      end
    end
    if fs.getCapacity then
      local ok, value = pcall(fs.getCapacity, "/")
      if ok then
        capacity = value
      end
    end
    local network = self.network:status()
    return {
      version = self.version,
      display_version = self.display_version,
      computer_id = os.getComputerID and os.getComputerID() or nil,
      hostname = self.settings:get("hostname"),
      uptime = os.clock(),
      screen = {
        width = width,
        height = height,
      },
      free_space = free_space,
      capacity = capacity,
      processes = self.process_manager:list(),
      windows = self.window_manager:list(),
      network = network,
      rednet = network.active == true,
      speaker_found = self.sounds:available(),
      monitor_found = #self.monitors:list() > 1,
      printer_found = #self.printers:list() > 0,
      default_printer = self.settings:get("default_printer"),
      update_channel = self.settings:get("update_channel"),
      language = self.language:current(),
      ui_scale = self.settings:get("ui_scale"),
      minecraft_date = self.minecraft_date:current(),
      minecraft_date_text = self.minecraft_date:format(),
      storage = self.storage_status,
      logger = self.logger and self.logger.status and self.logger:status() or nil,
      locked = self.locked,
      lock_message = self.lock_message,
      lock_message_visible = self.lock_message ~= "" and os.clock() < (self.lock_message_until or 0),
      lock_flash_visible = os.clock() < (self.lock_flash_until or 0),
      screensaver = self.screensavers and self.screensavers:current() or nil,
      screensaver_active = self.screensaver_active,
      screensaver_reason = self.screensaver_reason,
      screensaver_timeout = self:screensaver_timeout(),
    }
  end

  function self:run()
    self.running = true
    self.logger:boot("Desktop wird gestartet.")
    local redraw_timer = os.startTimer(self:redraw_interval())
    if self.redraw:needs_draw() then
      self:draw()
    end
    while self.running do
      local event = { os.pullEvent() }
      if event[1] == "terminate" then
        self.performance:record_event(event)
        self.developer:record_event(event)
        self.logger:boot("Terminate empfangen.")
        self.running = false
      elseif event[1] == "timer" and event[2] == redraw_timer then
        self:auto_tick()
        redraw_timer = os.startTimer(self:redraw_interval())
      else
        self:handle_event(event)
      end
      if self.running and self.redraw:needs_draw() then
        self:draw()
      end
    end
  end

  self.logger:boot("ShadowOS Boot abgeschlossen.")

  if self.settings:get("boot_animation") ~= false and not self.test_mode then
    self.animations:boot(self.name, self.settings:get("boot_animation_duration"))
  end

  if not self.test_mode then
    self.sounds:boot()
  end

  if self.settings:get("network_autostart") and not self.safe_mode then
    self.network:start()
  end

  if options.autorun and not options.test_mode then
    self:run()
  end

  return self
end

return kernel_module
]],
  },
  {
    path = "system/logger.lua",
    content = [[
local logger = {}

local file_by_kind = {
  boot = "boot.log",
  system = "system.log",
  network = "network.log",
  apps = "apps.log",
  errors = "errors.log",
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y-%m-%d %H:%M:%S")
  if ok and value then
    return value
  end
  return string.format("uptime %.2f", os.clock())
end

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function safe_make_dir(path)
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path) and safe_is_dir(path)
end

local function safe_delete(path)
  if not safe_exists(path) then
    return true
  end
  local ok = pcall(fs.delete, path)
  return ok
end

local function safe_move(source, target)
  if not safe_exists(source) then
    return true
  end
  safe_delete(target)
  local ok = pcall(fs.move, source, target)
  return ok
end

local function safe_size(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return 0
  end
  local ok, size = pcall(fs.getSize, path)
  if ok and type(size) == "number" then
    return size
  end
  return 0
end

local function includes_space_error(value)
  local text = string.lower(tostring(value or ""))
  return string.find(text, "space", 1, true) ~= nil
    or string.find(text, "speicher", 1, true) ~= nil
end

function logger.init(root)
  local self = {
    root = root or "",
    log_dir = combine(root or "", "data/logs"),
    max_size = 8192,
    max_files = 3,
    min_free_space = 4096,
    warning_free_space = 16384,
    disabled = false,
    disabled_reason = nil,
    low_space = false,
    last_error = nil,
  }

  function self:ensure()
    if not safe_make_dir(combine(self.root, "data")) then
      return false, "Datenordner konnte nicht erstellt werden."
    end
    if not safe_make_dir(self.log_dir) then
      return false, "Logordner konnte nicht erstellt werden."
    end
    return true
  end

  function self:free_space()
    if not fs.getFreeSpace then
      return nil
    end
    local probe = self.root ~= "" and self.root or "/"
    local ok, value = pcall(fs.getFreeSpace, probe)
    if ok and type(value) == "number" then
      return value
    end
    return nil
  end

  function self:disable(reason)
    self.disabled = true
    self.disabled_reason = tostring(reason or "Logging deaktiviert.")
    self.last_error = self.disabled_reason
    return false, self.disabled_reason
  end

  function self:check_space()
    local free = self:free_space()
    if type(free) ~= "number" then
      self.low_space = false
      return true, free
    end
    self.low_space = free <= self.warning_free_space
    if free <= self.min_free_space then
      self:purge_rotated_logs()
      free = self:free_space() or free
      self.low_space = free <= self.warning_free_space
    end
    return free > self.min_free_space, free
  end

  function self:purge_rotated_logs()
    for _, file_name in pairs(file_by_kind) do
      local path = fs.combine(self.log_dir, file_name)
      for index = self.max_files, 1, -1 do
        safe_delete(path .. "." .. tostring(index))
      end
    end
  end

  function self:rotate(path)
    if self.max_size <= 0 or safe_size(path) < self.max_size then
      return true
    end
    for index = self.max_files, 1, -1 do
      local target = path .. "." .. tostring(index)
      if index == self.max_files then
        safe_delete(target)
      else
        safe_move(path .. "." .. tostring(index), target)
      end
    end
    return safe_move(path, path .. ".1")
  end

  function self:write(kind, message)
    if self.disabled then
      return false, self.disabled_reason
    end
    kind = file_by_kind[kind] and kind or "system"
    local ok_ensure, ensure_err = self:ensure()
    if not ok_ensure then
      self.last_error = ensure_err
      return false, ensure_err
    end
    local ok_space, free = self:check_space()
    if not ok_space then
      return self:disable("Speicher voll oder fast voll: Logging deaktiviert (" .. tostring(free) .. " Bytes frei).")
    end
    local path = fs.combine(self.log_dir, file_by_kind[kind])
    self:rotate(path)

    local ok_open, handle_or_err = pcall(fs.open, path, "a")
    if not ok_open or not handle_or_err then
      if includes_space_error(handle_or_err) then
        return self:disable("Logdatei konnte wegen Speichermangel nicht geoeffnet werden.")
      end
      self.last_error = tostring(handle_or_err or "Logdatei konnte nicht geoeffnet werden.")
      return false, self.last_error
    end

    local handle = handle_or_err
    local line = "[" .. timestamp() .. "] " .. tostring(message)
    local ok_write, write_err = pcall(function()
      handle.writeLine(line)
    end)
    local ok_close, close_err = pcall(function()
      handle.close()
    end)
    if not ok_write or not ok_close then
      local err = write_err or close_err or "Logdatei konnte nicht geschrieben werden."
      if includes_space_error(err) then
        return self:disable("Log-Schreiben wegen Speichermangel deaktiviert.")
      end
      self.last_error = tostring(err)
      return false, self.last_error
    end

    if safe_size(path) >= self.max_size then
      self:rotate(path)
    end
    return true
  end

  function self:status()
    return {
      disabled = self.disabled,
      disabled_reason = self.disabled_reason,
      last_error = self.last_error,
      low_space = self.low_space,
      free_space = self:free_space(),
      max_size = self.max_size,
      max_files = self.max_files,
    }
  end

  function self:reopen()
    self.disabled = false
    self.disabled_reason = nil
    self.last_error = nil
    return true
  end

  function self:network(message)
    self:write("network", message)
  end

  function self:app(message)
    self:write("apps", message)
  end

  function self:error(message)
    self:write("errors", message)
  end

  function self:boot(message)
    self:write("boot", message)
  end

  function self:info(message)
    self:write("system", message)
  end

  if not self:ensure() then
    self:disable("Logordner nicht verfuegbar.")
  else
    self:check_space()
  end
  return self
end

return logger
]],
  },
  {
    path = "system/crash_reporter.lua",
    content = [[
local crash_reporter = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y_%m_%d_%H%M%S")
  if ok and value then
    return value
  end
  return tostring(math.floor(os.clock() * 1000))
end

function crash_reporter.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/crashes"),
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:create(context)
    self:ensure_dir()
    context = context or {}
    local base_name = "crash_" .. timestamp()
    local file_name = base_name .. ".log"
    local path = fs.combine(self.dir, file_name)
    local index = 1
    while fs.exists(path) do
      file_name = base_name .. "_" .. tostring(index) .. ".log"
      path = fs.combine(self.dir, file_name)
      index = index + 1
    end
    local handle = fs.open(path, "w")
    if not handle then
      return nil, "Crash Report konnte nicht geschrieben werden."
    end
    handle.writeLine("ShadowOS Crash Report")
    handle.writeLine("Zeit: " .. timestamp())
    handle.writeLine("Modul: " .. tostring(context.module or "unbekannt"))
    handle.writeLine("App: " .. tostring(context.app or "unbekannt"))
    handle.writeLine("Fehler: " .. tostring(context.error or "unbekannt"))
    handle.writeLine("Stacktrace:")
    handle.writeLine(tostring(context.stacktrace or context.error or "nicht verfuegbar"))
    handle.close()
    if self.logger then
      self.logger:error("Crash Report erstellt: " .. file_name)
    end
    return path
  end

  function self:list()
    self:ensure_dir()
    local result = {}
    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".log" then
        table.insert(result, {
          name = file_name,
          path = fs.combine(self.dir, file_name),
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name > b.name
    end)
    return result
  end

  function self:delete(name)
    local path = fs.exists(name) and name or fs.combine(self.dir, name)
    if fs.exists(path) and not fs.isDir(path) then
      fs.delete(path)
      return true
    end
    return false, "Crash Report nicht gefunden."
  end

  self:ensure_dir()
  return self
end

return crash_reporter
]],
  },
  {
    path = "system/backup_manager.lua",
    content = [[
local backup_manager = {}

local default_paths = {
  "data/settings.cfg",
  "data/desktop_icons.cfg",
  "data/app_state.cfg",
  "data/plugin_state.cfg",
  "data/installed_packages.cfg",
  "data/contacts.cfg",
  "data/chat_history.cfg",
  "data/shadownet/metadata.cfg",
  "data/shadownet/profiles.cfg",
  "data/shadownet/messages.cfg",
  "data/shadownet/companies.cfg",
  "data/shadownet/factions.cfg",
  "data/shadownet/permissions.cfg",
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y_%m_%d_%H%M%S")
  if ok and value then
    return value
  end
  return tostring(math.floor(os.clock() * 1000))
end

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function safe_make_dir(path)
  if not path or path == "" or path == "." then
    return true
  end
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    safe_make_dir(parent)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path) and safe_is_dir(path)
end

local function safe_list(path)
  if not safe_exists(path) or not safe_is_dir(path) then
    return {}
  end
  local ok, result = pcall(fs.list, path)
  if ok and type(result) == "table" then
    return result
  end
  return {}
end

local function safe_delete(path)
  if not safe_exists(path) then
    return true
  end
  local ok = pcall(fs.delete, path)
  return ok
end

local function free_space(root)
  if not fs.getFreeSpace then
    return nil
  end
  local probe = root ~= "" and root or "/"
  local ok, value = pcall(fs.getFreeSpace, probe)
  if ok and type(value) == "number" then
    return value
  end
  return nil
end

local function read_file(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return nil
  end
  local ok_open, handle = pcall(fs.open, path, "r")
  if not ok_open or not handle then
    return nil
  end
  local ok_read, content = pcall(function()
    return handle.readAll()
  end)
  pcall(function()
    handle.close()
  end)
  if ok_read then
    return content or ""
  end
  return nil
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not safe_make_dir(dir) then
    return false, "Zielordner konnte nicht erstellt werden."
  end
  local ok_open, handle = pcall(fs.open, path, "w")
  if not ok_open or not handle then
    return false, "Datei konnte nicht geoeffnet werden."
  end
  local ok_write, write_err = pcall(function()
    handle.write(content or "")
  end)
  local ok_close, close_err = pcall(function()
    handle.close()
  end)
  if ok_write and ok_close then
    return true
  end
  safe_delete(path)
  return false, tostring(write_err or close_err or "Datei konnte nicht geschrieben werden.")
end

local function starts_with(value, prefix)
  return string.sub(value, 1, #prefix) == prefix
end

function backup_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/backups"),
    max_snapshots = 24,
    max_backups = 12,
    min_free_space = 8192,
    last_error = nil,
  }

  function self:ensure_dir()
    if not safe_make_dir(combine(self.root, "data")) then
      return false, "Datenordner konnte nicht erstellt werden."
    end
    if not safe_make_dir(self.dir) then
      return false, "Backupordner konnte nicht erstellt werden."
    end
    return true
  end

  function self:storage_ok()
    local free = free_space(self.root)
    if type(free) ~= "number" then
      return true, free
    end
    return free > self.min_free_space, free
  end

  function self:log_info(message)
    if self.logger and self.logger.info then
      pcall(function()
        self.logger:info(message)
      end)
    end
  end

  function self:capture(paths)
    local files = {}
    for _, rel_path in ipairs(paths or default_paths) do
      local full_path = combine(self.root, rel_path)
      local content = read_file(full_path)
      if content ~= nil then
        files[rel_path] = content
      end
    end
    return files
  end

  function self:list_kind(kind)
    local result = {}
    if not self:ensure_dir() then
      return result
    end
    local prefix = tostring(kind or "backup") .. "_"
    for _, file_name in ipairs(safe_list(self.dir)) do
      local path = fs.combine(self.dir, file_name)
      if starts_with(file_name, prefix) and string.sub(file_name, -4) == ".cfg" and not safe_is_dir(path) then
        table.insert(result, {
          name = file_name,
          path = path,
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name > b.name
    end)
    return result
  end

  function self:prune(kind, max_keep)
    local entries = self:list_kind(kind)
    local deleted = 0
    max_keep = tonumber(max_keep) or 0
    if max_keep <= 0 then
      return deleted
    end
    for index = max_keep + 1, #entries do
      if safe_delete(entries[index].path) then
        deleted = deleted + 1
      end
    end
    return deleted
  end

  function self:prune_all()
    self:prune("snapshot", self.max_snapshots)
    self:prune("backup", self.max_backups)
  end

  function self:create(kind, reason, paths)
    kind = kind or "backup"
    reason = reason or "manuell"
    local ok_dir, dir_err = self:ensure_dir()
    if not ok_dir then
      self.last_error = dir_err
      return nil, dir_err
    end

    local max_keep = kind == "snapshot" and self.max_snapshots or self.max_backups
    self:prune(kind, max_keep)
    local ok_space, free = self:storage_ok()
    if not ok_space then
      self:prune("snapshot", math.max(4, math.floor(self.max_snapshots / 2)))
      ok_space, free = self:storage_ok()
    end
    if not ok_space then
      local err = "Speicher fast voll: " .. tostring(free) .. " Bytes frei. " .. kind .. " ausgelassen."
      self.last_error = err
      self:log_info(err)
      return nil, err
    end

    local base_name = kind .. "_" .. timestamp()
    local file_name = base_name .. ".cfg"
    local path = fs.combine(self.dir, file_name)
    local index = 1
    while safe_exists(path) do
      file_name = base_name .. "_" .. tostring(index) .. ".cfg"
      path = fs.combine(self.dir, file_name)
      index = index + 1
    end
    local payload = {
      kind = kind,
      reason = reason,
      created = timestamp(),
      files = self:capture(paths),
    }
    local serialized = textutils.serialize(payload)
    local ok_write, write_err = write_file(path, serialized)
    if not ok_write then
      self.last_error = write_err
      self:log_info(kind .. " konnte nicht geschrieben werden: " .. tostring(write_err))
      return nil, write_err
    end
    self:prune(kind, max_keep)
    self:log_info(kind .. " erstellt: " .. file_name .. " (" .. reason .. ")")
    return path
  end

  function self:snapshot(reason, paths)
    return self:create("snapshot", reason, paths)
  end

  function self:read(path)
    local full_path = path
    if not safe_exists(full_path) then
      full_path = fs.combine(self.dir, path)
    end
    local content = read_file(full_path)
    if not content then
      return nil, "Backup nicht gefunden."
    end
    local ok, payload = pcall(textutils.unserialize, content)
    if ok and type(payload) == "table" and type(payload.files) == "table" then
      return payload
    end
    return nil, "Backup ist ungueltig."
  end

  function self:restore(path)
    local payload, err = self:read(path)
    if not payload then
      return false, err
    end
    for rel_path, content in pairs(payload.files) do
      local ok_write, write_err = write_file(combine(self.root, rel_path), content)
      if not ok_write then
        return false, write_err
      end
    end
    self:log_info("Backup wiederhergestellt: " .. tostring(path))
    return true
  end

  function self:list()
    if not self:ensure_dir() then
      return {}
    end
    local result = {}
    for _, file_name in ipairs(safe_list(self.dir)) do
      local path = fs.combine(self.dir, file_name)
      if string.sub(file_name, -4) == ".cfg" and not safe_is_dir(path) then
        table.insert(result, {
          name = file_name,
          path = path,
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name > b.name
    end)
    return result
  end

  function self:delete(name)
    local path = safe_exists(name) and name or fs.combine(self.dir, name)
    if safe_exists(path) and not safe_is_dir(path) then
      if safe_delete(path) then
        return true
      end
      return false, "Backup konnte nicht geloescht werden."
    end
    return false, "Backup nicht gefunden."
  end

  self:ensure_dir()
  return self
end

return backup_manager
]],
  },
  {
    path = "system/recovery_manager.lua",
    content = [[
local recovery_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function recovery_manager.init(root, settings, backups, logger)
  local self = {
    root = root or "",
    settings = settings,
    backups = backups,
    logger = logger,
    path = combine(root or "", "data/recovery_state.cfg"),
    state = {
      safe_mode = false,
      last_action = "normal",
    },
  }

  function self:load()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.path) then
      self:save()
      return
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.state = loaded
      self.state.safe_mode = self.state.safe_mode == true
    end
  end

  function self:save()
    local handle = fs.open(self.path, "w")
    if handle then
      handle.write(textutils.serialize(self.state))
      handle.close()
    end
  end

  function self:is_safe_mode()
    return self.state.safe_mode == true
  end

  function self:enter_safe_mode(reason)
    self.state.safe_mode = true
    self.state.last_action = reason or "safe_mode"
    self:save()
    if self.logger then
      self.logger:boot("Safe Mode aktiviert: " .. tostring(reason or "manuell"))
    end
    return true
  end

  function self:exit_safe_mode()
    self.state.safe_mode = false
    self.state.last_action = "normal"
    self:save()
    if self.logger then
      self.logger:boot("Safe Mode deaktiviert.")
    end
    return true
  end

  function self:options()
    return {
      "Normal starten",
      "Safe Mode",
      "Terminal",
      "Logs",
      "Crash Reports",
      "Einstellungen zuruecksetzen",
      "Neustart",
      "Herunterfahren",
    }
  end

  function self:reset_settings()
    self.backups:snapshot("settings_reset", { "data/settings.cfg" })
    if fs.exists(combine(self.root, "data/settings.cfg")) then
      fs.delete(combine(self.root, "data/settings.cfg"))
    end
    if self.logger then
      self.logger:info("Einstellungen fuer Recovery zurueckgesetzt.")
    end
    return true
  end

  self:load()
  return self
end

return recovery_manager
]],
  },
  {
    path = "system/developer_tools.lua",
    content = [[
local developer_tools = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
end

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function safe_list(path)
  if not safe_exists(path) or not safe_is_dir(path) then
    return {}
  end
  local ok, result = pcall(fs.list, path)
  if ok and type(result) == "table" then
    table.sort(result)
    return result
  end
  return {}
end

local function safe_size(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return 0
  end
  local ok, size = pcall(fs.getSize, path)
  if ok and type(size) == "number" then
    return size
  end
  return 0
end

local function read_text(path, max_bytes)
  if not safe_exists(path) or safe_is_dir(path) then
    return nil, "Datei nicht gefunden."
  end
  local ok_open, handle = pcall(fs.open, path, "r")
  if not ok_open or not handle then
    return nil, "Datei konnte nicht gelesen werden."
  end
  local ok_read, content = pcall(function()
    return handle.readAll()
  end)
  pcall(function()
    handle.close()
  end)
  if not ok_read then
    return nil, tostring(content)
  end
  content = tostring(content or "")
  max_bytes = tonumber(max_bytes) or 12000
  if max_bytes > 0 and #content > max_bytes then
    content = string.sub(content, #content - max_bytes + 1) .. "\n... gekuerzt ..."
  end
  return content
end

local function read_table(path)
  local content = read_text(path, 0)
  if type(content) ~= "string" then
    return nil
  end
  local ok, data = pcall(textutils.unserialize, content)
  if ok and type(data) == "table" then
    return data
  end
  return nil
end

local function first_error_line(content)
  content = tostring(content or "")
  for line in string.gmatch(content .. "\n", "([^\n]*)\n") do
    if string.find(lower(line), "fehler", 1, true) or string.find(lower(line), "error", 1, true) then
      return line
    end
  end
  return ""
end

local function format_seconds(value)
  value = tonumber(value) or 0
  local hours = math.floor(value / 3600)
  local minutes = math.floor((value % 3600) / 60)
  local seconds = math.floor(value % 60)
  if hours > 0 then
    return string.format("%dh %02dm %02ds", hours, minutes, seconds)
  elseif minutes > 0 then
    return string.format("%dm %02ds", minutes, seconds)
  end
  return tostring(seconds) .. "s"
end

local function contact_key_map(contacts)
  local lookup = {}
  for _, contact in ipairs(contacts or {}) do
    local values = {
      contact.id,
      contact.name,
      contact.nickname,
      contact.shadownet_id,
      contact.shadownet_name,
    }
    for _, value in ipairs(values) do
      value = trim(value)
      if value ~= "" then
        lookup[lower(value)] = contact
      end
    end
  end
  return lookup
end

local function has_contact(lookup, value)
  value = trim(value)
  return value ~= "" and lookup[lower(value)] ~= nil
end

local function map_by_id(items)
  local result = {}
  for _, item in ipairs(items or {}) do
    if trim(item.id) ~= "" then
      result[lower(item.id)] = item
    end
  end
  return result
end

function developer_tools.init(kernel)
  local self = {
    kernel = kernel,
    events = {},
    max_events = 80,
  }

  function self:enabled()
    return self.kernel.settings:get("developer_mode") == true
  end

  function self:tools_visible()
    return self:enabled() and self.kernel.settings:get("developer_tools_visible") ~= false
  end

  function self:record_event(event)
    table.insert(self.events, {
      name = tostring(event[1]),
      at = os.clock(),
    })
    if #self.events > self.max_events then
      table.remove(self.events, 1)
    end
  end

  function self:list_events()
    return self.events
  end

  function self:storage()
    if self.kernel.statistics and self.kernel.statistics.storage then
      return self.kernel.statistics:storage()
    end
    return {}
  end

  function self:overview()
    local system = self.kernel:system_info()
    local shadownet = self.kernel.shadownet and self.kernel.shadownet.summary and self.kernel.shadownet:summary() or {}
    local apps = self.kernel.app_manager and self.kernel.app_manager:list(true) or {}
    local contact_count = 0
    if self.kernel.contacts and self.kernel.contacts.count then
      contact_count = self.kernel.contacts:count()
    elseif self.kernel.contacts and self.kernel.contacts.list then
      contact_count = #self.kernel.contacts:list()
    end
    return {
      version = self.kernel.display_version or self.kernel.version,
      build_version = self.kernel.version,
      uptime = os.clock(),
      uptime_text = format_seconds(os.clock()),
      storage = self:storage(),
      app_count = #apps,
      contact_count = contact_count,
      company_count = shadownet.company_count or 0,
      faction_count = shadownet.faction_count or 0,
      message_count = shadownet.message_count or 0,
      windows = system.windows or {},
      registered_apps = #apps,
    }
  end

  function self:list_logs(query)
    local result = {}
    local dir = self.kernel:path("data/logs")
    query = lower(trim(query))
    for _, file_name in ipairs(safe_list(dir)) do
      local path = fs.combine(dir, file_name)
      if not safe_is_dir(path) then
        local haystack = lower(file_name)
        if query == "" or string.find(haystack, query, 1, true) then
          table.insert(result, {
            name = file_name,
            path = path,
            size = safe_size(path),
          })
        end
      end
    end
    table.sort(result, function(a, b)
      return a.name < b.name
    end)
    return result
  end

  function self:read_log(path)
    return read_text(path, 16000)
  end

  function self:delete_log(path)
    path = tostring(path or "")
    if path == "" or not safe_exists(path) or safe_is_dir(path) then
      return false, "Log nicht gefunden."
    end
    local log_dir = self.kernel:path("data/logs")
    if fs.getDir(path) ~= log_dir then
      return false, "Nur ShadowOS-Logs duerfen geloescht werden."
    end
    local ok, err = pcall(fs.delete, path)
    return ok, err
  end

  function self:list_crash_reports()
    local result = {}
    for _, crash in ipairs(self.kernel.crashes:list()) do
      local content = read_text(crash.path, 4000) or ""
      local summary = first_error_line(content)
      table.insert(result, {
        name = crash.name,
        path = crash.path,
        size = safe_size(crash.path),
        summary = summary ~= "" and summary or "Crash Report",
      })
    end
    return result
  end

  function self:read_crash_report(path)
    return read_text(path, 16000)
  end

  function self:performance()
    local perf = self.kernel.performance:stats()
    local redraw = self.kernel.redraw:stats()
    return {
      storage = self:storage(),
      uptime = perf.uptime,
      uptime_text = format_seconds(perf.uptime),
      redraw_interval = self.kernel:redraw_interval(),
      auto_timer = self.kernel.settings:get("auto_redraw_interval"),
      draw_count = perf.draw_count,
      event_count = perf.event_count,
      average_draw_duration = perf.average_draw_duration,
      last_draw_duration = perf.last_draw_duration,
      max_draw_duration = perf.max_draw_duration,
      last_draw_reason = perf.last_draw_reason,
      redraw_dirty = redraw.dirty,
      redraw_reason = redraw.reason,
      windows = #(self.kernel.window_manager:list()),
      registered_apps = #(self.kernel.app_manager:list(true)),
    }
  end

  function self:shadownet_diagnostics()
    local issues = {}
    local contacts = self.kernel.contacts and self.kernel.contacts:list() or {}
    local contact_lookup = contact_key_map(contacts)
    local companies = self.kernel.shadownet and self.kernel.shadownet:list("companies") or {}
    local factions = self.kernel.shadownet and self.kernel.shadownet:list("factions") or {}
    local messages = self.kernel.shadownet and self.kernel.shadownet:list("messages") or {}
    local company_by_id = map_by_id(companies)
    local faction_by_id = map_by_id(factions)

    local function issue(kind, text)
      table.insert(issues, {
        kind = kind,
        text = text,
      })
    end

    for _, company in ipairs(companies) do
      if trim(company.owner) ~= "" and not has_contact(contact_lookup, company.owner) then
        issue("firma", "Firma " .. tostring(company.id) .. ": Eigentuemer nicht in Kontakte.")
      end
      if trim(company.faction_id) ~= "" and not faction_by_id[lower(company.faction_id)] then
        issue("firma", "Firma " .. tostring(company.id) .. ": Fraktion fehlt: " .. tostring(company.faction_id))
      end
      for _, member in ipairs(company.members or {}) do
        if not has_contact(contact_lookup, member.contact_id) then
          issue("firma", "Firma " .. tostring(company.id) .. ": Mitglied fehlt: " .. tostring(member.contact_id))
        end
      end
    end

    for _, faction in ipairs(factions) do
      if trim(faction.founder) ~= "" and not has_contact(contact_lookup, faction.founder) then
        issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Gruender nicht in Kontakte.")
      end
      for _, member in ipairs(faction.members or {}) do
        if not has_contact(contact_lookup, member.contact_id) then
          issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Mitglied fehlt: " .. tostring(member.contact_id))
        end
      end
      for _, company_id in ipairs(faction.companies or {}) do
        local company = company_by_id[lower(company_id)]
        if not company then
          issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Firma fehlt: " .. tostring(company_id))
        elseif trim(company.faction_id) ~= trim(faction.id) then
          issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Firma " .. tostring(company_id) .. " verweist auf andere Fraktion.")
        end
      end
    end

    for _, company in ipairs(companies) do
      local faction_id = trim(company.faction_id)
      if faction_id ~= "" then
        local faction = faction_by_id[lower(faction_id)]
        local linked = false
        for _, current_id in ipairs(faction and faction.companies or {}) do
          if lower(current_id) == lower(company.id) then
            linked = true
          end
        end
        if faction and not linked then
          issue("firma", "Firma " .. tostring(company.id) .. ": Fraktions-Gegenlink fehlt.")
        end
      end
    end

    for _, message in ipairs(messages) do
      if trim(message.sender) == "" then
        issue("nachricht", "Nachricht " .. tostring(message.id) .. ": Absender fehlt.")
      end
      if trim(message.recipient) == "" then
        issue("nachricht", "Nachricht " .. tostring(message.id) .. ": Empfaenger fehlt.")
      end
    end

    local summary = self.kernel.shadownet and self.kernel.shadownet:summary() or {}
    return {
      summary = summary,
      issues = issues,
      ok = #issues == 0,
    }
  end

  function self:database_check()
    local checks = {}
    local required = {
      { id = "settings", path = "data/settings.cfg", table_required = true },
      { id = "contacts", path = "data/contacts.cfg", table_required = true },
      { id = "companies", path = "data/shadownet/companies.cfg", table_required = true },
      { id = "factions", path = "data/shadownet/factions.cfg", table_required = true },
      { id = "messages", path = "data/shadownet/messages.cfg", table_required = true },
      { id = "statistics", path = "data/statistics.cfg", table_required = true },
      { id = "app_state", path = "data/app_state.cfg", table_required = true },
      { id = "desktop_icons", path = "data/desktop_icons.cfg", table_required = true },
    }
    for _, item in ipairs(required) do
      local path = self.kernel:path(item.path)
      local exists = safe_exists(path)
      local valid = false
      local message = "OK"
      if not exists then
        message = "fehlt"
      elseif item.table_required and not read_table(path) then
        message = "ungueltig oder beschaedigt"
      else
        valid = true
      end
      table.insert(checks, {
        id = item.id,
        path = item.path,
        exists = exists,
        valid = valid,
        message = message,
      })
    end

    local diagnostics = self:shadownet_diagnostics()
    return {
      checks = checks,
      shadownet_ok = diagnostics.ok,
      issue_count = #(diagnostics.issues or {}),
      ok = diagnostics.ok,
    }
  end

  function self:status()
    local info = self.kernel:system_info()
    return {
      enabled = self:enabled(),
      tools_visible = self:tools_visible(),
      debug = self.kernel.settings:get("developer_show_debug") == true,
      performance_monitor = self.kernel.settings:get("developer_performance_monitor") ~= false,
      system = info,
      overview = self:overview(),
      redraw = self.kernel.redraw:stats(),
      performance = self.kernel.performance:stats(),
      monitors = self.kernel.monitors:list(),
      peripherals = self.kernel.peripherals:list(),
      processes = self.kernel.process_manager:list(),
      network = self.kernel.network:status(),
      crashes = self:list_crash_reports(),
      logs = self:list_logs(),
      backups = self.kernel.backups:list(),
      safe_mode = self.kernel.recovery:is_safe_mode(),
      events = self.events,
    }
  end

  return self
end

return developer_tools
]],
  },
  {
    path = "system/performance_manager.lua",
    content = [[
local performance_manager = {}

local function copy_counts(source)
  local result = {}
  for key, value in pairs(source) do
    result[key] = value
  end
  return result
end

function performance_manager.init(logger)
  local self = {
    logger = logger,
    started_at = os.clock(),
    event_count = 0,
    draw_count = 0,
    total_draw_duration = 0,
    last_draw_duration = 0,
    max_draw_duration = 0,
    last_draw_reason = "init",
    last_event = nil,
    events_by_name = {},
  }

  function self:record_event(event)
    local name = tostring(event and event[1] or "unknown")
    self.event_count = self.event_count + 1
    self.last_event = name
    self.events_by_name[name] = (self.events_by_name[name] or 0) + 1
  end

  function self:begin_draw(reason)
    self.last_draw_reason = reason or self.last_draw_reason or "draw"
    return os.clock()
  end

  function self:finish_draw(started_at, reason)
    local duration = math.max(0, os.clock() - (started_at or os.clock()))
    self.draw_count = self.draw_count + 1
    self.total_draw_duration = self.total_draw_duration + duration
    self.last_draw_duration = duration
    if duration > self.max_draw_duration then
      self.max_draw_duration = duration
    end
    if reason then
      self.last_draw_reason = reason
    end
  end

  function self:stats()
    local width, height = term.getSize()
    local average = 0
    if self.draw_count > 0 then
      average = self.total_draw_duration / self.draw_count
    end
    return {
      uptime = math.max(0, os.clock() - self.started_at),
      event_count = self.event_count,
      draw_count = self.draw_count,
      average_draw_duration = average,
      last_draw_duration = self.last_draw_duration,
      max_draw_duration = self.max_draw_duration,
      last_draw_reason = self.last_draw_reason,
      last_event = self.last_event,
      events_by_name = copy_counts(self.events_by_name),
      terminal_width = width,
      terminal_height = height,
    }
  end

  return self
end

return performance_manager
]],
  },
  {
    path = "system/peripheral_manager.lua",
    content = [[
local peripheral_manager = {}

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    if type(value) == "table" then
      result[key] = copy_table(value)
    else
      result[key] = value
    end
  end
  return result
end

local function normalize_types(kind)
  if type(kind) == "table" then
    local result = {}
    for _, item in ipairs(kind) do
      table.insert(result, tostring(item))
    end
    table.sort(result)
    return result
  end
  if kind == nil then
    return {}
  end
  return { tostring(kind) }
end

local function has_type(types, wanted)
  for _, kind in ipairs(types or {}) do
    if kind == wanted then
      return true
    end
  end
  return false
end

function peripheral_manager.init(logger)
  local self = {
    logger = logger,
    devices = {},
    last_scan = 0,
  }

  function self:scan()
    local devices = {}
    if peripheral and peripheral.getNames and peripheral.getType then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_kind, kind = pcall(peripheral.getType, name)
        if ok_kind then
          local types = normalize_types(kind)
          local device = {
            id = name,
            name = name,
            type = types[1] or "unknown",
            types = types,
            available = true,
          }

          if has_type(types, "monitor") then
            local wrapped = peripheral.wrap(name)
            if wrapped and wrapped.getSize then
              local ok_size, width, height = pcall(wrapped.getSize)
              if ok_size then
                device.width = width
                device.height = height
              end
            end
          end

          table.insert(devices, device)
        elseif self.logger then
          self.logger:error("Peripheral konnte nicht gelesen werden: " .. tostring(name))
        end
      end
    end

    table.sort(devices, function(a, b)
      if a.type == b.type then
        return a.id < b.id
      end
      return a.type < b.type
    end)

    self.devices = devices
    self.last_scan = os.clock()
    return self:list()
  end

  function self:list(kind)
    local result = {}
    for _, device in ipairs(self.devices) do
      if not kind or has_type(device.types, kind) then
        table.insert(result, copy_table(device))
      end
    end
    return result
  end

  function self:refresh()
    return self:scan()
  end

  function self:summary()
    local counts = {}
    for _, device in ipairs(self.devices) do
      for _, kind in ipairs(device.types) do
        counts[kind] = (counts[kind] or 0) + 1
      end
    end
    return {
      total = #self.devices,
      counts = counts,
      last_scan = self.last_scan,
    }
  end

  self:scan()
  return self
end

return peripheral_manager
]],
  },
  {
    path = "system/sound_manager.lua",
    content = [[
local sound_manager = {}

local function has_type(kind, wanted)
  if type(kind) == "string" then
    return kind == wanted
  end
  if type(kind) == "table" then
    for _, item in ipairs(kind) do
      if item == wanted then
        return true
      end
    end
  end
  return false
end

local function clamp(value, min_value, max_value)
  value = tonumber(value) or min_value
  if value < min_value then
    return min_value
  end
  if value > max_value then
    return max_value
  end
  return value
end

function sound_manager.init(settings, logger)
  local self = {
    settings = settings,
    logger = logger,
    speakers = {},
  }

  function self:scan()
    local speakers = {}
    if peripheral and peripheral.getNames and peripheral.getType and peripheral.wrap then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_kind, kind = pcall(peripheral.getType, name)
        if ok_kind and has_type(kind, "speaker") then
          local ok_wrap, wrapped = pcall(peripheral.wrap, name)
          if ok_wrap and wrapped then
            table.insert(speakers, {
              id = name,
              device = wrapped,
            })
          end
        end
      end
    end
    table.sort(speakers, function(a, b)
      return a.id < b.id
    end)
    self.speakers = speakers
    return self:list()
  end

  function self:list()
    local result = {}
    for _, speaker in ipairs(self.speakers) do
      table.insert(result, {
        id = speaker.id,
      })
    end
    return result
  end

  function self:available()
    if #self.speakers == 0 then
      self:scan()
    end
    return #self.speakers > 0
  end

  function self:volume()
    return clamp(self.settings:get("system_sound_volume"), 0, 3)
  end

  function self:play_note(instrument, pitch)
    if not self:available() then
      return false, "Kein Speaker gefunden."
    end
    local volume = self:volume()
    local played = false
    for _, speaker in ipairs(self.speakers) do
      if speaker.device and speaker.device.playNote then
        local ok = pcall(speaker.device.playNote, instrument, volume, pitch)
        played = played or ok
      elseif speaker.device and speaker.device.playSound then
        local ok = pcall(speaker.device.playSound, "minecraft:block.note_block.pling", volume, 1)
        played = played or ok
      end
    end
    return played
  end

  function self:play(name)
    name = tostring(name or "")
    if name == "boot" then
      if self.settings:get("boot_sound") == false then
        return false, "Boot-Sound deaktiviert."
      end
      self:play_note("bell", 12)
      sleep(0.05)
      return self:play_note("bell", 16)
    elseif name == "shutdown" then
      if self.settings:get("shutdown_sound") == false then
        return false, "Shutdown-Sound deaktiviert."
      end
      self:play_note("bass", 8)
      sleep(0.05)
      return self:play_note("bass", 5)
    elseif name == "lock" then
      if self.settings:get("lock_sound") == false then
        return false, "Lock-Sound deaktiviert."
      end
      return self:play_note("bass", 10)
    elseif name == "unlock" then
      if self.settings:get("unlock_sound") == false then
        return false, "Unlock-Sound deaktiviert."
      end
      return self:play_note("bell", 15)
    elseif name == "print" then
      self:play_note("hat", 12)
      sleep(0.03)
      return self:play_note("bell", 17)
    end
    return false, "Unbekannter Sound."
  end

  function self:boot()
    local ok, err = self:play("boot")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Boot-Sound: " .. tostring(err))
    end
    return ok, err
  end

  function self:shutdown()
    local ok, err = self:play("shutdown")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Shutdown-Sound: " .. tostring(err))
    end
    return ok, err
  end

  function self:lock()
    local ok, err = self:play("lock")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Lock-Sound: " .. tostring(err))
    end
    return ok, err
  end

  function self:unlock()
    local ok, err = self:play("unlock")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Unlock-Sound: " .. tostring(err))
    end
    return ok, err
  end

  self:scan()
  return self
end

return sound_manager
]],
  },
  {
    path = "system/trash_manager.lua",
    content = [[
local trash_manager = {}

local protected_paths = {
  ["boot.lua"] = true,
  ["startup"] = true,
  ["startup.lua"] = true,
  ["system"] = true,
  ["lib"] = true,
  ["apps"] = true,
  ["plugins"] = true,
  ["data/settings.cfg"] = true,
  ["data/monitor_layout.cfg"] = true,
  ["data/trash"] = true,
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function normalize(path)
  path = tostring(path or "")
  if string.sub(path, 1, 1) == "/" then
    path = string.sub(path, 2)
  end
  return fs.combine("", path)
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y%m%d_%H%M%S")
  if ok and value then
    return value
  end
  return tostring(math.floor(os.clock() * 1000))
end

local function safe_name(path)
  local name = fs.getName(path)
  name = string.gsub(name, "[^%w%._%-]", "_")
  if name == "" then
    name = "datei"
  end
  return name
end

function trash_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/trash"),
    index_path = combine(root or "", "data/trash/index.cfg"),
    entries = {},
  }

  function self:ensure_dir()
    local data_dir = combine(self.root, "data")
    if not fs.exists(data_dir) then
      fs.makeDir(data_dir)
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:load()
    self:ensure_dir()
    if not fs.exists(self.index_path) then
      self.entries = {}
      self:save()
      return true
    end
    local handle = fs.open(self.index_path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.entries = loaded
      return true
    end
    self.entries = {}
    self:save()
    return false
  end

  function self:save()
    self:ensure_dir()
    local handle = fs.open(self.index_path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.entries))
    handle.close()
    return true
  end

  function self:is_protected(path)
    path = normalize(path)
    if path == "" then
      return true
    end
    for protected in pairs(protected_paths) do
      if path == protected or string.sub(path, 1, #protected + 1) == protected .. "/" then
        return true
      end
    end
    return false
  end

  function self:list()
    self:load()
    local result = {}
    for _, entry in ipairs(self.entries) do
      if fs.exists(entry.trash_path) then
        local item = {}
        for key, value in pairs(entry) do
          item[key] = value
        end
        table.insert(result, item)
      end
    end
    table.sort(result, function(a, b)
      return tostring(a.deleted_at) > tostring(b.deleted_at)
    end)
    return result
  end

  function self:move(path)
    self:load()
    local rel_path = normalize(path)
    local full_path = combine(self.root, rel_path)
    if rel_path == "" or not fs.exists(full_path) then
      return false, "Datei nicht gefunden."
    end
    if fs.isDir(full_path) then
      return false, "Ordner werden noch nicht in den Papierkorb verschoben."
    end
    if self:is_protected(rel_path) then
      return false, "Systemdatei ist geschuetzt."
    end

    local base = timestamp() .. "_" .. safe_name(rel_path)
    local trash_path = fs.combine(self.dir, base)
    local index = 1
    while fs.exists(trash_path) do
      trash_path = fs.combine(self.dir, base .. "_" .. tostring(index))
      index = index + 1
    end

    fs.move(full_path, trash_path)
    table.insert(self.entries, {
      original_path = rel_path,
      trash_path = trash_path,
      name = fs.getName(rel_path),
      deleted_at = timestamp(),
    })
    self:save()
    if self.logger then
      self.logger:info("Datei in Papierkorb verschoben: " .. rel_path)
    end
    return true
  end

  function self:restore(trash_path)
    self:load()
    for index, entry in ipairs(self.entries) do
      if entry.trash_path == trash_path or entry.name == trash_path then
        if not fs.exists(entry.trash_path) then
          table.remove(self.entries, index)
          self:save()
          return false, "Papierkorb-Datei fehlt."
        end
        local target = combine(self.root, normalize(entry.original_path))
        if fs.exists(target) then
          return false, "Zieldatei existiert bereits."
        end
        local dir = fs.getDir(target)
        if dir and dir ~= "" and not fs.exists(dir) then
          fs.makeDir(dir)
        end
        fs.move(entry.trash_path, target)
        table.remove(self.entries, index)
        self:save()
        if self.logger then
          self.logger:info("Datei aus Papierkorb wiederhergestellt: " .. tostring(entry.original_path))
        end
        return true
      end
    end
    return false, "Papierkorb-Eintrag nicht gefunden."
  end

  function self:empty()
    self:load()
    for _, entry in ipairs(self.entries) do
      if entry.trash_path and fs.exists(entry.trash_path) then
        fs.delete(entry.trash_path)
      end
    end
    self.entries = {}
    self:save()
    if self.logger then
      self.logger:info("Papierkorb geleert.")
    end
    return true
  end

  self:load()
  return self
end

return trash_manager
]],
  },
  {
    path = "system/printer_manager.lua",
    content = [[
local printer_manager = {}

local function has_type(kind, wanted)
  if type(kind) == "string" then
    return kind == wanted
  end
  if type(kind) == "table" then
    for _, item in ipairs(kind) do
      if item == wanted then
        return true
      end
    end
  end
  return false
end

local function split_lines(text)
  local result = {}
  for line in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    table.insert(result, line)
  end
  if #result == 0 then
    table.insert(result, "")
  end
  return result
end

function printer_manager.init(settings, sounds, logger)
  local self = {
    settings = settings,
    sounds = sounds,
    logger = logger,
    printers = {},
    last_status = "Bereit.",
  }

  function self:scan()
    local printers = {}
    if peripheral and peripheral.getNames and peripheral.getType and peripheral.wrap then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_type, kind = pcall(peripheral.getType, name)
        if ok_type and has_type(kind, "printer") then
          local ok_wrap, device = pcall(peripheral.wrap, name)
          if ok_wrap and device then
            table.insert(printers, {
              id = name,
              device = device,
            })
          end
        end
      end
    end
    table.sort(printers, function(a, b)
      return a.id < b.id
    end)
    self.printers = printers
    if #printers > 0 and (self.settings:get("default_printer") or "") == "" then
      self.settings:set("default_printer", printers[1].id)
    end
    return self:list()
  end

  function self:list()
    local result = {}
    local default_id = self.settings:get("default_printer") or ""
    for _, printer in ipairs(self.printers) do
      local paper = nil
      local ink = nil
      if printer.device and printer.device.getPaperLevel then
        local ok, value = pcall(printer.device.getPaperLevel)
        if ok then
          paper = value
        end
      end
      if printer.device and printer.device.getInkLevel then
        local ok, value = pcall(printer.device.getInkLevel)
        if ok then
          ink = value
        end
      end
      table.insert(result, {
        id = printer.id,
        default = printer.id == default_id,
        paper = paper,
        ink = ink,
      })
    end
    return result
  end

  function self:find(id)
    if #self.printers == 0 then
      self:scan()
    end
    id = id or self.settings:get("default_printer") or ""
    if id == "" and self.printers[1] then
      id = self.printers[1].id
    end
    for _, printer in ipairs(self.printers) do
      if printer.id == id then
        return printer
      end
    end
    return nil
  end

  function self:set_default(id)
    if not self:find(id) then
      return false, "Drucker nicht gefunden."
    end
    self.settings:set("default_printer", id)
    self.last_status = "Standarddrucker: " .. tostring(id)
    return true
  end

  function self:status()
    return {
      printers = self:list(),
      default_printer = self.settings:get("default_printer") or "",
      last_status = self.last_status,
    }
  end

  function self:print_text(text, title, id)
    local printer = self:find(id)
    if not printer or not printer.device then
      self.last_status = "Kein Drucker gefunden."
      return false, self.last_status
    end
    if not printer.device.newPage or not printer.device.endPage or not printer.device.write then
      self.last_status = "Drucker-API unvollstaendig."
      return false, self.last_status
    end

    local ok_page, err_page = pcall(printer.device.newPage)
    if not ok_page or err_page == false then
      self.last_status = "Neue Seite konnte nicht gestartet werden."
      return false, self.last_status
    end

    if printer.device.setPageTitle then
      pcall(printer.device.setPageTitle, tostring(title or "ShadowOS Druck"))
    end

    local width, height = 25, 21
    if printer.device.getPageSize then
      local ok_size, page_w, page_h = pcall(printer.device.getPageSize)
      if ok_size and page_w and page_h then
        width = page_w
        height = page_h
      end
    end

    local row = 1
    for _, line in ipairs(split_lines(text)) do
      while #line > 0 and row <= height do
        local part = string.sub(line, 1, width)
        line = string.sub(line, width + 1)
        if printer.device.setCursorPos then
          pcall(printer.device.setCursorPos, 1, row)
        end
        pcall(printer.device.write, part)
        row = row + 1
      end
      if row <= height and line == "" then
        row = row + 1
      end
      if row > height then
        break
      end
    end

    local ok_end, err_end = pcall(printer.device.endPage)
    if not ok_end or err_end == false then
      self.last_status = "Seite konnte nicht beendet werden."
      return false, self.last_status
    end

    if self.sounds then
      self.sounds:play("print")
    end
    self.last_status = "Gedruckt auf " .. tostring(printer.id)
    return true, self.last_status
  end

  function self:print_file(path, id)
    if not path or path == "" or not fs.exists(path) or fs.isDir(path) then
      self.last_status = "Datei nicht gefunden."
      return false, self.last_status
    end
    local handle = fs.open(path, "r")
    if not handle then
      self.last_status = "Datei konnte nicht gelesen werden."
      return false, self.last_status
    end
    local content = handle.readAll() or ""
    handle.close()
    return self:print_text(content, fs.getName(path), id)
  end

  self:scan()
  return self
end

return printer_manager
]],
  },
  {
    path = "system/display_manager.lua",
    content = [[
local display_manager = {}

local function call_all(targets, method, ...)
  for _, target in ipairs(targets) do
    local fn = target[method]
    if fn then
      pcall(fn, ...)
    end
  end
end

local function make_proxy(targets)
  local primary = targets[1]
  local state = {
    x = 1,
    y = 1,
    text = colors.white,
    background = colors.black,
    blink = false,
  }

  local proxy = {}

  function proxy.write(text)
    call_all(targets, "write", tostring(text or ""))
  end

  function proxy.blit(text, text_colors, background_colors)
    for _, target in ipairs(targets) do
      if target.blit then
        pcall(target.blit, text, text_colors, background_colors)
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
    if primary.getCursorPos then
      local ok, x, y = pcall(primary.getCursorPos)
      if ok then
        return x, y
      end
    end
    return state.x, state.y
  end

  function proxy.setCursorPos(x, y)
    state.x = x
    state.y = y
    call_all(targets, "setCursorPos", x, y)
  end

  function proxy.setCursorBlink(blink)
    state.blink = blink
    call_all(targets, "setCursorBlink", blink)
  end

  function proxy.getCursorBlink()
    return state.blink
  end

  function proxy.isColor()
    if primary.isColor then
      local ok, result = pcall(primary.isColor)
      if ok then
        return result
      end
    end
    return true
  end

  proxy.isColour = proxy.isColor

  function proxy.getSize()
    if primary.getSize then
      local ok, width, height = pcall(primary.getSize)
      if ok then
        return width, height
      end
    end
    return 51, 19
  end

  function proxy.scroll(lines)
    call_all(targets, "scroll", lines)
  end

  function proxy.setTextColor(color)
    state.text = color
    call_all(targets, "setTextColor", color)
  end

  proxy.setTextColour = proxy.setTextColor

  function proxy.getTextColor()
    return state.text
  end

  proxy.getTextColour = proxy.getTextColor

  function proxy.setBackgroundColor(color)
    state.background = color
    call_all(targets, "setBackgroundColor", color)
  end

  proxy.setBackgroundColour = proxy.setBackgroundColor

  function proxy.getBackgroundColor()
    return state.background
  end

  proxy.getBackgroundColour = proxy.getBackgroundColor

  function proxy.getPaletteColor(color)
    if primary.getPaletteColor then
      local ok, r, g, b = pcall(primary.getPaletteColor, color)
      if ok then
        return r, g, b
      end
    end
    return 0, 0, 0
  end

  proxy.getPaletteColour = proxy.getPaletteColor

  function proxy.setPaletteColor(color, r, g, b)
    call_all(targets, "setPaletteColor", color, r, g, b)
  end

  proxy.setPaletteColour = proxy.setPaletteColor

  return proxy
end

function display_manager.init(logger)
  local self = {
    logger = logger,
    native = term.current(),
    current_ids = { "terminal" },
    current_target = "terminal",
  }

  function self:restore()
    term.redirect(self.native)
    self.current_ids = { "terminal" }
    self.current_target = "terminal"
  end

  function self:wrap_display(display)
    if display.id == "terminal" then
      return self.native
    end
    if peripheral and peripheral.wrap then
      local wrapped = peripheral.wrap(display.id)
      if wrapped then
        if wrapped.setTextScale then
          pcall(wrapped.setTextScale, 0.5)
        end
        return wrapped
      end
    end
    return nil
  end

  function self:apply(displays)
    local targets = {}
    local ids = {}
    for _, display in ipairs(displays or {}) do
      local wrapped = self:wrap_display(display)
      if wrapped then
        table.insert(targets, wrapped)
        table.insert(ids, display.id)
      end
    end

    if #targets == 0 then
      targets = { self.native }
      ids = { "terminal" }
    end

    if #targets == 1 then
      term.redirect(targets[1])
    else
      term.redirect(make_proxy(targets))
    end

    self.current_ids = ids
    self.current_target = ids[1] or "terminal"
    if self.logger then
      self.logger:boot("Display-Ausgabe: " .. table.concat(ids, ","))
    end
    return true
  end

  function self:current()
    return {
      id = self.current_target,
      ids = self.current_ids,
    }
  end

  function self:accepts_touch(side)
    for _, id in ipairs(self.current_ids) do
      if id == side then
        return true
      end
    end
    return false
  end

  return self
end

return display_manager
]],
  },
  {
    path = "system/animation_manager.lua",
    content = [[
local animation_manager = {}

local function center_text(y, text, color)
  local width = term.getSize()
  term.setTextColor(color or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

local function progress(y, label, steps, color, duration)
  local width = term.getSize()
  local bar_width = math.min(28, math.max(10, width - 14))
  local delay = tonumber(duration) or 1
  delay = math.max(0, math.min(5, delay))
  delay = steps > 0 and (delay / steps) or 0
  for step = 1, steps do
    term.setCursorPos(math.max(1, math.floor((width - bar_width) / 2) + 1), y)
    term.setTextColor(color or colors.cyan)
    local filled = math.floor((step / steps) * bar_width)
    term.write(string.rep("#", filled) .. string.rep("-", bar_width - filled))
    term.setCursorPos(math.max(1, math.floor((width - #label) / 2) + 1), y + 1)
    term.write(label)
    if delay > 0 then
      sleep(delay)
    end
  end
end

function animation_manager.init(logger)
  local self = {
    logger = logger,
  }

  function self:boot(name, duration)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), tostring(name or "ShadowOS"), colors.cyan)
    progress(math.max(4, math.floor(height / 2)), "System wird gestartet", 12, colors.cyan, duration)
  end

  function self:shutdown(label, duration)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), "ShadowOS", colors.cyan)
    progress(math.max(4, math.floor(height / 2)), label or "System wird beendet", 10, colors.red, duration or 0.6)
  end

  return self
end

return animation_manager
]],
  },
  {
    path = "system/screensaver_manager.lua",
    content = [[
local screensaver_manager = {}

local modes = {
  { id = "matrix", name = "Matrix-Rain" },
  { id = "starfield", name = "Starfield" },
  { id = "logo", name = "ShadowOS Logo" },
}

local function known(id)
  for _, mode in ipairs(modes) do
    if mode.id == id then
      return true
    end
  end
  return false
end

local function copy_modes()
  local result = {}
  for _, mode in ipairs(modes) do
    table.insert(result, {
      id = mode.id,
      name = mode.name,
    })
  end
  return result
end

local function center_text(y, text, fg, bg)
  local width = term.getSize()
  term.setBackgroundColor(bg or colors.black)
  term.setTextColor(fg or colors.white)
  term.setCursorPos(math.max(1, math.floor((width - #text) / 2) + 1), y)
  term.write(text)
end

function screensaver_manager.init(settings, logger)
  local self = {
    settings = settings,
    logger = logger,
    frame = 0,
  }

  function self:list()
    return copy_modes()
  end

  function self:current()
    local id = self.settings:get("screensaver") or "matrix"
    if known(id) then
      return id
    end
    return "matrix"
  end

  function self:set(id)
    if not known(id) then
      return false, "Bildschirmschoner nicht verfuegbar."
    end
    self.settings:set("screensaver", id)
    return true
  end

  function self:enabled()
    return self.settings:get("screensaver_enabled") ~= false
  end

  function self:toggle()
    local value = not self:enabled()
    self.settings:set("screensaver_enabled", value)
    return value
  end

  function self:next()
    local current = self:current()
    for index, mode in ipairs(modes) do
      if mode.id == current then
        local next_index = index + 1
        if next_index > #modes then
          next_index = 1
        end
        self:set(modes[next_index].id)
        return modes[next_index].id
      end
    end
    self:set(modes[1].id)
    return modes[1].id
  end

  function self:draw_matrix(width, height)
    term.setBackgroundColor(colors.black)
    term.clear()
    for x = 1, width, 2 do
      local y = ((x * 3 + self.frame) % math.max(1, height - 2)) + 1
      term.setCursorPos(x, y)
      term.setTextColor(colors.lime)
      term.write(string.char(48 + ((x + self.frame) % 10)))
      if y > 1 then
        term.setCursorPos(x, y - 1)
        term.setTextColor(colors.green)
        term.write("|")
      end
    end
  end

  function self:draw_starfield(width, height)
    term.setBackgroundColor(colors.black)
    term.clear()
    for index = 1, math.floor((width * height) / 22) do
      local x = ((index * 7 + self.frame * 2) % width) + 1
      local y = ((index * 5 + self.frame) % math.max(1, height - 1)) + 1
      term.setCursorPos(x, y)
      term.setTextColor((index + self.frame) % 3 == 0 and colors.lightGray or colors.white)
      term.write((index + self.frame) % 4 == 0 and "+" or ".")
    end
  end

  function self:draw_logo(width, height)
    term.setBackgroundColor(colors.black)
    term.clear()
    local y = math.max(2, math.floor(height / 2) - 2)
    local color = self.frame % 2 == 0 and colors.cyan or colors.blue
    center_text(y, "ShadowOS", color, colors.black)
    center_text(y + 2, "screensaver", colors.lightGray, colors.black)
    local bar = math.min(width - 6, 30)
    local fill = (self.frame % bar) + 1
    term.setCursorPos(math.max(1, math.floor((width - bar) / 2) + 1), y + 4)
    term.setTextColor(colors.cyan)
    term.write(string.rep("#", fill) .. string.rep("-", bar - fill))
  end

  function self:draw(label)
    self.frame = self.frame + 1
    local width, height = term.getSize()
    local mode = self:enabled() and self:current() or "logo"
    if mode == "matrix" then
      self:draw_matrix(width, height)
    elseif mode == "starfield" then
      self:draw_starfield(width, height)
    else
      self:draw_logo(width, height)
    end
    center_text(height, label or "Klicken oder Taste druecken zum Entsperren", colors.white, colors.black)
  end

  return self
end

return screensaver_manager
]],
  },
  {
    path = "system/statistics_manager.lua",
    content = [[
local statistics_manager = {}
local work_counter = 0
local unpack_args = table.unpack or unpack

local function maybe_yield()
  work_counter = work_counter + 1
  if work_counter % 150 == 0 and os.queueEvent and os.pullEvent then
    os.queueEvent("shadowos_stats_yield")
    local event = { os.pullEvent() }
    if event[1] ~= "shadowos_stats_yield" and os.queueEvent and unpack_args then
      os.queueEvent(unpack_args(event))
    end
  end
end

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function safe_list(path)
  if not safe_exists(path) or not safe_is_dir(path) then
    return {}
  end
  local ok, result = pcall(fs.list, path)
  if ok and type(result) == "table" then
    return result
  end
  return {}
end

local function ensure_dir(path)
  if not path or path == "" or path == "." then
    return true
  end
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    ensure_dir(parent)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path)
end

local function is_real_timestamp(value)
  return type(value) == "string" and string.match(value, "^%d%d%d%d%-%d%d%-%d%d") ~= nil
end

local function shadow_timestamp(kernel)
  local date = "01.01.2000"
  if kernel and kernel.minecraft_date and kernel.minecraft_date.format then
    date = kernel.minecraft_date:format()
  end
  local time = "00:00"
  if textutils and textutils.formatTime and os.time then
    local ok, value = pcall(function()
      return textutils.formatTime(os.time(), true)
    end)
    if ok and value then
      time = tostring(value)
    end
  end
  return date .. " " .. time
end

local function read_table(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return {}
  end
  local ok_open, handle = pcall(fs.open, path, "r")
  if not ok_open or not handle then
    return {}
  end
  local ok_read, content = pcall(function()
    return handle.readAll()
  end)
  pcall(function()
    handle.close()
  end)
  if not ok_read then
    return {}
  end
  local ok_parse, data = pcall(textutils.unserialize, content or "")
  if ok_parse and type(data) == "table" then
    return data
  end
  return {}
end

local function write_table(path, data)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not ensure_dir(dir) then
    return false
  end
  local ok_open, handle = pcall(fs.open, path, "w")
  if not ok_open or not handle then
    return false
  end
  local ok_write = pcall(function()
    handle.write(textutils.serialize(data or {}))
  end)
  local ok_close = pcall(function()
    handle.close()
  end)
  return ok_write and ok_close
end

local function safe_size(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return 0
  end
  local ok, value = pcall(fs.getSize, path)
  if ok and type(value) == "number" then
    return value
  end
  return 0
end

local function scan_tree(path)
  maybe_yield()
  local result = {
    files = 0,
    dirs = 0,
    size = 0,
  }
  if not safe_exists(path) then
    return result
  end
  if not safe_is_dir(path) then
    result.files = 1
    result.size = safe_size(path)
    return result
  end
  result.dirs = 1
  for _, child in ipairs(safe_list(path)) do
    maybe_yield()
    local child_stats = scan_tree(fs.combine(path, child))
    result.files = result.files + child_stats.files
    result.dirs = result.dirs + child_stats.dirs
    result.size = result.size + child_stats.size
  end
  return result
end

local function count_matching(path, suffix)
  local count = 0
  for _, child in ipairs(safe_list(path)) do
    maybe_yield()
    local child_path = fs.combine(path, child)
    if safe_is_dir(child_path) then
      count = count + count_matching(child_path, suffix)
    elseif not suffix or string.sub(child, -#suffix) == suffix then
      count = count + 1
    end
  end
  return count
end

local function storage_value(method, path)
  if not fs[method] then
    return nil
  end
  local ok, value = pcall(fs[method], path)
  if ok and type(value) == "number" then
    return value
  end
  return nil
end

local function format_bytes(value)
  if type(value) ~= "number" then
    return "unbekannt"
  end
  local units = { "B", "KB", "MB", "GB" }
  local index = 1
  while value >= 1024 and index < #units do
    value = value / 1024
    index = index + 1
  end
  if index == 1 then
    return tostring(math.floor(value)) .. " " .. units[index]
  end
  return string.format("%.1f %s", value, units[index])
end

local function warning_for_percent(percent)
  if type(percent) ~= "number" then
    return nil
  end
  if percent > 90 then
    return "red"
  elseif percent > 80 then
    return "yellow"
  end
  return nil
end

function statistics_manager.init(kernel)
  local self = {
    kernel = kernel,
    root = kernel.root or "",
    path = combine(kernel.root or "", "data/statistics.cfg"),
    state = {},
    cache = nil,
    cache_at = 0,
  }

  function self:load()
    self.state = read_table(self.path)
    if self.state.time_basis ~= "shadowos" then
      self.state.installed_at = shadow_timestamp(self.kernel)
      if is_real_timestamp(self.state.last_boot) then
        self.state.last_boot = "unbekannt"
      end
      if is_real_timestamp(self.state.last_shutdown) then
        self.state.last_shutdown = "unbekannt"
      end
      if is_real_timestamp(self.state.last_update) then
        self.state.last_update = "unbekannt"
      end
      self.state.time_basis = "shadowos"
    end
    if not self.state.installed_at or self.state.installed_at == "" then
      self.state.installed_at = shadow_timestamp(self.kernel)
    end
    self.state.boot_count = tonumber(self.state.boot_count) or 0
    self.state.reboot_count = tonumber(self.state.reboot_count) or 0
    self.state.last_boot = self.state.last_boot or "unbekannt"
    self.state.last_shutdown = self.state.last_shutdown or "unbekannt"
    self.state.last_update = self.state.last_update or "unbekannt"
    self:save()
  end

  function self:save()
    return write_table(self.path, self.state)
  end

  function self:record_boot()
    self.state.boot_count = (tonumber(self.state.boot_count) or 0) + 1
    self.state.last_boot = shadow_timestamp(self.kernel)
    self.state.time_basis = "shadowos"
    self.cache = nil
    self:save()
  end

  function self:record_shutdown(kind)
    self.state.last_shutdown = shadow_timestamp(self.kernel)
    self.state.time_basis = "shadowos"
    if kind == "reboot" then
      self.state.reboot_count = (tonumber(self.state.reboot_count) or 0) + 1
    end
    self.cache = nil
    self:save()
  end

  function self:storage()
    local probe = self.root ~= "" and self.root or "/"
    local free = storage_value("getFreeSpace", probe)
    local capacity = storage_value("getCapacity", probe)
    local used = nil
    local percent = nil
    if type(free) == "number" and type(capacity) == "number" and capacity > 0 then
      used = math.max(0, capacity - free)
      percent = (used / capacity) * 100
    end
    return {
      total = capacity,
      used = used,
      free = free,
      percent = percent,
      total_text = format_bytes(capacity),
      used_text = format_bytes(used),
      free_text = format_bytes(free),
      percent_text = percent and string.format("%.0f%%", percent) or "unbekannt",
      warning = warning_for_percent(percent),
    }
  end

  function self:taskbar_text()
    local storage = self:storage()
    if type(storage.percent) == "number" then
      return "DISK " .. string.format("%.0f%%", storage.percent)
    end
    return "DISK ?"
  end

  function self:warning_for_percent(percent)
    return warning_for_percent(percent)
  end

  function self:folder_analysis()
    local folders = {
      { id = "backups", path = "data/backups", label = "Backups" },
      { id = "snapshots", path = "data/snapshots", label = "Snapshots" },
      { id = "logs", path = "data/logs", label = "Logs" },
      { id = "wallpapers", path = "data/wallpapers", label = "Wallpaper" },
      { id = "themes", path = "data/themes", label = "Themes" },
      { id = "apps", path = "apps", label = "Apps" },
      { id = "system", path = "system", label = "System" },
      { id = "notes", path = "data/notes", label = "Notes" },
      { id = "paint", path = "data/paint", label = "Paint" },
    }
    local result = {}
    for _, folder in ipairs(folders) do
      local stats = scan_tree(combine(self.root, folder.path))
      table.insert(result, {
        id = folder.id,
        label = folder.label,
        path = folder.path,
        files = stats.files,
        dirs = stats.dirs,
        size = stats.size,
        size_text = format_bytes(stats.size),
      })
    end
    table.sort(result, function(a, b)
      return (a.size or 0) > (b.size or 0)
    end)
    return result
  end

  function self:update_info()
    if self.kernel.changelog and self.kernel.changelog.summary then
      local summary = self.kernel.changelog:summary()
      return {
        version = summary.current_version or self.kernel.version,
        created = summary.last_update or self.state.last_update or "unbekannt",
      }
    end
    local manifest = read_table(combine(self.root, "data/update_manifest.cfg"))
    return {
      version = manifest.version or self.kernel.version,
      created = self.state.last_update or "unbekannt",
    }
  end

  function self:app_counts()
    local apps = self.kernel.app_manager and self.kernel.app_manager:list(true) or {}
    local games = 0
    for _, app in ipairs(apps) do
      if app.category == "games" then
        games = games + 1
      end
    end
    return #apps, games
  end

  function self:collect()
    local now = os.clock()
    if self.cache and now - (self.cache_at or 0) < 15 then
      self.cache.uptime = os.clock()
      self.cache.storage = self:storage()
      self.cache.taskbar_storage_enabled = self.kernel.settings:get("taskbar_storage") == true
      return self.cache
    end
    work_counter = 0
    local root_stats = scan_tree(self.root ~= "" and self.root or "/")
    local storage = self:storage()
    local app_count, game_count = self:app_counts()
    local update_info = self:update_info()
    local crash_count = self.kernel.crashes and #self.kernel.crashes:list() or count_matching(combine(self.root, "data/crashes"), ".log")
    local backup_count = self.kernel.backups and #self.kernel.backups:list() or count_matching(combine(self.root, "data/backups"), ".cfg")
    local contact_count = self.kernel.contacts and self.kernel.contacts.count and self.kernel.contacts:count() or 0
    local shadownet = self.kernel.shadownet and self.kernel.shadownet.summary and self.kernel.shadownet:summary() or {}
    local snapshot_count = count_matching(combine(self.root, "data/snapshots"), ".json")
    if self.kernel.backups and self.kernel.backups.list_kind then
      snapshot_count = snapshot_count + #self.kernel.backups:list_kind("snapshot")
    end
    local collected = {
      version = self.kernel.display_version or self.kernel.version,
      raw_version = self.kernel.version,
      installed_at = self.state.installed_at or "unbekannt",
      last_update = update_info.created,
      update_version = update_info.version,
      app_count = app_count,
      file_count = root_stats.files,
      theme_count = count_matching(combine(self.root, "data/themes"), ".cfg"),
      wallpaper_count = count_matching(combine(self.root, "data/wallpapers")),
      game_count = game_count,
      language_count = self.kernel.language and #self.kernel.language:list() or count_matching(combine(self.root, "data/lang"), ".lua"),
      contact_count = contact_count,
      shadownet_profile_count = tonumber(shadownet.profile_count) or 0,
      shadownet_message_count = tonumber(shadownet.message_count) or 0,
      shadownet_draft_count = tonumber(shadownet.draft_count) or 0,
      shadownet_archived_message_count = tonumber(shadownet.archived_message_count) or 0,
      shadownet_company_count = tonumber(shadownet.company_count) or 0,
      shadownet_company_member_count = tonumber(shadownet.company_member_count) or 0,
      shadownet_company_average_members = tonumber(shadownet.average_company_members) or 0,
      shadownet_faction_count = tonumber(shadownet.faction_count) or 0,
      shadownet_faction_member_count = tonumber(shadownet.faction_member_count) or 0,
      shadownet_faction_company_count = tonumber(shadownet.faction_company_count) or 0,
      shadownet_faction_average_members = tonumber(shadownet.average_faction_members) or 0,
      uptime = os.clock(),
      boot_count = tonumber(self.state.boot_count) or 0,
      reboot_count = tonumber(self.state.reboot_count) or 0,
      last_boot = self.state.last_boot or "unbekannt",
      last_shutdown = self.state.last_shutdown or "unbekannt",
      crash_count = crash_count,
      log_count = count_matching(combine(self.root, "data/logs")),
      backup_count = backup_count,
      snapshot_count = snapshot_count,
      storage = storage,
      folders = self:folder_analysis(),
      developer = {
        enabled = self.kernel.settings:get("developer_mode") == true,
        available = self.kernel.developer ~= nil,
        events = self.kernel.developer and #self.kernel.developer:list_events() or 0,
      },
      taskbar_storage_enabled = self.kernel.settings:get("taskbar_storage") == true,
    }
    self.cache = collected
    self.cache_at = now
    return collected
  end

  self:load()
  return self
end

return statistics_manager
]],
  },
  {
    path = "system/changelog_manager.lua",
    content = [[
local changelog_manager = {}

local release_history = {
  {
    version = "0.1.0",
    display = "ShadowOS Alpha 1.0",
    date = "Vor Alpha 1.1",
    new = {
      "Desktop, Taskleiste und Startmenue",
      "Fenster-System und App-Manager",
      "Basis-Apps: Terminal, Dateien, Einstellungen, Chat, Notizen, Paint und Spiele",
    },
    improved = {
      "Erste Monitor- und Touch-Grundlagen",
    },
    fixed = {
      "Stabiler lokaler Start ueber Installer",
    },
  },
  {
    version = "0.1.1",
    display = "ShadowOS Alpha 1.1",
    date = "Aktueller Projektstand",
    new = {
      "Update- und Reparaturmodus",
      "Desktop-Editor",
      "Sperrbildschirm und Bildschirmschoner",
      "ShadowOS Statistics",
      "Changelog-System",
      "Lokale ShadowNet Messages mit Posteingang, Gesendet, Entwuerfen und Archiv",
      "Lokales Firmen-System mit Kontaktmitgliedern, Rollen und Suche",
      "Lokales Fraktions-System mit Firmenzuordnung, Kontaktmitgliedern und Raengen",
      "Developer Tools mit Log Viewer, Crash Viewer, Performance Monitor und ShadowNet-Diagnose",
    },
    improved = {
      "Monitor-Bedienung und Bildschirmtastatur",
      "Speicher- und Log-Robustheit",
      "App-Manager und Desktop-Synchronisierung",
    },
    fixed = {
      "Unlock- und Screensaver-Uebergaenge",
      "Statistics-Rendering, ShadowOS-Zeitbasis und Live-Uptime",
      "Update-Paket uebernimmt Systemfixes zuverlaessig",
    },
  },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function safe_exists(path)
  local ok, result = pcall(fs.exists, path)
  return ok and result == true
end

local function safe_is_dir(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function ensure_dir(path)
  if not path or path == "" or path == "." then
    return true
  end
  if safe_exists(path) then
    return safe_is_dir(path)
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    ensure_dir(parent)
  end
  local ok = pcall(fs.makeDir, path)
  return ok and safe_exists(path)
end

local function read_table(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return {}
  end
  local ok_open, handle = pcall(fs.open, path, "r")
  if not ok_open or not handle then
    return {}
  end
  local ok_read, content = pcall(function()
    return handle.readAll()
  end)
  pcall(function()
    handle.close()
  end)
  if not ok_read then
    return {}
  end
  local ok_parse, data = pcall(textutils.unserialize, content or "")
  if ok_parse and type(data) == "table" then
    return data
  end
  return {}
end

local function write_table(path, data)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not ensure_dir(dir) then
    return false
  end
  local ok_open, handle = pcall(fs.open, path, "w")
  if not ok_open or not handle then
    return false
  end
  local ok_write = pcall(function()
    handle.write(textutils.serialize(data or {}))
  end)
  local ok_close = pcall(function()
    handle.close()
  end)
  return ok_write and ok_close
end

local function copy_list(source)
  local result = {}
  for _, value in ipairs(source or {}) do
    table.insert(result, value)
  end
  return result
end

local function copy_entries(source)
  local result = {}
  for _, item in ipairs(source or {}) do
    local copy = {}
    for key, value in pairs(item) do
      if type(value) == "table" then
        copy[key] = copy_list(value)
      else
        copy[key] = value
      end
    end
    table.insert(result, copy)
  end
  return result
end

local function is_real_timestamp(value)
  return type(value) == "string" and string.match(value, "^%d%d%d%d%-%d%d%-%d%d") ~= nil
end

local function shadow_timestamp(kernel)
  local date = "01.01.2000"
  if kernel and kernel.minecraft_date and kernel.minecraft_date.format then
    date = kernel.minecraft_date:format()
  else
    local settings = kernel and kernel.settings
    local day = settings and tonumber(settings:get("minecraft_day")) or 0
    date = "Tag " .. tostring(math.floor(day or 0))
  end
  local time = "00:00"
  if textutils and textutils.formatTime and os.time then
    local ok, value = pcall(function()
      return textutils.formatTime(os.time(), true)
    end)
    if ok and value then
      time = tostring(value)
    end
  end
  return date .. " " .. time
end

local function count(list)
  if type(list) ~= "table" then
    return 0
  end
  return #list
end

function changelog_manager.init(kernel)
  local self = {
    kernel = kernel,
    root = kernel.root or "",
    path = combine(kernel.root or "", "data/changelog.cfg"),
    dir = combine(kernel.root or "", "data/changelog"),
    state = {},
  }

  function self:current_version()
    return tostring(self.kernel.version or "unbekannt")
  end

  function self:display_version()
    return tostring(self.kernel.display_version or self:current_version())
  end

  function self:read_statistics_install_date()
    local stats = read_table(combine(self.root, "data/statistics.cfg"))
    if type(stats.installed_at) == "string" and stats.installed_at ~= "" and not is_real_timestamp(stats.installed_at) then
      return stats.installed_at
    end
    return nil
  end

  function self:ensure_state()
    ensure_dir(self.dir)
    if type(self.state) ~= "table" then
      self.state = {}
    end
    self.state.schema_version = 1
    self.state.current_version = tostring(self.state.current_version or self:current_version())
    self.state.display_version = tostring(self.state.display_version or self:display_version())
    self.state.build_version = tostring(self.state.build_version or self:current_version())
    self.state.installed_at = self.state.installed_at or self:read_statistics_install_date() or shadow_timestamp(self.kernel)
    self.state.last_update = self.state.last_update or "unbekannt"
    self.state.last_seen_version = tostring(self.state.last_seen_version or self.state.current_version)
    self.state.pending_whats_new = self.state.pending_whats_new == true
    self.state.pending_version = self.state.pending_version or ""
    if type(self.state.updates) ~= "table" then
      self.state.updates = {}
    end
    if type(self.state.developer_notes) ~= "table" then
      self.state.developer_notes = {}
    end
  end

  function self:load()
    self.state = read_table(self.path)
    self:ensure_state()
    self:save()
  end

  function self:save()
    self.state.display_version = self:display_version()
    self.state.build_version = self:current_version()
    return write_table(self.path, self.state)
  end

  function self:record_update(from_version, to_version, source, details)
    details = details or {}
    from_version = tostring(from_version or "unbekannt")
    to_version = tostring(to_version or self:current_version())
    local stamp = shadow_timestamp(self.kernel)
    local entry = {
      from_version = from_version,
      to_version = to_version,
      display_version = self:display_version(),
      installed_at = stamp,
      source = tostring(source or "local"),
      changed_count = tonumber(details.changed_count) or count(details.changed),
      added_count = tonumber(details.added_count) or count(details.added),
      removed_count = tonumber(details.removed_count) or count(details.removed),
      note = tostring(details.note or ""),
    }
    table.insert(self.state.updates, entry)
    self.state.current_version = to_version
    self.state.display_version = self:display_version()
    self.state.build_version = self:current_version()
    self.state.last_update = stamp
    self.state.pending_whats_new = from_version ~= to_version
    self.state.pending_version = self.state.pending_whats_new and to_version or ""
    self:save()
    return entry
  end

  function self:record_version_state(source)
    local current = self:current_version()
    local previous = tostring(self.state.current_version or current)
    if previous ~= current then
      return self:record_update(previous, current, source or "boot_detected", {
        note = "Versionswechsel beim Start erkannt.",
      })
    end
    self.state.current_version = current
    self.state.display_version = self:display_version()
    self.state.build_version = current
    self:save()
    return nil
  end

  function self:summary()
    return {
      current_version = self:current_version(),
      display_version = self:display_version(),
      build_version = self:current_version(),
      installed_at = self.state.installed_at or "unbekannt",
      last_update = self.state.last_update or "unbekannt",
      update_count = #self.state.updates,
      release_count = #release_history,
      pending_whats_new = self.state.pending_whats_new == true,
      pending_version = self.state.pending_version or "",
      last_seen_version = self.state.last_seen_version or self:current_version(),
    }
  end

  function self:releases()
    return copy_entries(release_history)
  end

  function self:updates()
    return copy_entries(self.state.updates)
  end

  function self:developer_notes()
    return copy_entries(self.state.developer_notes)
  end

  function self:has_pending_whats_new()
    return self.state.pending_whats_new == true
  end

  function self:acknowledge_whats_new()
    self.state.last_seen_version = self:current_version()
    self.state.pending_whats_new = false
    self.state.pending_version = ""
    return self:save()
  end

  self:load()
  self:record_version_state("boot")
  return self
end

return changelog_manager
]],
  },
  {
    path = "system/on_screen_keyboard.lua",
    content = [[
local on_screen_keyboard = {}

local rows = {
  "1234567890",
  "qwertyuiop",
  "asdfghjkl",
  "zxcvbnm.-_",
}

local function key_at(x, y, origin_x, origin_y)
  local row_index = y - origin_y + 1
  local row = rows[row_index]
  if row then
    local col = x - origin_x + 1
    if col >= 1 and col <= #row then
      return string.sub(row, col, col)
    end
  end
  local button_y = origin_y + #rows + 1
  if y == button_y then
    if x >= origin_x and x < origin_x + 5 then
      return "space"
    elseif x >= origin_x + 7 and x < origin_x + 11 then
      return "backspace"
    elseif x >= origin_x + 13 and x < origin_x + 18 then
      return "enter"
    elseif x >= origin_x + 20 and x < origin_x + 25 then
      return "cancel"
    end
  end
  return nil
end

function on_screen_keyboard.init(logger)
  local self = {
    logger = logger,
  }

  function self:key_at(x, y, origin_x, origin_y)
    return key_at(x, y, origin_x or 2, origin_y or 6)
  end

  function self:draw(title, value, origin_x, origin_y)
    origin_x = origin_x or 2
    origin_y = origin_y or 4
    local width = term.getSize()
    term.setBackgroundColor(colors.gray)
    term.setTextColor(colors.white)
    term.setCursorPos(origin_x, origin_y - 3)
    term.write(string.sub(tostring(title or "Eingabe") .. " [move]", 1, math.max(1, width - origin_x)))
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.lime)
    term.setCursorPos(origin_x, origin_y - 2)
    term.write(string.sub(tostring(value or "") .. "_", 1, math.max(1, width - origin_x)))
    term.setBackgroundColor(colors.gray)
    term.setTextColor(colors.white)
    for index, row in ipairs(rows) do
      term.setCursorPos(origin_x, origin_y + index - 1)
      term.write(row)
    end
    term.setCursorPos(origin_x, origin_y + #rows + 1)
    term.write("[spc]  [<-]  [ok]  [esc]")
  end

  function self:apply(value, key)
    value = tostring(value or "")
    if key == "space" then
      return value .. " ", nil
    elseif key == "backspace" then
      return string.sub(value, 1, -2), nil
    elseif key == "enter" then
      return value, "enter"
    elseif key == "cancel" then
      return value, "cancel"
    elseif type(key) == "string" and #key == 1 then
      return value .. key, nil
    end
    return value, nil
  end

  function self:clamp_position(x, y)
    local width, height = term.getSize()
    local max_x = math.max(1, width - 25)
    local max_y = math.max(4, height - #rows - 2)
    return math.max(1, math.min(max_x, x or 1)), math.max(4, math.min(max_y, y or 4))
  end

  function self:input(title, initial)
    local value = tostring(initial or "")
    local origin_x = 2
    local origin_y = 6
    local moving = false
    while true do
      self:draw(title, value, origin_x, origin_y)
      local event = { os.pullEvent() }
      if event[1] == "char" then
        value = value .. tostring(event[2] or "")
      elseif event[1] == "key" then
        if event[2] == keys.backspace then
          value = string.sub(value, 1, -2)
        elseif event[2] == keys.enter then
          return true, value
        elseif event[2] == keys.escape then
          return false, value
        elseif event[2] == keys.space then
          value = value .. " "
        end
      elseif event[1] == "mouse_click" or event[1] == "monitor_touch" then
        local x = event[1] == "monitor_touch" and event[3] or event[3]
        local y = event[1] == "monitor_touch" and event[4] or event[4]
        if moving then
          origin_x, origin_y = self:clamp_position(x, y + 3)
          moving = false
        elseif y == origin_y - 3 then
          moving = true
          if self.logger then
            self.logger:debug("Bildschirmtastatur-Verschiebung gestartet")
          end
        else
        local key = self:key_at(x, y, origin_x, origin_y)
        local action
        value, action = self:apply(value, key)
        if action == "enter" then
          return true, value
        elseif action == "cancel" then
          return false, value
        end
        end
      end
    end
  end

  return self
end

return on_screen_keyboard
]],
  },
  {
    path = "system/monitor_manager.lua",
    content = [[
local monitor_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    if type(value) == "table" then
      result[key] = copy_table(value)
    else
      result[key] = value
    end
  end
  return result
end

local function is_monitor_type(kind)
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

local monitor_roles = {
  "desktop",
  "chat",
  "dashboard",
  "status",
  "unassigned",
}

function monitor_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    path = combine(root or "", "data/monitor_layout.cfg"),
    layout_data = {
      roles = {
        terminal = "desktop",
      },
    },
    displays = {},
    last_scan = 0,
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      if self.logger then
        self.logger:error("Monitor-Layout konnte nicht gespeichert werden.")
      end
      return false
    end
    handle.write(textutils.serialize(self.layout_data))
    handle.close()
    return true
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.layout_data = loaded
      self.layout_data.roles = self.layout_data.roles or {}
      self.layout_data.roles.terminal = self.layout_data.roles.terminal or "desktop"
      return true
    end
    self.layout_data = {
      roles = {
        terminal = "desktop",
      },
    }
    self:save()
    return false
  end

  function self:display_exists(display_id)
    for _, display in ipairs(self.displays) do
      if display.id == display_id then
        return true
      end
    end
    return false
  end

  function self:scan()
    local width, height = term.getSize()
    local displays = {
      {
        id = "terminal",
        kind = "terminal",
        role = self.layout_data.roles.terminal or "desktop",
        width = width,
        height = height,
        primary = true,
        available = true,
      },
    }

    if peripheral and peripheral.getNames and peripheral.getType then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_kind, kind = pcall(peripheral.getType, name)
        if ok_kind and is_monitor_type(kind) then
          local monitor = peripheral.wrap(name)
          local monitor_width, monitor_height = nil, nil
          if monitor and monitor.getSize then
            local ok_size, w, h = pcall(monitor.getSize)
            if ok_size then
              monitor_width = w
              monitor_height = h
            end
          end
          table.insert(displays, {
            id = name,
            kind = "monitor",
            role = self.layout_data.roles[name] or "unassigned",
            width = monitor_width,
            height = monitor_height,
            primary = false,
            available = true,
          })
        end
      end
    end

    table.sort(displays, function(a, b)
      if a.id == "terminal" then
        return true
      end
      if b.id == "terminal" then
        return false
      end
      return a.id < b.id
    end)

    self.displays = displays
    self.last_scan = os.clock()
    return self:list()
  end

  function self:list()
    local result = {}
    for _, display in ipairs(self.displays) do
      table.insert(result, copy_table(display))
    end
    return result
  end

  function self:refresh()
    return self:scan()
  end

  function self:assign(display_id, role)
    display_id = tostring(display_id or "")
    role = tostring(role or "unassigned")
    self:scan()
    if not self:display_exists(display_id) then
      return false, "Display nicht gefunden: " .. display_id
    end
    self.layout_data.roles[display_id] = role
    self:save()
    self:scan()
    return true
  end

  function self:next_role(display_id)
    self:scan()
    local current = self.layout_data.roles[display_id] or "unassigned"
    local next_index = 1
    for index, role in ipairs(monitor_roles) do
      if role == current then
        next_index = index + 1
        break
      end
    end
    if next_index > #monitor_roles then
      next_index = 1
    end
    local next_role = monitor_roles[next_index]
    local ok, err = self:assign(display_id, next_role)
    if not ok then
      return false, err
    end
    return true, next_role
  end

  function self:roles()
    local result = {}
    for _, role in ipairs(monitor_roles) do
      table.insert(result, role)
    end
    return result
  end

  function self:desktop_targets()
    if #self.displays == 0 then
      self:scan()
    end

    local monitors = {}
    local terminal_display = nil
    for _, display in ipairs(self.displays) do
      if display.id == "terminal" then
        terminal_display = display
      elseif display.role == "desktop" then
        table.insert(monitors, copy_table(display))
      end
    end

    if #monitors > 0 then
      return monitors
    end

    if terminal_display then
      return { copy_table(terminal_display) }
    end

    return {
      {
        id = "terminal",
        kind = "terminal",
        role = "desktop",
        primary = true,
        available = true,
      },
    }
  end

  function self:layout()
    return {
      roles = copy_table(self.layout_data.roles),
      displays = self:list(),
      last_scan = self.last_scan,
    }
  end

  function self:primary()
    if #self.displays == 0 then
      self:scan()
    end
    return copy_table(self.displays[1])
  end

  self:load()
  self:scan()
  return self
end

return monitor_manager
]],
  },
  {
    path = "system/settings.lua",
    content = [[
local settings_module = {}

local defaults = {
  version = "0.1.1",
  language = "de",
  ui_scale = "normal",
  theme = "shadow_dark",
  wallpaper = "data/wallpapers/shadowos.nfp",
  username = "user",
  hostname = "shadowos",
  nickname = "Shadow",
  modem_side = "",
  network_autostart = false,
  network_status = "offline",
  login_enabled = false,
  password = "",
  auto_login = true,
  developer_mode = false,
  developer_show_debug = false,
  developer_performance_monitor = true,
  developer_tools_visible = true,
  boot_animation = true,
  boot_animation_duration = 1,
  shutdown_animation = true,
  boot_sound = true,
  shutdown_sound = true,
  lock_sound = true,
  unlock_sound = true,
  system_sound_volume = 1,
  screensaver_enabled = true,
  screensaver = "matrix",
  screensaver_timeout = 0,
  auto_redraw_interval = 1,
  update_channel = "stable",
  minecraft_day = 0,
  default_printer = "",
  desktop_auto_arrange = true,
  desktop_icon_spacing = 12,
  desktop_edit_mode = false,
  taskbar_storage = false,
}

local function copy_defaults()
  local result = {}
  for key, value in pairs(defaults) do
    result[key] = value
  end
  return result
end

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function settings_module.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/settings.cfg"),
    values = copy_defaults(),
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end

    local handle = fs.open(self.path, "r")
    if not handle then
      if self.logger then
        self.logger:error("Einstellungen konnten nicht gelesen werden.")
      end
      return false
    end

    local content = handle.readAll()
    handle.close()

    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.values = copy_defaults()
      for key, value in pairs(loaded) do
        if defaults[key] ~= nil then
          self.values[key] = value
        end
      end
      return true
    end

    if self.logger then
      self.logger:error("Einstellungen sind ungueltig, Standardwerte werden genutzt.")
    end
    self.values = copy_defaults()
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      if self.logger then
        self.logger:error("Einstellungen konnten nicht gespeichert werden.")
      end
      return false
    end
    handle.write(textutils.serialize(self.values))
    handle.close()
    return true
  end

  function self:get(key)
    return self.values[key]
  end

  function self:set(key, value)
    self.values[key] = value
    self:save()
  end

  function self:all()
    local result = {}
    for key, value in pairs(self.values) do
      result[key] = value
    end
    return result
  end

  self:load()
  return self
end

return settings_module
]],
  },
  {
    path = "system/language_manager.lua",
    content = [[
local language_manager = {}

local languages = {
  { id = "de", name = "Deutsch" },
  { id = "en", name = "English" },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_list(source)
  local result = {}
  for _, item in ipairs(source) do
    local copy = {}
    for key, value in pairs(item) do
      copy[key] = value
    end
    table.insert(result, copy)
  end
  return result
end

local function known(id)
  for _, language in ipairs(languages) do
    if language.id == id then
      return true
    end
  end
  return false
end

function language_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    fallback_id = "de",
    current_id = settings:get("language") or "de",
    fallback = {},
    translations = {},
  }

  function self:load_file(id)
    local path = combine(self.root, fs.combine("data/lang", tostring(id) .. ".lua"))
    if not fs.exists(path) then
      if self.logger then
        self.logger:error("Sprachdatei fehlt: " .. tostring(path))
      end
      return {}
    end
    local ok, data = pcall(dofile, path)
    if ok and type(data) == "table" then
      return data
    end
    if self.logger then
      self.logger:error("Sprachdatei ungueltig: " .. tostring(path))
    end
    return {}
  end

  function self:reload()
    local id = self.settings:get("language") or self.fallback_id
    if not known(id) then
      id = self.fallback_id
      self.settings:set("language", id)
    end
    self.current_id = id
    self.fallback = self:load_file(self.fallback_id)
    self.translations = id == self.fallback_id and self.fallback or self:load_file(id)
    return true
  end

  function self:list()
    return copy_list(languages)
  end

  function self:current()
    return self.current_id
  end

  function self:set(id)
    if not known(id) then
      return false, "Sprache nicht verfuegbar."
    end
    self.settings:set("language", id)
    self:reload()
    return true
  end

  function self:t(key, fallback)
    local value = self.translations[key]
    if value == nil then
      value = self.fallback[key]
    end
    if value == nil then
      value = fallback
    end
    if value == nil then
      value = key
    end
    return tostring(value)
  end

  function self:app_name(app)
    if not app then
      return ""
    end
    return self:t("app." .. tostring(app.id) .. ".name", app.name or app.id)
  end

  function self:app_description(app)
    if not app then
      return ""
    end
    return self:t("app." .. tostring(app.id) .. ".description", app.description or "")
  end

  self:reload()
  return self
end

return language_manager
]],
  },
  {
    path = "system/minecraft_date.lua",
    content = [[
local minecraft_date = {}

local month_lengths = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function is_leap(year)
  if year % 400 == 0 then
    return true
  end
  if year % 100 == 0 then
    return false
  end
  return year % 4 == 0
end

local function days_in_year(year)
  return is_leap(year) and 366 or 365
end

local function days_in_month(year, month)
  if month == 2 and is_leap(year) then
    return 29
  end
  return month_lengths[month]
end

local function clamp_day(value)
  value = math.floor(tonumber(value) or 0)
  if value < 0 then
    value = 0
  end
  return value
end

function minecraft_date.init(settings)
  local self = {
    settings = settings,
  }

  function self:day()
    return clamp_day(self.settings:get("minecraft_day"))
  end

  function self:set_day(day)
    local value = clamp_day(day)
    self.settings:set("minecraft_day", value)
    return value
  end

  function self:date_for_day(day)
    local remaining = clamp_day(day)
    local year = 2000
    while remaining >= days_in_year(year) do
      remaining = remaining - days_in_year(year)
      year = year + 1
    end

    local month = 1
    while remaining >= days_in_month(year, month) do
      remaining = remaining - days_in_month(year, month)
      month = month + 1
    end

    return {
      day_index = clamp_day(day),
      year = year,
      month = month,
      day = remaining + 1,
    }
  end

  function self:current()
    return self:date_for_day(self:day())
  end

  function self:format(day)
    local date = day ~= nil and self:date_for_day(day) or self:current()
    return string.format("%02d.%02d.%04d", date.day, date.month, date.year)
  end

  return self
end

return minecraft_date
]],
  },
  {
    path = "system/message_bus.lua",
    content = [[
local message_bus = {}

function message_bus.init(logger)
  local self = {
    logger = logger,
    subscribers = {},
  }

  function self:subscribe(target, event_type, handler)
    if not self.subscribers[event_type] then
      self.subscribers[event_type] = {}
    end
    table.insert(self.subscribers[event_type], {
      target = target,
      handler = handler,
    })
  end

  function self:unsubscribe(target, event_type)
    local list = self.subscribers[event_type]
    if not list then
      return
    end
    for index = #list, 1, -1 do
      if list[index].target == target then
        table.remove(list, index)
      end
    end
  end

  function self:broadcast(event_type, payload)
    local list = self.subscribers[event_type] or {}
    for _, item in ipairs(list) do
      local ok, err = pcall(item.handler, payload)
      if not ok and self.logger then
        self.logger:error("Message-Bus-Fehler bei " .. tostring(event_type) .. ": " .. tostring(err))
      end
    end
  end

  function self:send_message(target, event_type, payload)
    local list = self.subscribers[event_type] or {}
    for _, item in ipairs(list) do
      if item.target == target then
        local ok, err = pcall(item.handler, payload)
        if not ok and self.logger then
          self.logger:error("Message-Bus-Ziel " .. tostring(target) .. " fehlgeschlagen: " .. tostring(err))
        end
      end
    end
  end

  return self
end

return message_bus
]],
  },
  {
    path = "system/process_manager.lua",
    content = [[
local process_manager = {}

function process_manager.init(logger)
  local self = {
    logger = logger,
    next_pid = 100,
    processes = {},
  }

  function self:start(name, app_id)
    local pid = self.next_pid
    self.next_pid = self.next_pid + 1
    self.processes[pid] = {
      pid = pid,
      name = name or app_id or "prozess",
      app_id = app_id,
      status = "running",
      start_time = os.clock(),
    }
    if self.logger then
      self.logger:app("Prozess gestartet: " .. tostring(name) .. " PID " .. tostring(pid))
    end
    return pid
  end

  function self:stop(pid)
    local process = self.processes[pid]
    if process then
      process.status = "stopped"
      process.stop_time = os.clock()
      if self.logger then
        self.logger:app("Prozess gestoppt: PID " .. tostring(pid))
      end
    end
  end

  function self:mark_crashed(pid, err)
    local process = self.processes[pid]
    if process then
      process.status = "crashed"
      process.error = tostring(err)
      if self.logger then
        self.logger:error("Prozess abgestuerzt: PID " .. tostring(pid) .. " " .. tostring(err))
      end
    end
  end

  function self:list()
    local result = {}
    for _, process in pairs(self.processes) do
      local item = {}
      for key, value in pairs(process) do
        item[key] = value
      end
      item.uptime = math.max(0, (item.stop_time or os.clock()) - item.start_time)
      table.insert(result, item)
    end
    table.sort(result, function(a, b)
      return a.pid < b.pid
    end)
    return result
  end

  return self
end

return process_manager
]],
  },
  {
    path = "system/window_manager.lua",
    content = [[
local window_manager = {}

local function clamp(value, min_value, max_value)
  if value < min_value then
    return min_value
  end
  if value > max_value then
    return max_value
  end
  return value
end

function window_manager.init(kernel)
  local ui = kernel:load("system/ui.lua")
  local self = {
    kernel = kernel,
    ui = ui,
    next_id = 1,
    windows = {},
    active_id = nil,
    dragging = nil,
  }

  function self:fit_rect(width, height)
    local screen_w, screen_h = term.getSize()
    local scale = self.kernel.settings:get("ui_scale")
    if scale == "small" then
      width = math.max(24, (width or 40) - 6)
      height = math.max(8, (height or 12) - 2)
    elseif scale == "large" then
      width = (width or 40) + 8
      height = (height or 12) + 3
    end
    width = math.min(width or 40, screen_w)
    height = math.min(height or 12, math.max(3, screen_h - 1))
    local offset = (#self.windows % 4) * 2
    local x = math.floor((screen_w - width) / 2) + 1 + offset
    local y = math.floor((screen_h - 1 - height) / 2) + 1 + offset
    return clamp(x, 1, screen_w), clamp(y, 1, screen_h), width, height
  end

  function self:open(config)
    local x, y, width, height = self:fit_rect(config.width, config.height)
    local pid = self.kernel.process_manager:start(config.title, config.app_id)
    local win = {
      id = self.next_id,
      title = config.title or "Fenster",
      app_id = config.app_id,
      app = config.app,
      process_id = pid,
      x = x,
      y = y,
      w = width,
      h = height,
      normal = { x = x, y = y, w = width, h = height },
      minimized = false,
      maximized = false,
    }
    self.next_id = self.next_id + 1
    table.insert(self.windows, win)
    self.active_id = win.id
    return win
  end

  function self:get(id)
    for _, win in ipairs(self.windows) do
      if win.id == id then
        return win
      end
    end
    return nil
  end

  function self:focus(id)
    if self:get(id) then
      self.active_id = id
      self.kernel.redraw:mark("window_focus")
    end
  end

  function self:close(id)
    for index, win in ipairs(self.windows) do
      if win.id == id then
        self.kernel.process_manager:stop(win.process_id)
        table.remove(self.windows, index)
        if self.active_id == id then
          self.active_id = self.windows[#self.windows] and self.windows[#self.windows].id or nil
        end
        self.kernel.redraw:mark("window_close")
        return true
      end
    end
    return false
  end

  function self:close_all()
    for index = #self.windows, 1, -1 do
      local win = self.windows[index]
      self.kernel.process_manager:stop(win.process_id)
      table.remove(self.windows, index)
    end
    self.active_id = nil
    self.dragging = nil
    self.kernel.redraw:mark("window_close_all")
    return true
  end

  function self:minimize(id)
    local win = self:get(id)
    if win then
      win.minimized = true
      if self.active_id == id then
        self.active_id = nil
      end
      self.kernel.redraw:mark("window_minimize")
      return true
    end
    return false
  end

  function self:restore(id)
    local win = self:get(id)
    if win then
      win.minimized = false
      self.active_id = id
      self.kernel.redraw:mark("window_restore")
      return true
    end
    return false
  end

  function self:toggle_maximize(id)
    local win = self:get(id)
    if not win then
      return false
    end
    local screen_w, screen_h = term.getSize()
    if win.maximized then
      win.x = win.normal.x
      win.y = win.normal.y
      win.w = win.normal.w
      win.h = win.normal.h
      win.maximized = false
    else
      win.normal = { x = win.x, y = win.y, w = win.w, h = win.h }
      win.x = 1
      win.y = 1
      win.w = screen_w
      win.h = math.max(3, screen_h - 1)
      win.maximized = true
    end
    self.active_id = id
    self.kernel.redraw:mark("window_maximize")
    return true
  end

  function self:handle_resize()
    local screen_w, screen_h = term.getSize()
    local max_h = math.max(3, screen_h - 1)
    for _, win in ipairs(self.windows) do
      if win.maximized then
        win.x = 1
        win.y = 1
        win.w = screen_w
        win.h = max_h
      else
        win.w = math.min(win.w, screen_w)
        win.h = math.min(win.h, max_h)
        win.normal.w = math.min(win.normal.w, screen_w)
        win.normal.h = math.min(win.normal.h, max_h)
        win.x = clamp(win.x, 1, math.max(1, screen_w - win.w + 1))
        win.y = clamp(win.y, 1, math.max(1, screen_h - win.h))
        win.normal.x = clamp(win.normal.x, 1, math.max(1, screen_w - win.normal.w + 1))
        win.normal.y = clamp(win.normal.y, 1, math.max(1, screen_h - win.normal.h))
      end
    end
    self.kernel.redraw:mark("term_resize")
  end

  function self:content_rect(win)
    return {
      x = win.x + 1,
      y = win.y + 1,
      w = win.w - 2,
      h = win.h - 2,
    }
  end

  function self:draw()
    for _, win in ipairs(self.windows) do
      if not win.minimized then
        local focused = win.id == self.active_id
        local theme = self.kernel.theme:current()
        self.ui.frame(win.x, win.y, win.w, win.h, win.title, focused, theme)
        local rect = self:content_rect(win)
        if not (win.app and win.app.skip_window_clear == true) then
          self.ui.clear_rect(rect.x, rect.y, rect.w, rect.h, theme.window or colors.black)
        end
        if win.app and win.app.render then
          local ok, err = xpcall(function()
            win.app:render(rect, self.kernel.api)
          end, debug.traceback)
          if not ok then
            self.kernel.process_manager:mark_crashed(win.process_id, err)
            self.kernel.crashes:create({
              module = "window_manager.render",
              app = win.app_id,
              error = err,
              stacktrace = err,
            })
            self.ui.write_at(rect.x, rect.y, "App-Fehler. Siehe Logs.", rect.w, colors.red, colors.black)
          end
        end
      end
    end
  end

  function self:window_at(x, y)
    for index = #self.windows, 1, -1 do
      local win = self.windows[index]
      if not win.minimized and x >= win.x and x < win.x + win.w and y >= win.y and y < win.y + win.h then
        return win
      end
    end
    return nil
  end

  function self:handle_event(event)
    local name = event[1]
    if name == "mouse_click" then
      self.dragging = nil
      local x = event[3]
      local y = event[4]
      local win = self:window_at(x, y)
      if win then
        self:focus(win.id)
        if y == win.y and x == win.x + win.w - 2 then
          self:close(win.id)
          return true
        end
        if y == win.y and x == win.x + win.w - 4 then
          self:minimize(win.id)
          return true
        end
        if y == win.y and x == win.x + win.w - 6 then
          self:toggle_maximize(win.id)
          return true
        end
        if y == win.y and x > win.x and x < win.x + win.w - 6 then
          self.dragging = {
            id = win.id,
            dx = x - win.x,
            dy = y - win.y,
            source = event[5] or "terminal",
          }
          return true
        end
      end
    elseif name == "mouse_drag" and self.dragging then
      local x = event[3]
      local y = event[4]
      local win = self:get(self.dragging.id)
      if win and not win.maximized then
        local screen_w, screen_h = term.getSize()
        win.x = clamp(x - self.dragging.dx, 1, math.max(1, screen_w - win.w + 1))
        win.y = clamp(y - self.dragging.dy, 1, math.max(1, screen_h - win.h))
        self.kernel.redraw:mark("window_drag")
        return true
      end
    elseif name == "mouse_up" then
      self.dragging = nil
    end

    local active = self.active_id and self:get(self.active_id)
    if active and not active.minimized and active.app and active.app.handle_event then
      local rect = self:content_rect(active)
      local ok, handled_or_err = xpcall(function()
        return active.app:handle_event(event, rect, self.kernel.api)
      end, debug.traceback)
      if ok then
        return handled_or_err and true or false
      end
      self.kernel.process_manager:mark_crashed(active.process_id, handled_or_err)
      self.kernel.crashes:create({
        module = "window_manager.handle_event",
        app = active.app_id,
        error = handled_or_err,
        stacktrace = handled_or_err,
      })
      return true
    end

    return false
  end

  function self:list()
    return self.windows
  end

  function self:has_dragging_from(source)
    return self.dragging ~= nil and self.dragging.source == (source or "terminal")
  end

  function self:release_drag()
    self.dragging = nil
  end

  return self
end

return window_manager
]],
  },
  {
    path = "system/permission_manager.lua",
    content = [[
local permission_manager = {}

local known = {
  filesystem = true,
  network = true,
  settings = true,
  notifications = true,
  shell = true,
  startup = true,
  system = true,
}

function permission_manager.init(logger)
  local self = {
    logger = logger,
    known = known,
  }

  function self:is_known(permission)
    return self.known[permission] == true
  end

  function self:validate(list)
    local result = {}
    local invalid = {}
    if type(list) ~= "table" then
      return result, invalid
    end
    for _, permission in ipairs(list) do
      if self:is_known(permission) then
        table.insert(result, permission)
      else
        table.insert(invalid, permission)
      end
    end
    return result, invalid
  end

  function self:has(app, permission)
    if type(app) ~= "table" or type(app.permissions) ~= "table" then
      return false
    end
    for _, item in ipairs(app.permissions) do
      if item == permission then
        return true
      end
    end
    return false
  end

  function self:list_known()
    local result = {}
    for permission in pairs(self.known) do
      table.insert(result, permission)
    end
    table.sort(result)
    return result
  end

  return self
end

return permission_manager
]],
  },
  {
    path = "system/app_manager.lua",
    content = [[
local app_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function ends_with(text, suffix)
  return string.sub(text, -#suffix) == suffix
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    result[key] = value
  end
  return result
end

local categories = {
  "system",
  "network",
  "tools",
  "games",
  "media",
  "development",
}

function app_manager.init(root, permissions, logger, settings)
  local self = {
    root = root or "",
    permissions = permissions,
    logger = logger,
    settings = settings,
    dir = combine(root or "", "apps"),
    state_path = combine(root or "", "data/app_state.cfg"),
    apps = {},
    state = {},
    plugin_apps = {},
  }

  function self:ensure_dirs()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:load_state()
    self:ensure_dirs()
    if not fs.exists(self.state_path) then
      self:save_state()
      return
    end
    local handle = fs.open(self.state_path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.state = loaded
    end
  end

  function self:save_state()
    self:ensure_dirs()
    local handle = fs.open(self.state_path, "w")
    if handle then
      handle.write(textutils.serialize(self.state))
      handle.close()
    end
  end

  function self:validate_metadata(meta)
    if type(meta) ~= "table" then
      return false, "Metadaten sind keine Tabelle."
    end
    local required = { "id", "name", "version", "author", "description", "icon", "entry" }
    for _, key in ipairs(required) do
      if type(meta[key]) ~= "string" or meta[key] == "" then
        return false, "Pflichtfeld fehlt: " .. key
      end
    end
    if not string.match(meta.id, "^[a-z0-9_]+$") then
      return false, "App-ID ist ungueltig: " .. tostring(meta.id)
    end
    local valid_permissions, invalid = self.permissions:validate(meta.permissions)
    meta.permissions = valid_permissions
    if #invalid > 0 and self.logger then
      self.logger:write("apps", "Unbekannte Rechte bei " .. meta.id .. ": " .. table.concat(invalid, ","))
    end
    return true
  end

  function self:read_metadata(path)
    local handle = fs.open(path, "r")
    if not handle then
      return nil, "Datei konnte nicht gelesen werden."
    end
    local content = handle.readAll()
    handle.close()
    local ok, meta = pcall(textutils.unserialize, content)
    if not ok then
      return nil, "Metadaten konnten nicht gelesen werden."
    end
    local valid, err = self:validate_metadata(meta)
    if not valid then
      return nil, err
    end
    return meta
  end

  function self:register(meta, source)
    local app = copy_table(meta)
    app.category = app.category or "tools"
    local saved = self.state[app.id]
    if saved and saved.active ~= nil then
      app.active = saved.active
    else
      app.active = meta.active ~= false
    end
    app.source = source or "local"
    self.apps[app.id] = app
    if not self.state[app.id] then
      self.state[app.id] = {
        active = app.active,
        installed = true,
      }
    end
  end

  function self:scan_local_apps()
    self.apps = {}
    self:ensure_dirs()
    for _, file_name in ipairs(fs.list(self.dir)) do
      if ends_with(file_name, ".app") then
        local path = fs.combine(self.dir, file_name)
        local meta, err = self:read_metadata(path)
        if meta then
          self:register(meta, "local")
        elseif self.logger then
          self.logger:error("App-Metadaten ungueltig: " .. file_name .. " " .. tostring(err))
        end
      end
    end
    self:save_state()
  end

  function self:reload()
    self:load_state()
    self:scan_local_apps()
  end

  function self:get(id)
    return self.apps[id]
  end

  function self:is_developer_enabled()
    return self.settings and self.settings.get and self.settings:get("developer_mode") == true
  end

  function self:is_visible(app)
    if not app then
      return false
    end
    if app.requires_developer == true then
      if not self:is_developer_enabled() then
        return false
      end
      if self.settings and self.settings.get and self.settings:get("developer_tools_visible") == false then
        return false
      end
    end
    return true
  end

  function self:list(include_disabled)
    local result = {}
    for _, app in pairs(self.apps) do
      if self:is_visible(app) and (include_disabled or app.active) then
        table.insert(result, app)
      end
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
    return result
  end

  function self:categories()
    local result = {}
    for _, category in ipairs(categories) do
      table.insert(result, category)
    end
    return result
  end

  function self:search(query, category, include_disabled)
    query = string.lower(tostring(query or ""))
    category = tostring(category or "all")
    local result = {}
    for _, app in ipairs(self:list(include_disabled)) do
      local haystack = string.lower(table.concat({
        tostring(app.id or ""),
        tostring(app.name or ""),
        tostring(app.description or ""),
        tostring(app.category or ""),
      }, " "))
      local category_ok = category == "all" or category == "" or app.category == category
      local query_ok = query == "" or string.find(haystack, query, 1, true) ~= nil
      if category_ok and query_ok then
        table.insert(result, app)
      end
    end
    return result
  end

  function self:enable(id)
    local app = self.apps[id]
    if not app then
      return false, "App nicht gefunden."
    end
    app.active = true
    self.state[id] = self.state[id] or {}
    self.state[id].active = true
    self.state[id].installed = true
    self:save_state()
    return true
  end

  function self:disable(id)
    local app = self.apps[id]
    if not app then
      return false, "App nicht gefunden."
    end
    app.active = false
    self.state[id] = self.state[id] or {}
    self.state[id].active = false
    self.state[id].installed = true
    self:save_state()
    return true
  end

  function self:has_permission(id, permission)
    return self.permissions:has(self.apps[id], permission)
  end

  function self:register_plugin_app(plugin_id, meta)
    local valid, err = self:validate_metadata(meta)
    if not valid then
      return false, err
    end
    meta.plugin_id = plugin_id
    self:register(meta, "plugin")
    self.plugin_apps[meta.id] = plugin_id
    return true
  end

  self:reload()
  return self
end

return app_manager
]],
  },
  {
    path = "system/app_store.lua",
    content = [[
local app_store = {}

local default_packages = {
  {
    id = "notes_demo",
    name = "Notizen Demo",
    version = "0.1.1",
    author = "ShadowOS",
    description = "Demo-Paket fuer die lokale Notizen-App.",
    type = "app",
    app = {
      id = "notes_demo",
      name = "Notizen Demo",
      version = "0.1.1",
      author = "ShadowOS",
      description = "Demo-App auf Basis der Notizen-App.",
      icon = "N",
      entry = "apps/notes.lua",
      category = "tools",
      permissions = {
        "filesystem",
        "notifications",
      },
    },
  },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function app_store.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/app_store.cfg"),
    packages = {},
  }

  function self:ensure_default()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.path) then
      local handle = fs.open(self.path, "w")
      if handle then
        handle.write(textutils.serialize(default_packages))
        handle.close()
      end
    end
  end

  function self:load()
    self:ensure_default()
    local handle = fs.open(self.path, "r")
    if not handle then
      self.packages = default_packages
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.packages = loaded
      return true
    end
    self.packages = default_packages
    if self.logger then
      self.logger:error("App Store ungueltig, Standardstore wird genutzt.")
    end
    return false
  end

  function self:list()
    local result = {}
    for _, package in ipairs(self.packages) do
      table.insert(result, package)
    end
    return result
  end

  function self:get(id)
    for _, package in ipairs(self.packages) do
      if package.id == id then
        return package
      end
    end
    return nil
  end

  self:load()
  return self
end

return app_store
]],
  },
  {
    path = "system/package_manager.lua",
    content = [[
local package_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function package_manager.init(root, store, apps, logger)
  local self = {
    root = root or "",
    store = store,
    apps = apps,
    logger = logger,
    installed_path = combine(root or "", "data/installed_packages.cfg"),
    installed = {},
  }

  function self:load()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.installed_path) then
      self:save()
      return
    end
    local handle = fs.open(self.installed_path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.installed = loaded
    end
  end

  function self:save()
    local handle = fs.open(self.installed_path, "w")
    if handle then
      handle.write(textutils.serialize(self.installed))
      handle.close()
    end
  end

  function self:list_store()
    local result = {}
    for _, package in ipairs(self.store:list()) do
      local copy = {}
      for key, value in pairs(package) do
        copy[key] = value
      end
      copy.installed = self.installed[package.id] ~= nil
      table.insert(result, copy)
    end
    return result
  end

  function self:list_installed()
    local result = {}
    for id, item in pairs(self.installed) do
      item.id = id
      table.insert(result, item)
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
    return result
  end

  function self:write_app_metadata(package)
    local meta = package.app
    if type(meta) ~= "table" then
      return false, "Package enthaelt keine App-Metadaten."
    end
    local path = combine(self.root, fs.combine("apps", meta.id .. ".app"))
    local handle = fs.open(path, "w")
    if not handle then
      return false, "App-Metadaten konnten nicht geschrieben werden."
    end
    handle.write(textutils.serialize(meta))
    handle.close()
    return true
  end

  function self:install(id)
    local package = self.store:get(id)
    if not package then
      return false, "Package nicht gefunden."
    end
    if package.type ~= "app" then
      return false, "Package-Typ wird noch nicht unterstuetzt."
    end
    local ok, err = self:write_app_metadata(package)
    if not ok then
      return false, err
    end
    self.installed[id] = {
      name = package.name,
      version = package.version,
      type = package.type,
      app_id = package.app.id,
    }
    self:save()
    self.apps:reload()
    self.apps:enable(package.app.id)
    if self.logger then
      self.logger:write("apps", "Package installiert: " .. id)
    end
    return true
  end

  function self:remove(id)
    local item = self.installed[id]
    if not item then
      return false, "Package ist nicht installiert."
    end
    if item.app_id then
      self.apps:disable(item.app_id)
      local meta_path = combine(self.root, fs.combine("apps", item.app_id .. ".app"))
      if fs.exists(meta_path) then
        fs.delete(meta_path)
      end
      self.apps.state[item.app_id] = nil
      self.apps:save_state()
    end
    self.installed[id] = nil
    self:save()
    self.apps:reload()
    if self.logger then
      self.logger:write("apps", "Package entfernt: " .. id)
    end
    return true
  end

  self:load()
  return self
end

return package_manager
]],
  },
  {
    path = "system/plugin_manager.lua",
    content = [[
local plugin_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function ends_with(text, suffix)
  return string.sub(text, -#suffix) == suffix
end

function plugin_manager.init(root, apps, logger, safe_mode)
  local self = {
    root = root or "",
    apps = apps,
    logger = logger,
    dir = combine(root or "", "plugins"),
    state_path = combine(root or "", "data/plugin_state.cfg"),
    plugins = {},
    state = {},
    commands = {},
    widgets = {},
    safe_mode = safe_mode == true,
  }

  function self:ensure_dirs()
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
  end

  function self:load_state()
    self:ensure_dirs()
    if not fs.exists(self.state_path) then
      self:save_state()
      return
    end
    local handle = fs.open(self.state_path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.state = loaded
    end
  end

  function self:save_state()
    local handle = fs.open(self.state_path, "w")
    if handle then
      handle.write(textutils.serialize(self.state))
      handle.close()
    end
  end

  function self:validate(plugin)
    if type(plugin) ~= "table" then
      return false, "Plugin ist keine Tabelle."
    end
    for _, key in ipairs({ "id", "name", "version", "author", "description" }) do
      if type(plugin[key]) ~= "string" or plugin[key] == "" then
        return false, "Pflichtfeld fehlt: " .. key
      end
    end
    if not string.match(plugin.id, "^[a-z0-9_]+$") then
      return false, "Plugin-ID ist ungueltig."
    end
    plugin.apps = plugin.apps or {}
    plugin.commands = plugin.commands or {}
    plugin.widgets = plugin.widgets or {}
    plugin.themes = plugin.themes or {}
    return true
  end

  function self:read_plugin(path)
    local handle = fs.open(path, "r")
    if not handle then
      return nil, "Plugin-Datei nicht lesbar."
    end
    local content = handle.readAll()
    handle.close()
    local ok, plugin = pcall(textutils.unserialize, content)
    if not ok then
      return nil, "Plugin konnte nicht gelesen werden."
    end
    local valid, err = self:validate(plugin)
    if not valid then
      return nil, err
    end
    return plugin
  end

  function self:apply_plugin(plugin)
    for _, app in ipairs(plugin.apps) do
      local ok, err = pcall(function()
        return self.apps:register_plugin_app(plugin.id, app)
      end)
      if not ok and self.logger then
        self.logger:error("Plugin-App fehlgeschlagen: " .. plugin.id .. " " .. tostring(err))
      end
    end
    for _, command in ipairs(plugin.commands) do
      table.insert(self.commands, {
        plugin_id = plugin.id,
        name = command.name,
        description = command.description,
      })
    end
    for _, widget in ipairs(plugin.widgets) do
      table.insert(self.widgets, {
        plugin_id = plugin.id,
        name = widget.name,
        description = widget.description,
      })
    end
  end

  function self:load()
    self.plugins = {}
    self.commands = {}
    self.widgets = {}
    self:load_state()
    for _, file_name in ipairs(fs.list(self.dir)) do
      if ends_with(file_name, ".cfg") then
        local plugin, err = self:read_plugin(fs.combine(self.dir, file_name))
        if plugin then
          local saved = self.state[plugin.id]
          plugin.active = saved and saved.active == true or plugin.active == true
          self.plugins[plugin.id] = plugin
          if plugin.active and not self.safe_mode then
            self:apply_plugin(plugin)
          end
        elseif self.logger then
          self.logger:error("Plugin ungueltig: " .. file_name .. " " .. tostring(err))
        end
      end
    end
    self:save_state()
  end

  function self:list()
    local result = {}
    for _, plugin in pairs(self.plugins) do
      table.insert(result, plugin)
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
    return result
  end

  function self:get(id)
    return self.plugins[id]
  end

  function self:enable(id)
    if not self.plugins[id] then
      return false, "Plugin nicht gefunden."
    end
    self.state[id] = {
      active = true,
    }
    self:save_state()
    self.apps:reload()
    self:load()
    return true
  end

  function self:disable(id)
    if not self.plugins[id] then
      return false, "Plugin nicht gefunden."
    end
    self.state[id] = {
      active = false,
    }
    self:save_state()
    self.apps:reload()
    self:load()
    return true
  end

  function self:list_commands()
    return self.commands
  end

  function self:list_widgets()
    return self.widgets
  end

  self:ensure_dirs()
  self:load()
  return self
end

return plugin_manager
]],
  },
  {
    path = "system/contact_manager.lua",
    content = [[
local contact_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    if type(value) == "table" then
      result[key] = copy_table(value)
    else
      result[key] = value
    end
  end
  return result
end

local function normalize_tags(value)
  local result = {}
  local seen = {}
  local function add(tag)
    tag = trim(tag)
    if tag ~= "" then
      local key = lower(tag)
      if not seen[key] then
        table.insert(result, tag)
        seen[key] = true
      end
    end
  end

  if type(value) == "table" then
    for _, tag in ipairs(value) do
      add(tag)
    end
  elseif type(value) == "string" then
    for tag in string.gmatch(value, "([^,;]+)") do
      add(tag)
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function tags_to_text(tags)
  return table.concat(normalize_tags(tags), ", ")
end

local function normalize_contact(source, fallback_id)
  if type(source) ~= "table" then
    return nil
  end
  local contact = copy_table(source)
  local id = trim(contact.id or fallback_id or "")
  if id == "" then
    return nil
  end

  contact.id = id
  contact.name = trim(contact.name or contact.nickname or contact.hostname or ("Kontakt " .. id))
  contact.nickname = trim(contact.nickname or contact.spitzname or "")
  contact.description = trim(contact.description or contact.beschreibung or contact.summary or contact.note or contact.notiz or "")
  contact.notes = tostring(contact.notes or contact.notizen or contact.note or contact.notiz or "")
  contact.location = trim(contact.location or contact.standort or "")
  contact.faction = trim(contact.faction or contact.fraktion or "")
  contact.company = trim(contact.company or contact.firma or "")
  contact.phone = trim(contact.phone or contact.telefon or contact.telephone or "")
  contact.email = trim(contact.email or contact.mail or "")
  contact.hostname = trim(contact.hostname or "")
  contact.shadownet_id = trim(contact.shadownet_id or contact.shadowNetId or contact.shadow_id or "")
  contact.shadownet_name = trim(contact.shadownet_name or contact.shadowNetName or contact.shadow_name or "")
  contact.status = trim(contact.status or "local")
  contact.tags = normalize_tags(contact.tags)
  contact.created_at = tonumber(contact.created_at) or now()
  contact.updated_at = tonumber(contact.updated_at) or contact.created_at
  if contact.last_seen ~= nil then
    contact.last_seen = tonumber(contact.last_seen) or contact.updated_at
  end
  return contact
end

local function sort_contacts(a, b)
  local left = lower(a.name ~= "" and a.name or a.nickname or a.hostname or a.id)
  local right = lower(b.name ~= "" and b.name or b.nickname or b.hostname or b.id)
  if left == right then
    return tostring(a.id) < tostring(b.id)
  end
  return left < right
end

local function matches(contact, query)
  query = lower(trim(query))
  if query == "" then
    return true
  end
  local haystack = lower(table.concat({
    contact.name,
    contact.nickname,
    contact.company,
    contact.faction,
    contact.description,
    contact.hostname,
    contact.shadownet_id,
    contact.shadownet_name,
    tags_to_text(contact.tags),
  }, " "))
  return string.find(haystack, query, 1, true) ~= nil
end

function contact_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/contacts.cfg"),
    contacts = {},
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:normalize_all(loaded)
    local normalized = {}
    if type(loaded) ~= "table" then
      return normalized, false
    end
    local migrated = false
    for key, value in pairs(loaded) do
      local contact = normalize_contact(value, key)
      if contact then
        normalized[tostring(contact.id)] = contact
        if type(key) == "number" or tostring(key) ~= tostring(contact.id) then
          migrated = true
        end
      else
        migrated = true
      end
    end
    return normalized, migrated
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      local normalized, migrated = self:normalize_all(loaded)
      self.contacts = normalized
      if migrated then
        self:save()
      end
      return true
    end
    if self.logger then
      self.logger:error("Kontakte ungueltig, leere Kontaktliste wird genutzt.")
    end
    self.contacts = {}
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.contacts))
    handle.close()
    return true
  end

  function self:new_id()
    local base = "local-" .. tostring(now())
    local id = base
    local index = 1
    while self.contacts[id] do
      index = index + 1
      id = base .. "-" .. tostring(index)
    end
    return id
  end

  function self:create(profile)
    profile = type(profile) == "table" and copy_table(profile) or {}
    profile.id = trim(profile.id or "")
    if profile.id == "" then
      profile.id = self:new_id()
    end
    profile.status = profile.status or "local"
    profile.created_at = now()
    profile.updated_at = profile.created_at
    local contact = normalize_contact(profile, profile.id)
    if not contact or trim(contact.name) == "" then
      return false, "Name fehlt."
    end
    self.contacts[tostring(contact.id)] = contact
    self:save()
    return contact
  end

  function self:save_contact(id, profile)
    id = trim(id or profile and profile.id or "")
    if id == "" then
      return false, "Kontakt-ID fehlt."
    end
    local existing = self.contacts[id] or {}
    local merged = copy_table(existing)
    for key, value in pairs(profile or {}) do
      merged[key] = value
    end
    merged.id = id
    merged.created_at = existing.created_at or merged.created_at or now()
    merged.updated_at = now()
    local contact = normalize_contact(merged, id)
    if not contact or trim(contact.name) == "" then
      return false, "Name fehlt."
    end
    self.contacts[id] = contact
    self:save()
    return contact
  end

  function self:update(profile)
    if type(profile) ~= "table" or not profile.id then
      return false
    end
    local id = tostring(profile.id)
    local contact = self.contacts[id] or {}
    contact.id = id
    contact.hostname = profile.hostname or contact.hostname or ("computer-" .. id)
    contact.name = profile.name or contact.name or profile.nickname or contact.nickname or contact.hostname
    contact.nickname = profile.nickname or profile.name or contact.nickname or contact.name or contact.hostname
    contact.status = profile.status or "online"
    contact.shadownet_id = profile.shadownet_id or contact.shadownet_id or id
    contact.shadownet_name = profile.shadownet_name or contact.shadownet_name or contact.hostname
    contact.source = "network"
    contact.last_seen = now()
    contact.updated_at = contact.last_seen
    contact.created_at = contact.created_at or contact.updated_at
    self.contacts[id] = normalize_contact(contact, id)
    self:save()
    return self.contacts[id]
  end

  function self:set_status(id, status)
    local key = tostring(id)
    local contact = self.contacts[key]
    if contact then
      contact.status = trim(status or "unknown")
      contact.last_seen = now()
      contact.updated_at = contact.last_seen
      self:save()
    end
  end

  function self:delete(id)
    local key = tostring(id)
    if not self.contacts[key] then
      return false, "Kontakt nicht gefunden."
    end
    self.contacts[key] = nil
    self:save()
    return true
  end

  function self:get(id)
    local contact = self.contacts[tostring(id)]
    return contact and copy_table(contact) or nil
  end

  function self:list()
    local result = {}
    for _, contact in pairs(self.contacts) do
      table.insert(result, copy_table(contact))
    end
    table.sort(result, sort_contacts)
    return result
  end

  function self:search(query)
    local result = {}
    for _, contact in ipairs(self:list()) do
      if matches(contact, query) then
        table.insert(result, contact)
      end
    end
    return result
  end

  function self:count()
    local count = 0
    for _ in pairs(self.contacts) do
      count = count + 1
    end
    return count
  end

  function self:tags()
    local seen = {}
    local result = {}
    for _, contact in pairs(self.contacts) do
      for _, tag in ipairs(contact.tags or {}) do
        local key = lower(tag)
        if not seen[key] then
          seen[key] = true
          table.insert(result, tag)
        end
      end
    end
    table.sort(result, function(a, b)
      return lower(a) < lower(b)
    end)
    return result
  end

  self:load()
  return self
end

return contact_manager
]],
  },
  {
    path = "system/shadownet_manager.lua",
    content = [[
local shadownet_manager = {}

local SCHEMA_VERSION = 1

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    if type(value) == "table" then
      result[key] = copy_table(value)
    else
      result[key] = value
    end
  end
  return result
end

local function normalize_list(value)
  local result = {}
  local seen = {}
  local function add(item)
    item = trim(item)
    if item ~= "" then
      local key = lower(item)
      if not seen[key] then
        seen[key] = true
        table.insert(result, item)
      end
    end
  end
  if type(value) == "table" then
    for _, item in ipairs(value) do
      add(item)
    end
  elseif type(value) == "string" then
    for item in string.gmatch(value, "([^,;]+)") do
      add(item)
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function normalize_map(value)
  if type(value) ~= "table" then
    return {}
  end
  local result = {}
  for key, item in pairs(value) do
    result[tostring(key)] = item
  end
  return result
end

local function valid_message_status(value)
  value = trim(value)
  if value == "draft" or value == "unread" or value == "read" or value == "archived" then
    return value
  end
  return "unread"
end

local function valid_message_folder(value, status, sender, local_sender)
  value = trim(value)
  if value == "inbox" or value == "sent" or value == "drafts" or value == "archive" then
    return value
  end
  if status == "draft" then
    return "drafts"
  elseif status == "archived" then
    return "archive"
  elseif trim(sender) ~= "" and trim(local_sender) ~= "" and trim(sender) == trim(local_sender) then
    return "sent"
  end
  return "inbox"
end

local function valid_profile_status(value)
  value = trim(value)
  if value == "active" or value == "inactive" or value == "hidden" or value == "blocked" then
    return value
  end
  return "inactive"
end

local company_role_labels = {
  owner = "Eigentuemer",
  director = "Geschaeftsfuehrer",
  manager = "Manager",
  employee = "Mitarbeiter",
  guest = "Gast",
}

local company_role_aliases = {
  eigentuemer = "owner",
  owner = "owner",
  besitzer = "owner",
  geschaeftsfuehrer = "director",
  geschaeftsfuhrer = "director",
  director = "director",
  ceo = "director",
  manager = "manager",
  mitarbeiter = "employee",
  employee = "employee",
  staff = "employee",
  gast = "guest",
  guest = "guest",
}

local function valid_company_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function valid_company_role(value)
  value = lower(trim(value))
  if value == "" then
    return "employee"
  end
  return company_role_aliases[value] or value
end

local function normalize_company_members(value)
  local result = {}
  local seen = {}
  local function add(contact_id, role, joined_at)
    contact_id = trim(contact_id)
    if contact_id == "" then
      return
    end
    local key = lower(contact_id)
    if seen[key] then
      return
    end
    seen[key] = true
    table.insert(result, {
      contact_id = contact_id,
      role = valid_company_role(role),
      joined_at = tonumber(joined_at) or now(),
    })
  end
  if type(value) == "table" then
    for key, item in pairs(value) do
      if type(item) == "table" then
        add(item.contact_id or item.contact or item.id or (type(key) == "string" and key or ""), item.role, item.joined_at)
      else
        add(item, nil, nil)
      end
    end
  elseif type(value) == "string" then
    for item in string.gmatch(value, "([^,;]+)") do
      add(item, nil, nil)
    end
  end
  table.sort(result, function(a, b)
    return lower(a.contact_id) < lower(b.contact_id)
  end)
  return result
end

local faction_rank_labels = {
  founder = "Gruender",
  deputy = "Stellvertreter",
  administrator = "Administrator",
  officer = "Offizier",
  member = "Mitglied",
  recruit = "Rekrut",
}

local faction_rank_aliases = {
  gruender = "founder",
  grunder = "founder",
  founder = "founder",
  stellvertreter = "deputy",
  deputy = "deputy",
  administrator = "administrator",
  admin = "administrator",
  offizier = "officer",
  officer = "officer",
  mitglied = "member",
  member = "member",
  rekrut = "recruit",
  recruit = "recruit",
}

local function valid_faction_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function valid_faction_rank(value)
  value = lower(trim(value))
  if value == "" then
    return "member"
  end
  return faction_rank_aliases[value] or value
end

local function normalize_faction_members(value)
  local result = {}
  local seen = {}
  local function add(contact_id, rank, joined_at)
    contact_id = trim(contact_id)
    if contact_id == "" then
      return
    end
    local key = lower(contact_id)
    if seen[key] then
      return
    end
    seen[key] = true
    table.insert(result, {
      contact_id = contact_id,
      rank = valid_faction_rank(rank),
      joined_at = tonumber(joined_at) or now(),
    })
  end
  if type(value) == "table" then
    for key, item in pairs(value) do
      if type(item) == "table" then
        add(item.contact_id or item.contact or item.id or (type(key) == "string" and key or ""), item.rank or item.role, item.joined_at)
      else
        add(item, nil, nil)
      end
    end
  elseif type(value) == "string" then
    for item in string.gmatch(value, "([^,;]+)") do
      add(item, nil, nil)
    end
  end
  table.sort(result, function(a, b)
    return lower(a.contact_id) < lower(b.contact_id)
  end)
  return result
end

local model_templates = {
  id_format = "SN-%04d",
  profile = {
    shadownet_id = "SN-1001",
    shadownet_name = "base-alpha",
    display_name = "Kasi-PC",
    username = "kasi",
    description = "",
    company = "",
    faction = "",
    location = "",
    contact = {
      contact_id = "",
      hostname = "",
      phone = "",
      email = "",
    },
    status = "inactive",
    role = "user",
    tags = {},
  },
  message = {
    id = "msg-1",
    sender = "SN-1001",
    recipient = "SN-1002",
    timestamp = 0,
    subject = "",
    text = "",
    status = "unread",
    folder = "inbox",
  },
  company = {
    id = "company-1",
    name = "",
    short_description = "",
    long_description = "",
    description = "",
    members = {},
    owner = "",
    faction_id = "",
    founded_at = "",
    status = "active",
    tags = {},
  },
  company_roles = {
    { id = "owner", label = company_role_labels.owner },
    { id = "director", label = company_role_labels.director },
    { id = "manager", label = company_role_labels.manager },
    { id = "employee", label = company_role_labels.employee },
    { id = "guest", label = company_role_labels.guest },
  },
  faction = {
    id = "faction-1",
    name = "",
    short_description = "",
    long_description = "",
    description = "",
    founder = "",
    founded_at = "",
    status = "active",
    members = {},
    ranks = {},
    companies = {},
    tags = {},
  },
  faction_ranks = {
    { id = "founder", label = faction_rank_labels.founder },
    { id = "deputy", label = faction_rank_labels.deputy },
    { id = "administrator", label = faction_rank_labels.administrator },
    { id = "officer", label = faction_rank_labels.officer },
    { id = "member", label = faction_rank_labels.member },
    { id = "recruit", label = faction_rank_labels.recruit },
  },
  permissions = {
    roles = {
      user = {
        label = "Benutzer",
        level = 1,
        rights = { "read" },
      },
      moderator = {
        label = "Moderator",
        level = 2,
        rights = { "read", "moderate" },
      },
      administrator = {
        label = "Administrator",
        level = 3,
        rights = { "read", "moderate", "admin" },
      },
    },
  },
}

local function normalize_profile(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local profile = copy_table(source)
  local shadownet_id = trim(profile.shadownet_id or profile.id or fallback_id or "")
  if shadownet_id == "" then
    return nil, true
  end
  profile.id = shadownet_id
  profile.shadownet_id = shadownet_id
  profile.shadownet_name = trim(profile.shadownet_name or profile.username or profile.name or "")
  profile.display_name = trim(profile.display_name or profile.name or profile.shadownet_name or shadownet_id)
  profile.username = trim(profile.username or profile.shadownet_name or "")
  profile.description = trim(profile.description or "")
  profile.company = trim(profile.company or "")
  profile.faction = trim(profile.faction or "")
  profile.location = trim(profile.location or "")
  profile.contact = normalize_map(profile.contact)
  profile.contact.contact_id = trim(profile.contact.contact_id or profile.contact_id or "")
  profile.contact.hostname = trim(profile.contact.hostname or profile.hostname or "")
  profile.contact.phone = trim(profile.contact.phone or profile.phone or "")
  profile.contact.email = trim(profile.contact.email or profile.email or "")
  profile.status = valid_profile_status(profile.status)
  profile.role = trim(profile.role or "user")
  profile.tags = normalize_list(profile.tags)
  profile.created_at = tonumber(profile.created_at) or now()
  profile.updated_at = tonumber(profile.updated_at) or profile.created_at
  return profile, false
end

local function normalize_message(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local message = copy_table(source)
  message.id = trim(message.id or fallback_id or ("msg-" .. tostring(now())))
  message.sender = trim(message.sender or message.from or "")
  message.recipient = trim(message.recipient or message.to or "")
  message.timestamp = tonumber(message.timestamp) or now()
  message.subject = trim(message.subject or "")
  message.text = tostring(message.text or message.body or "")
  message.status = valid_message_status(message.status)
  message.local_sender = trim(message.local_sender or "")
  message.folder = valid_message_folder(message.folder or message.box, message.status, message.sender, message.local_sender)
  message.created_at = tonumber(message.created_at) or message.timestamp
  message.updated_at = tonumber(message.updated_at) or message.created_at
  return message, false
end

local function normalize_company(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local company = copy_table(source)
  company.id = trim(company.id or fallback_id or "")
  company.name = trim(company.name or company.company_name or "")
  if company.id == "" then
    company.id = lower(string.gsub(company.name, "%s+", "-"))
  end
  if company.id == "" then
    return nil, true
  end
  local legacy_description = trim(company.description or "")
  company.short_description = trim(company.short_description or company.summary or company.short or "")
  if company.short_description == "" then
    company.short_description = legacy_description
  end
  company.long_description = trim(company.long_description or company.full_description or company.details or "")
  if company.long_description == "" then
    company.long_description = legacy_description
  end
  company.description = company.short_description
  company.members = normalize_company_members(company.members)
  company.owner = trim(company.owner or "")
  company.faction_id = trim(company.faction_id or company.faction or "")
  company.founded_at = trim(company.founded_at or company.founded or company.created_shadow_time or "")
  company.status = valid_company_status(company.status)
  company.tags = normalize_list(company.tags)
  company.created_at = tonumber(company.created_at) or now()
  company.updated_at = tonumber(company.updated_at) or company.created_at
  return company, false
end

local function normalize_faction(source, fallback_id)
  if type(source) ~= "table" then
    return nil, true
  end
  local faction = copy_table(source)
  faction.id = trim(faction.id or fallback_id or "")
  faction.name = trim(faction.name or faction.faction_name or "")
  if faction.id == "" then
    faction.id = lower(string.gsub(faction.name, "%s+", "-"))
  end
  if faction.id == "" then
    return nil, true
  end
  local legacy_description = trim(faction.description or "")
  faction.short_description = trim(faction.short_description or faction.summary or faction.short or "")
  if faction.short_description == "" then
    faction.short_description = legacy_description
  end
  faction.long_description = trim(faction.long_description or faction.full_description or faction.details or "")
  if faction.long_description == "" then
    faction.long_description = legacy_description
  end
  faction.description = faction.short_description
  faction.founder = trim(faction.founder or faction.owner or "")
  faction.founded_at = trim(faction.founded_at or faction.founded or faction.created_shadow_time or "")
  faction.status = valid_faction_status(faction.status)
  faction.members = normalize_faction_members(faction.members)
  faction.ranks = normalize_list(faction.ranks)
  if #faction.ranks == 0 then
    faction.ranks = { "founder", "deputy", "administrator", "officer", "member", "recruit" }
  end
  faction.companies = normalize_list(faction.companies or faction.company_ids)
  faction.tags = normalize_list(faction.tags)
  faction.created_at = tonumber(faction.created_at) or now()
  faction.updated_at = tonumber(faction.updated_at) or faction.created_at
  return faction, false
end

local normalizers = {
  profiles = normalize_profile,
  messages = normalize_message,
  companies = normalize_company,
  factions = normalize_faction,
}

local function normalize_collection(source, normalizer)
  local result = {}
  local migrated = false
  if type(source) ~= "table" then
    return result, true
  end
  for key, value in pairs(source) do
    local item, item_migrated = normalizer(value, key)
    if item then
      result[tostring(item.id)] = item
      if item_migrated or tostring(key) ~= tostring(item.id) then
        migrated = true
      end
    else
      migrated = true
    end
  end
  return result, migrated
end

local function sorted_values(map)
  local result = {}
  for _, value in pairs(map or {}) do
    table.insert(result, copy_table(value))
  end
  table.sort(result, function(a, b)
    local left = lower(a.name or a.display_name or a.subject or a.id)
    local right = lower(b.name or b.display_name or b.subject or b.id)
    if left == right then
      return tostring(a.id) < tostring(b.id)
    end
    return left < right
  end)
  return result
end

function shadownet_manager.init(root, contacts, logger)
  local self = {
    root = root or "",
    contacts = contacts,
    logger = logger,
    dir = combine(root or "", "data/shadownet"),
    metadata_path = combine(root or "", "data/shadownet/metadata.cfg"),
    paths = {
      profiles = combine(root or "", "data/shadownet/profiles.cfg"),
      messages = combine(root or "", "data/shadownet/messages.cfg"),
      companies = combine(root or "", "data/shadownet/companies.cfg"),
      factions = combine(root or "", "data/shadownet/factions.cfg"),
      permissions = combine(root or "", "data/shadownet/permissions.cfg"),
    },
    data = {
      profiles = {},
      messages = {},
      companies = {},
      factions = {},
      permissions = copy_table(model_templates.permissions),
    },
    metadata = {
      schema_version = SCHEMA_VERSION,
      id_format = model_templates.id_format,
      migrations = {},
    },
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:read_table(path)
    if not fs.exists(path) then
      return nil
    end
    local handle = fs.open(path, "r")
    if not handle then
      return nil
    end
    local content = handle.readAll()
    handle.close()
    local ok, data = pcall(textutils.unserialize, content)
    if ok and type(data) == "table" then
      return data
    end
    return nil
  end

  function self:write_table(path, data)
    self:ensure_dir()
    local handle = fs.open(path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(data or {}))
    handle.close()
    return true
  end

  function self:load_metadata()
    local loaded = self:read_table(self.metadata_path)
    if type(loaded) == "table" then
      self.metadata = loaded
    end
    self.metadata.schema_version = tonumber(self.metadata.schema_version) or SCHEMA_VERSION
    self.metadata.id_format = trim(self.metadata.id_format or model_templates.id_format)
    self.metadata.migrations = type(self.metadata.migrations) == "table" and self.metadata.migrations or {}
    if self.metadata.schema_version < SCHEMA_VERSION then
      table.insert(self.metadata.migrations, {
        from = self.metadata.schema_version,
        to = SCHEMA_VERSION,
        at = now(),
      })
      self.metadata.schema_version = SCHEMA_VERSION
    end
    self:write_table(self.metadata_path, self.metadata)
  end

  function self:load_collection(name)
    local path = self.paths[name]
    local loaded = self:read_table(path)
    if not loaded then
      self.data[name] = {}
      self:write_table(path, self.data[name])
      return true
    end
    local normalized, migrated = normalize_collection(loaded, normalizers[name])
    self.data[name] = normalized
    if migrated then
      self:write_table(path, self.data[name])
    end
    return true
  end

  function self:load_permissions()
    local loaded = self:read_table(self.paths.permissions)
    if type(loaded) == "table" and type(loaded.roles) == "table" then
      self.data.permissions = loaded
    else
      self.data.permissions = copy_table(model_templates.permissions)
    end
    self:write_table(self.paths.permissions, self.data.permissions)
  end

  function self:load()
    self:ensure_dir()
    self:load_metadata()
    self:load_collection("profiles")
    self:load_collection("messages")
    self:load_collection("companies")
    self:load_collection("factions")
    self:load_permissions()
    return true
  end

  function self:save_collection(name)
    return self:write_table(self.paths[name], self.data[name])
  end

  function self:upsert(name, payload)
    local normalizer = normalizers[name]
    if not normalizer then
      return false, "Unbekanntes ShadowNet-Modell."
    end
    local item, err = normalizer(payload or {}, payload and payload.id)
    if not item then
      return false, "Ungueltige ShadowNet-Daten."
    end
    item.updated_at = now()
    self.data[name][tostring(item.id)] = item
    self:save_collection(name)
    return copy_table(item)
  end

  function self:delete(name, id)
    if not self.data[name] then
      return false, "Unbekanntes ShadowNet-Modell."
    end
    local key = tostring(id or "")
    if key == "" or not self.data[name][key] then
      return false, "ShadowNet-Eintrag nicht gefunden."
    end
    self.data[name][key] = nil
    self:save_collection(name)
    return true
  end

  function self:profile(payload)
    return self:upsert("profiles", payload)
  end

  function self:company(payload)
    return self:upsert("companies", payload)
  end

  function self:faction(payload)
    return self:upsert("factions", payload)
  end

  function self:message(payload)
    return self:upsert("messages", payload)
  end

  function self:list(name)
    return sorted_values(self.data[name] or {})
  end

  function self:get(name, id)
    local item = self.data[name] and self.data[name][tostring(id)]
    return item and copy_table(item) or nil
  end

  function self:contact_links()
    local links = {}
    if not self.contacts or not self.contacts.list then
      return links
    end
    for _, contact in ipairs(self.contacts:list()) do
      if trim(contact.shadownet_id) ~= "" or trim(contact.shadownet_name) ~= "" then
        table.insert(links, {
          contact_id = contact.id,
          shadownet_id = contact.shadownet_id,
          shadownet_name = contact.shadownet_name,
          name = contact.name,
        })
      end
    end
    table.sort(links, function(a, b)
      return lower(a.name or a.contact_id) < lower(b.name or b.contact_id)
    end)
    return links
  end

  function self:summary()
    local links = self:contact_links()
    local companies = self:list("companies")
    local factions = self:list("factions")
    local company_member_count = 0
    local faction_company_seen = {}
    local faction_company_count = 0
    for _, company in ipairs(companies) do
      company_member_count = company_member_count + #(company.members or {})
      local faction_id = trim(company.faction_id or "")
      if faction_id ~= "" and not faction_company_seen[lower(company.id)] then
        faction_company_seen[lower(company.id)] = true
        faction_company_count = faction_company_count + 1
      end
    end
    local average_company_members = 0
    if #companies > 0 then
      average_company_members = company_member_count / #companies
    end
    local faction_member_count = 0
    for _, faction in ipairs(factions) do
      faction_member_count = faction_member_count + #(faction.members or {})
      for _, company_id in ipairs(faction.companies or {}) do
        local key = lower(company_id)
        if key ~= "" and not faction_company_seen[key] then
          faction_company_seen[key] = true
          faction_company_count = faction_company_count + 1
        end
      end
    end
    local average_faction_members = 0
    if #factions > 0 then
      average_faction_members = faction_member_count / #factions
    end
    local draft_count = 0
    local archived_count = 0
    local unread_count = 0
    local sent_count = 0
    for _, message in pairs(self.data.messages or {}) do
      if message.status == "draft" or message.folder == "drafts" then
        draft_count = draft_count + 1
      elseif message.status == "archived" or message.folder == "archive" then
        archived_count = archived_count + 1
      elseif message.folder == "sent" then
        sent_count = sent_count + 1
      elseif message.status == "unread" then
        unread_count = unread_count + 1
      end
    end
    return {
      schema_version = self.metadata.schema_version,
      id_format = self.metadata.id_format,
      profile_count = #self:list("profiles"),
      message_count = #self:list("messages"),
      draft_count = draft_count,
      archived_message_count = archived_count,
      unread_message_count = unread_count,
      sent_message_count = sent_count,
      company_count = #companies,
      company_member_count = company_member_count,
      average_company_members = average_company_members,
      faction_count = #factions,
      faction_member_count = faction_member_count,
      faction_company_count = faction_company_count,
      average_faction_members = average_faction_members,
      contact_link_count = #links,
      data_files = {
        metadata = "data/shadownet/metadata.cfg",
        profiles = "data/shadownet/profiles.cfg",
        messages = "data/shadownet/messages.cfg",
        companies = "data/shadownet/companies.cfg",
        factions = "data/shadownet/factions.cfg",
        permissions = "data/shadownet/permissions.cfg",
      },
      network_enabled = false,
      note = "Lokale ShadowNet-Infrastruktur. Keine Netzwerkkommunikation.",
    }
  end

  function self:models()
    return copy_table(model_templates)
  end

  function self:permissions()
    return copy_table(self.data.permissions)
  end

  self:load()
  return self
end

return shadownet_manager
]],
  },
  {
    path = "system/chat_history.lua",
    content = [[
local chat_history = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function timestamp()
  local ok, value = pcall(os.date, "%Y-%m-%d %H:%M:%S")
  if ok and value then
    return value
  end
  return tostring(os.clock())
end

local function copy_list(list)
  local result = {}
  for index, item in ipairs(list or {}) do
    result[index] = item
  end
  return result
end

function chat_history.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/chat_history.cfg"),
    history = {
      direct = {},
      groups = {},
    },
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      loaded.direct = loaded.direct or {}
      loaded.groups = loaded.groups or {}
      self.history = loaded
      return true
    end
    if self.logger then
      self.logger:error("Chatverlauf ungueltig, leere Historie wird genutzt.")
    end
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.history))
    handle.close()
    return true
  end

  function self:append_direct(peer_id, entry)
    local key = tostring(peer_id)
    self.history.direct[key] = self.history.direct[key] or {}
    entry.time = entry.time or timestamp()
    table.insert(self.history.direct[key], entry)
    if #self.history.direct[key] > 100 then
      table.remove(self.history.direct[key], 1)
    end
    self:save()
  end

  function self:append_group(room, entry)
    room = room or "global"
    self.history.groups[room] = self.history.groups[room] or {}
    entry.time = entry.time or timestamp()
    table.insert(self.history.groups[room], entry)
    if #self.history.groups[room] > 150 then
      table.remove(self.history.groups[room], 1)
    end
    self:save()
  end

  function self:list_direct(peer_id)
    return copy_list(self.history.direct[tostring(peer_id)] or {})
  end

  function self:list_group(room)
    return copy_list(self.history.groups[room or "global"] or {})
  end

  function self:all()
    return self.history
  end

  self:load()
  return self
end

return chat_history
]],
  },
  {
    path = "system/network_manager.lua",
    content = [[
local network_manager = {}

local PROTOCOL = "shadowos"
local VERSION = "0.1.0"

local allowed_types = {
  discovery = true,
  discovery_response = true,
  status = true,
  ping = true,
  pong = true,
  direct_message = true,
  group_message = true,
}

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

function network_manager.init(settings, contacts, history, bus, logger)
  local self = {
    settings = settings,
    contacts = contacts,
    history = history,
    bus = bus,
    logger = logger,
    protocol = PROTOCOL,
    version = VERSION,
    modem_side = nil,
    active = false,
    last_error = nil,
    outbox = {},
  }

  function self:profile(status)
    local id = 0
    if os.getComputerID then
      id = os.getComputerID()
    end
    return {
      id = id,
      hostname = self.settings:get("hostname") or ("computer-" .. tostring(id)),
      nickname = self.settings:get("nickname") or self.settings:get("username") or "Shadow",
      status = status or "online",
    }
  end

  function self:scan_modems()
    local result = {}
    if not peripheral or not peripheral.getNames then
      return result
    end
    for _, side in ipairs(peripheral.getNames()) do
      local ok, kind = pcall(peripheral.getType, side)
      if ok and kind == "modem" then
        table.insert(result, side)
      end
    end
    return result
  end

  function self:start(preferred_side)
    local modems = self:scan_modems()
    local side = preferred_side or self.settings:get("modem_side") or modems[1]
    if not side then
      self.active = false
      self.last_error = "Kein Modem gefunden."
      if self.logger then
        self.logger:write("network", self.last_error)
      end
      return false, self.last_error
    end
    if not rednet or not rednet.open then
      self.active = false
      self.last_error = "Rednet ist nicht verfuegbar."
      return false, self.last_error
    end
    local ok, err = pcall(rednet.open, side)
    if not ok then
      self.active = false
      self.last_error = tostring(err)
      if self.logger then
        self.logger:write("network", "Rednet konnte nicht gestartet werden: " .. self.last_error)
      end
      return false, self.last_error
    end
    self.modem_side = side
    self.active = true
    self.settings:set("modem_side", side)
    if self.logger then
      self.logger:write("network", "Rednet gestartet auf " .. side)
    end
    self:broadcast("status", {
      status = "online",
    })
    return true
  end

  function self:stop()
    if rednet and rednet.close and self.modem_side then
      pcall(rednet.close, self.modem_side)
    end
    self.active = false
    if self.logger then
      self.logger:write("network", "Rednet gestoppt.")
    end
  end

  function self:status()
    return {
      active = self.active,
      modem_side = self.modem_side,
      modems = self:scan_modems(),
      last_error = self.last_error,
      profile = self:profile(self.active and "online" or "offline"),
    }
  end

  function self:build_packet(packet_type, receiver_id, payload)
    local profile = self:profile("online")
    return {
      protocol = PROTOCOL,
      version = VERSION,
      type = packet_type,
      senderId = profile.id,
      senderName = profile.nickname,
      senderHostname = profile.hostname,
      receiverId = receiver_id,
      timestamp = now(),
      payload = payload or {},
    }
  end

  function self:validate_packet(packet)
    if type(packet) ~= "table" then
      return false, "Paket ist keine Tabelle."
    end
    if packet.protocol ~= PROTOCOL then
      return false, "Falsches Protokoll."
    end
    if packet.version ~= VERSION then
      return false, "Falsche Version."
    end
    if type(packet.type) ~= "string" or not allowed_types[packet.type] then
      return false, "Unbekannter Pakettyp."
    end
    if type(packet.senderId) ~= "number" then
      return false, "Sender-ID fehlt."
    end
    if type(packet.payload) ~= "table" then
      return false, "Payload muss eine Tabelle sein."
    end
    return true
  end

  function self:record_outgoing(packet, target)
    table.insert(self.outbox, {
      target = target,
      packet = packet,
    })
    if #self.outbox > 50 then
      table.remove(self.outbox, 1)
    end
  end

  function self:send(receiver_id, packet_type, payload)
    local packet = self:build_packet(packet_type, receiver_id, payload)
    self:record_outgoing(packet, receiver_id)
    if not self.active or not rednet or not rednet.send then
      return false, "Netzwerk ist nicht aktiv."
    end
    local ok, err = pcall(rednet.send, receiver_id, packet, PROTOCOL)
    if not ok then
      if self.logger then
        self.logger:write("network", "Senden fehlgeschlagen: " .. tostring(err))
      end
      return false, tostring(err)
    end
    return true
  end

  function self:broadcast(packet_type, payload)
    local packet = self:build_packet(packet_type, nil, payload)
    self:record_outgoing(packet, "broadcast")
    if not self.active or not rednet or not rednet.broadcast then
      return false, "Netzwerk ist nicht aktiv."
    end
    local ok, err = pcall(rednet.broadcast, packet, PROTOCOL)
    if not ok then
      return false, tostring(err)
    end
    return true
  end

  function self:discover()
    return self:broadcast("discovery", self:profile("online"))
  end

  function self:ping(receiver_id)
    return self:send(receiver_id, "ping", {
      sent = now(),
    })
  end

  function self:send_direct(receiver_id, text)
    self.history:append_direct(receiver_id, {
      direction = "out",
      sender = self:profile().nickname,
      text = text,
    })
    self.bus:broadcast("chat:message", {
      direction = "out",
      peerId = receiver_id,
      text = text,
    })
    return self:send(receiver_id, "direct_message", {
      text = text,
    })
  end

  function self:send_group(room, text)
    room = room or "global"
    self.history:append_group(room, {
      direction = "out",
      room = room,
      sender = self:profile().nickname,
      text = text,
    })
    self.bus:broadcast("chat:message", {
      direction = "out",
      room = room,
      text = text,
    })
    return self:broadcast("group_message", {
      room = room,
      text = text,
    })
  end

  function self:process_packet(sender_id, packet)
    local valid, reason = self:validate_packet(packet)
    if not valid then
      if self.logger then
        self.logger:write("network", "Paket verworfen: " .. tostring(reason))
      end
      return false, reason
    end

    local profile = {
      id = packet.senderId,
      hostname = packet.senderHostname,
      nickname = packet.senderName,
      status = packet.payload.status or "online",
    }
    self.contacts:update(profile)

    if packet.type == "discovery" then
      self:send(packet.senderId, "discovery_response", self:profile("online"))
    elseif packet.type == "discovery_response" or packet.type == "status" then
      self.bus:broadcast("network:contact", profile)
    elseif packet.type == "ping" then
      self:send(packet.senderId, "pong", {
        replyTo = packet.timestamp,
      })
    elseif packet.type == "pong" then
      self.bus:broadcast("network:pong", {
        senderId = packet.senderId,
        timestamp = packet.timestamp,
      })
    elseif packet.type == "direct_message" then
      local text = tostring(packet.payload.text or "")
      self.history:append_direct(packet.senderId, {
        direction = "in",
        sender = packet.senderName,
        text = text,
      })
      self.bus:broadcast("chat:message", {
        direction = "in",
        peerId = packet.senderId,
        sender = packet.senderName,
        text = text,
      })
    elseif packet.type == "group_message" then
      local room = packet.payload.room or "global"
      local text = tostring(packet.payload.text or "")
      self.history:append_group(room, {
        direction = "in",
        room = room,
        sender = packet.senderName,
        text = text,
      })
      self.bus:broadcast("chat:message", {
        direction = "in",
        room = room,
        sender = packet.senderName,
        text = text,
      })
    end

    if self.logger then
      self.logger:write("network", "Paket verarbeitet: " .. packet.type .. " von " .. tostring(packet.senderId))
    end
    return true
  end

  function self:handle_event(event)
    if event[1] ~= "rednet_message" then
      return false
    end
    local sender_id = event[2]
    local packet = event[3]
    local protocol = event[4]
    if protocol ~= PROTOCOL then
      return false
    end
    self:process_packet(sender_id, packet)
    return true
  end

  return self
end

return network_manager
]],
  },
  {
    path = "system/theme_manager.lua",
    content = [[
local theme_manager = {}

local default_themes = {
  shadow_dark = {
    id = "shadow_dark",
    name = "ShadowOS Dark",
    background = colors.black,
    desktop_text = colors.lightGray,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.blue,
    title_inactive = colors.gray,
    border = colors.cyan,
    border_inactive = colors.gray,
    text = colors.lightGray,
    muted = colors.gray,
    accent = colors.cyan,
    taskbar = colors.gray,
    taskbar_active = colors.blue,
    menu = colors.gray,
    notification = colors.blue,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
  kali_inspired = {
    id = "kali_inspired",
    name = "Kali Inspired",
    background = colors.black,
    desktop_text = colors.lightBlue,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.cyan,
    title_inactive = colors.blue,
    border = colors.lightBlue,
    border_inactive = colors.gray,
    text = colors.white,
    muted = colors.lightGray,
    accent = colors.cyan,
    taskbar = colors.blue,
    taskbar_active = colors.cyan,
    menu = colors.blue,
    notification = colors.cyan,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
  matrix = {
    id = "matrix",
    name = "Matrix",
    background = colors.black,
    desktop_text = colors.lime,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.green,
    title_inactive = colors.gray,
    border = colors.lime,
    border_inactive = colors.green,
    text = colors.lime,
    muted = colors.green,
    accent = colors.lime,
    taskbar = colors.green,
    taskbar_active = colors.lime,
    menu = colors.green,
    notification = colors.green,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
  retro = {
    id = "retro",
    name = "Retro",
    background = colors.blue,
    desktop_text = colors.white,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.brown,
    title_inactive = colors.gray,
    border = colors.orange,
    border_inactive = colors.gray,
    text = colors.white,
    muted = colors.lightGray,
    accent = colors.orange,
    taskbar = colors.brown,
    taskbar_active = colors.orange,
    menu = colors.brown,
    notification = colors.orange,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
}

local order = {
  "shadow_dark",
  "kali_inspired",
  "matrix",
  "retro",
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source) do
    result[key] = value
  end
  return result
end

function theme_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    themes = {},
    order = order,
    dir = combine(root or "", "data/themes"),
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:write_default_files()
    self:ensure_dir()
    for id, theme in pairs(default_themes) do
      local path = fs.combine(self.dir, id .. ".cfg")
      if not fs.exists(path) then
        local handle = fs.open(path, "w")
        if handle then
          handle.write(textutils.serialize(theme))
          handle.close()
        end
      end
    end
  end

  function self:load()
    self.themes = {}
    for id, theme in pairs(default_themes) do
      self.themes[id] = copy_table(theme)
    end
    self:write_default_files()

    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".cfg" then
        local path = fs.combine(self.dir, file_name)
        local handle = fs.open(path, "r")
        if handle then
          local content = handle.readAll()
          handle.close()
          local ok, loaded = pcall(textutils.unserialize, content)
          if ok and type(loaded) == "table" and loaded.id then
            self.themes[loaded.id] = loaded
          elseif self.logger then
            self.logger:error("Theme ungueltig: " .. tostring(file_name))
          end
        end
      end
    end
  end

  function self:get(id)
    id = id or self.settings:get("theme")
    return self.themes[id] or self.themes.shadow_dark
  end

  function self:current()
    return self:get(self.settings:get("theme"))
  end

  function self:list()
    local result = {}
    for _, id in ipairs(self.order) do
      if self.themes[id] then
        table.insert(result, {
          id = id,
          name = self.themes[id].name or id,
        })
      end
    end
    return result
  end

  function self:next_id()
    local current = self.settings:get("theme")
    for index, id in ipairs(self.order) do
      if id == current then
        return self.order[index % #self.order + 1]
      end
    end
    return self.order[1]
  end

  function self:set(id)
    if not self.themes[id] then
      return false, "Theme nicht gefunden: " .. tostring(id)
    end
    self.settings:set("theme", id)
    if self.logger then
      self.logger:info("Theme gesetzt: " .. id)
    end
    return true
  end

  self:load()
  return self
end

return theme_manager
]],
  },
  {
    path = "system/wallpaper_manager.lua",
    content = [[
local wallpaper_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function wallpaper_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    dir = combine(root or "", "data/wallpapers"),
    cached_path = nil,
    cached_image = nil,
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:list()
    self:ensure_dir()
    local result = {}
    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".nfp" then
        table.insert(result, file_name)
      end
    end
    table.sort(result)
    return result
  end

  function self:get_path()
    local configured = self.settings:get("wallpaper")
    if configured and configured ~= "" then
      local full_path = combine(self.root, configured)
      if fs.exists(full_path) then
        return full_path
      end
    end

    local wallpapers = self:list()
    if wallpapers[1] then
      return fs.combine(self.dir, wallpapers[1])
    end
    return nil
  end

  function self:set(path)
    if not path or path == "" then
      self.settings:set("wallpaper", "")
      self.cached_path = nil
      self.cached_image = nil
      return true
    end

    local full_path = combine(self.root, path)
    if not fs.exists(full_path) then
      return false, "Wallpaper nicht gefunden."
    end
    if string.sub(path, -4) ~= ".nfp" then
      return false, "Nur .nfp-Wallpaper werden unterstuetzt."
    end
    self.settings:set("wallpaper", path)
    self.cached_path = nil
    self.cached_image = nil
    return true
  end

  function self:save_current(name)
    local source = self:get_path()
    if not source or not fs.exists(source) then
      return false, "Kein aktuelles Wallpaper gefunden."
    end
    self:ensure_dir()
    name = tostring(name or "")
    name = string.gsub(name, "[^%w%._%-]", "_")
    if name == "" then
      name = "saved_wallpaper"
    end
    if string.sub(name, -4) ~= ".nfp" then
      name = name .. ".nfp"
    end
    local target = fs.combine(self.dir, name)
    local index = 1
    while fs.exists(target) do
      target = fs.combine(self.dir, string.sub(name, 1, -5) .. "_" .. tostring(index) .. ".nfp")
      index = index + 1
    end
    local input = fs.open(source, "r")
    if not input then
      return false, "Wallpaper konnte nicht gelesen werden."
    end
    local content = input.readAll() or ""
    input.close()
    local output = fs.open(target, "w")
    if not output then
      return false, "Wallpaper konnte nicht gespeichert werden."
    end
    output.write(content)
    output.close()
    return true, "data/wallpapers/" .. fs.getName(target)
  end

  function self:load_image()
    local path = self:get_path()
    if not path then
      self.cached_path = nil
      self.cached_image = nil
      return nil
    end
    if path == self.cached_path and self.cached_image then
      return self.cached_image
    end
    local ok, image = pcall(paintutils.loadImage, path)
    if ok and image then
      self.cached_path = path
      self.cached_image = image
      return image
    end
    if self.logger then
      self.logger:error("Wallpaper konnte nicht geladen werden: " .. tostring(path))
    end
    return nil
  end

  function self:draw(theme)
    local width, height = term.getSize()
    term.setBackgroundColor(theme.background or colors.black)
    term.setTextColor(theme.desktop_text or colors.lightGray)
    term.clear()

    local image = self:load_image()
    if image then
      local img_height = #image
      local img_width = 0
      if image[1] then
        img_width = #image[1]
      end
      local x = math.max(1, math.floor((width - img_width) / 2) + 1)
      local y = math.max(1, math.floor((height - 1 - img_height) / 2) + 1)
      paintutils.drawImage(image, x, y)
    end
  end

  self:ensure_dir()
  return self
end

return wallpaper_manager
]],
  },
  {
    path = "system/desktop_icons.lua",
    content = [[
local desktop_icons = {}

local default_icons = {
  { id = "terminal", label = "Terminal", app_id = "terminal", x = 2, y = 5, symbol = ">" },
  { id = "files", label = "Dateien", app_id = "files", x = 2, y = 8, symbol = "#" },
  { id = "settings", label = "Setup", app_id = "settings", x = 2, y = 11, symbol = "*" },
  { id = "chat", label = "Chat", app_id = "chat", x = 14, y = 5, symbol = "@" },
  { id = "packages", label = "Pakete", app_id = "packages", x = 14, y = 8, symbol = "+" },
  { id = "devtools", label = "Dev", app_id = "devtools", x = 14, y = 11, symbol = "D" },
  { id = "notes", label = "Notizen", app_id = "notes", x = 26, y = 5, symbol = "N" },
  { id = "calculator", label = "Rechner", app_id = "calculator", x = 26, y = 8, symbol = "=" },
  { id = "games", label = "Spiele", app_id = "games", x = 26, y = 11, symbol = "G" },
  { id = "appmanager", label = "Apps", app_id = "appmanager", x = 38, y = 5, symbol = "A" },
  { id = "changelog", label = "Change", app_id = "changelog", x = 38, y = 8, symbol = "C" },
  { id = "contacts", label = "Kontakte", app_id = "contacts", x = 38, y = 11, symbol = "&" },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_icon_list(source)
  local result = {}
  for _, icon in ipairs(source or {}) do
    local item = {}
    for key, value in pairs(icon) do
      item[key] = value
    end
    table.insert(result, item)
  end
  return result
end

local function copy_icons()
  return copy_icon_list(default_icons)
end

local function icon_width(icon)
  return math.max(8, #(tostring(icon and icon.label or icon and icon.id or "")))
end

local function spacing_value(spacing)
  if spacing == "small" then
    return 8
  elseif spacing == "large" then
    return 16
  elseif spacing == "normal" then
    return 12
  end
  spacing = tonumber(spacing) or 12
  if spacing <= 8 then
    return 8
  elseif spacing >= 16 then
    return 16
  end
  return 12
end

local function clamp(value, min_value, max_value)
  value = tonumber(value) or min_value
  if value < min_value then
    return min_value
  end
  if value > max_value then
    return max_value
  end
  return value
end

function desktop_icons.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/desktop_icons.cfg"),
    layout_path = combine(root or "", "data/desktop_layout.cfg"),
    icons = copy_icons(),
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.icons = copy_icon_list(loaded)
      return true
    end
    if self.logger then
      self.logger:error("Desktop-Icons ungueltig, Standardwerte werden genutzt.")
    end
    self.icons = copy_icons()
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.icons))
    handle.close()
    return true
  end

  function self:save_layout(config)
    self:ensure_data_dir()
    local handle = fs.open(self.layout_path, "w")
    if not handle then
      return false
    end
    local payload = {
      version = 1,
      saved_at = os.epoch and os.epoch("utc") or os.clock(),
      icons = copy_icon_list(self.icons),
      config = config or {},
    }
    handle.write(textutils.serialize(payload))
    handle.close()
    return true
  end

  function self:load_layout()
    self:ensure_data_dir()
    if not fs.exists(self.layout_path) then
      return false, "Kein gespeichertes Desktop-Layout vorhanden."
    end
    local handle = fs.open(self.layout_path, "r")
    if not handle then
      return false, "Desktop-Layout konnte nicht geoeffnet werden."
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if not ok or type(loaded) ~= "table" then
      return false, "Desktop-Layout ist ungueltig."
    end

    local icons = loaded.icons or loaded
    if type(icons) ~= "table" then
      return false, "Desktop-Layout enthaelt keine Icons."
    end

    self.icons = copy_icon_list(icons)
    self:save()
    return true, loaded.config or {}
  end

  function self:list()
    return self.icons
  end

  function self:defaults()
    return copy_icons()
  end

  function self:reset()
    self.icons = copy_icons()
    self:save()
    return true
  end

  function self:has(app_id)
    for _, icon in ipairs(self.icons) do
      if icon.app_id == app_id or icon.id == app_id then
        return true
      end
    end
    return false
  end

  function self:next_slot()
    local taken = {}
    for _, icon in ipairs(self.icons) do
      taken[tostring(icon.x) .. ":" .. tostring(icon.y)] = true
    end
    for y = 5, 17, 3 do
      for x = 2, 50, 12 do
        if not taken[tostring(x) .. ":" .. tostring(y)] then
          return x, y
        end
      end
    end
    return 2, 5
  end

  function self:arrange(screen_w, screen_h, spacing)
    screen_w = tonumber(screen_w) or 51
    screen_h = tonumber(screen_h) or 19
    spacing = spacing_value(spacing)
    local row_step = 3
    local column_step = 14
    if spacing <= 8 then
      row_step = 2
      column_step = 10
    elseif spacing >= 16 then
      row_step = 4
      column_step = 18
    end
    local x = 2
    local y = 5
    local max_y = math.max(5, screen_h - 2)
    local max_x = math.max(2, screen_w - 8)
    for _, icon in ipairs(self.icons) do
      icon.x = x
      icon.y = y
      y = y + row_step
      if y > max_y then
        y = 5
        x = x + column_step
        if x > max_x then
          x = 2
        end
      end
    end
    self:save()
    return true
  end

  function self:add(icon)
    if not icon then
      return false
    end
    self:remove(icon.id or icon.app_id)
    table.insert(self.icons, icon)
    self:save()
    return true
  end

  function self:remove(id)
    local changed = false
    for index = #self.icons, 1, -1 do
      if self.icons[index].id == id or self.icons[index].app_id == id then
        table.remove(self.icons, index)
        changed = true
      end
    end
    if changed then
      self:save()
    end
    return changed
  end

  function self:show_app(app)
    if not app then
      return false
    end
    if self:has(app.id) then
      return true
    end
    local x, y = self:next_slot()
    return self:add({
      id = app.id,
      label = app.name or app.id,
      app_id = app.id,
      x = x,
      y = y,
      symbol = app.icon or "*",
    })
  end

  function self:set_visible(app, visible)
    if visible then
      return self:show_app(app)
    end
    return self:remove(app and app.id or app)
  end

  function self:move(id, x, y, screen_w, screen_h)
    screen_w = tonumber(screen_w) or 51
    screen_h = tonumber(screen_h) or 19
    for _, icon in ipairs(self.icons) do
      if icon.id == id then
        local max_x = math.max(1, screen_w - icon_width(icon) + 1)
        local max_y = math.max(1, screen_h - 2)
        icon.x = clamp(x, 1, max_x)
        icon.y = clamp(y, 1, max_y)
        self:save()
        return true
      end
    end
    return false
  end

  function self:at(x, y)
    for _, icon in ipairs(self.icons) do
      local width = icon_width(icon)
      if x >= icon.x and x < icon.x + width and y >= icon.y and y <= icon.y + 1 then
        return icon
      end
    end
    return nil
  end

  self:load()
  return self
end

return desktop_icons
]],
  },
  {
    path = "system/notification_center.lua",
    content = [[
local notification_center = {}

function notification_center.init(logger)
  local self = {
    logger = logger,
    items = {},
    history = {},
    ttl = 6,
  }

  function self:add(text, kind)
    local item = {
      text = tostring(text),
      kind = kind or "info",
      created = os.clock(),
    }
    table.insert(self.items, item)
    table.insert(self.history, item)
    if #self.items > 5 then
      table.remove(self.items, 1)
    end
    if #self.history > 50 then
      table.remove(self.history, 1)
    end
    if self.logger then
      self.logger:info("Benachrichtigung: " .. item.text)
    end
  end

  function self:visible()
    local result = {}
    local now = os.clock()
    for _, item in ipairs(self.items) do
      if now - item.created < self.ttl then
        table.insert(result, item)
      end
    end
    return result
  end

  function self:has_visible()
    return #self:visible() > 0
  end

  function self:list_history()
    return self.history
  end

  return self
end

return notification_center
]],
  },
  {
    path = "system/redraw_manager.lua",
    content = [[
local redraw_manager = {}

function redraw_manager.init(logger)
  local width, height = term.getSize()
  local self = {
    logger = logger,
    dirty = true,
    reason = "init",
    draw_count = 0,
    width = width,
    height = height,
  }

  function self:mark(reason)
    self.dirty = true
    self.reason = reason or "update"
  end

  function self:needs_draw()
    local current_width, current_height = term.getSize()
    if current_width ~= self.width or current_height ~= self.height then
      self.width = current_width
      self.height = current_height
      self:mark("term_resize")
    end
    return self.dirty
  end

  function self:after_draw()
    self.dirty = false
    self.draw_count = self.draw_count + 1
  end

  function self:stats()
    return {
      dirty = self.dirty,
      reason = self.reason,
      draw_count = self.draw_count,
      width = self.width,
      height = self.height,
    }
  end

  return self
end

return redraw_manager
]],
  },
  {
    path = "system/desktop.lua",
    content = [[
local desktop = {}

function desktop.init(kernel)
  local ui = kernel:load("system/ui.lua")
  local self = {
    kernel = kernel,
    ui = ui,
    start_open = false,
    clock_open = false,
    clock_x = nil,
    clock_w = nil,
    icon_dragging = nil,
  }

  local function t(key, fallback)
    return self.kernel.language:t(key, fallback)
  end

  local function scale_value(small, normal, large)
    local scale = self.kernel.settings:get("ui_scale")
    if scale == "small" then
      return small
    elseif scale == "large" then
      return large
    end
    return normal
  end

  local function start_rows()
    return {
      { id = "settings", text = t("start.settings", "Einstellungen"), app = "settings" },
      { id = "appmanager", text = t("start.app_manager", "App-Manager"), app = "appmanager" },
      { id = "lock", text = t("start.lock", "PC sperren"), action = "lock" },
      { id = "exit", text = t("start.exit", "ShadowOS verlassen"), action = "exit" },
      { id = "reboot", text = t("start.reboot", "Neu starten"), action = "reboot" },
      { id = "shutdown", text = t("start.shutdown", "Herunterfahren"), action = "shutdown" },
    }
  end

  function self:add_notification(text)
    self.kernel.notifications:add(text)
    self.kernel.redraw:mark("notification")
  end

  function self:draw_base()
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    term.setCursorBlink(false)
    self.kernel.wallpaper:draw(theme)
    self.ui.write_at(2, 2, "ShadowOS", 20, theme.accent, theme.background)
    self.ui.write_at(2, 3, t("desktop.subtitle", "Alpha 1.1"), 24, theme.muted, theme.background)
    self.ui.write_at(2, height - 2, t("desktop.ready", "Bereit"), 24, theme.muted, theme.background)
    self:draw_icons(theme)
  end

  function self:draw_icons(theme)
    for _, icon in ipairs(self.kernel.desktop_icons:list()) do
      local app = self.kernel.app_manager:get(icon.app_id)
      if app and self.kernel.app_manager:is_visible(app) then
        local label = self.kernel.language:app_name(app) or icon.label or icon.id
        local symbol = icon.symbol or "*"
        self.ui.write_at(icon.x, icon.y, "[" .. symbol .. "]", 3, theme.accent, theme.background)
        self.ui.write_at(icon.x, icon.y + 1, label, math.max(8, #label), theme.desktop_text, theme.background)
      end
    end
  end

  local function desktop_edit_enabled()
    return self.kernel.settings:get("desktop_edit_mode") == true
  end

  function self:has_dragging_from(source)
    return self.icon_dragging ~= nil and self.icon_dragging.source == (source or "terminal")
  end

  function self:release_drag()
    self.icon_dragging = nil
  end

  function self:move_dragged_icon(x, y)
    if not self.icon_dragging then
      return false
    end
    local screen_w, screen_h = term.getSize()
    local target_x = x - (self.icon_dragging.dx or 0)
    local target_y = y - (self.icon_dragging.dy or 0)
    local ok = self.kernel.desktop_icons:move(self.icon_dragging.id, target_x, target_y, screen_w, screen_h)
    if ok then
      self.kernel.settings:set("desktop_auto_arrange", false)
      self.kernel.redraw:mark("desktop_icon_drag")
    end
    return ok
  end

  function self:draw_taskbar()
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    self.ui.write_at(1, height, string.rep(" ", width), width, theme.text, theme.taskbar)
    local start_label = t("taskbar.start", "[Start]")
    self.ui.write_at(1, height, start_label, #start_label, theme.text, theme.taskbar_active)

    local x = #start_label + 2
    for _, win in ipairs(self.kernel.window_manager:list()) do
      local label = " " .. win.title .. " "
      local bg = win.id == self.kernel.window_manager.active_id and theme.taskbar_active or theme.taskbar
      if x + #label < width - 10 then
        self.ui.write_at(x, height, label, #label, theme.text, bg)
        win.taskbar_x = x
        win.taskbar_w = #label
        x = x + #label + 1
      end
    end

    local net = self.kernel.network:status()
    local net_text = net.active and "NET" or "---"
    local disk_text = ""
    if self.kernel.settings:get("taskbar_storage") == true and self.kernel.statistics then
      disk_text = " " .. self.kernel.statistics:taskbar_text()
    end
    local time_text = textutils.formatTime(os.time(), true)
    local date_text = self.kernel.minecraft_date:format()
    local status_text = net_text .. disk_text .. " " .. date_text .. " " .. time_text
    self.ui.write_at(width - #status_text, height, status_text, #status_text + 1, theme.text, theme.taskbar)
    self.clock_x = width - #status_text
    self.clock_w = #status_text + 1
  end

  function self:draw_start_menu()
    if not self.start_open then
      return
    end
    local _, height = term.getSize()
    local theme = self.kernel.theme:current()
    local rows = start_rows()
    local menu_h = #rows + 1
    local y = math.max(1, height - menu_h)
    local width = scale_value(22, 26, 34)
    self.ui.clear_rect(1, y, width, menu_h, theme.menu)
    self.ui.write_at(1, y, " " .. t("start.title", "ShadowOS Start"), width, theme.text, theme.taskbar_active)
    for index, row in ipairs(rows) do
      self.ui.write_at(2, y + index, row.text, width - 2, theme.text, theme.menu)
    end
  end

  function self:draw_clock_popup()
    if not self.clock_open then
      return
    end
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    local info = self.kernel:system_info()
    local net = info.network or {}
    local date = info.minecraft_date or {}
    local rows = {
      " " .. t("clock.time", "Uhrzeit") .. ": " .. textutils.formatTime(os.time(), true),
      " " .. t("clock.date", "Datum") .. ": " .. tostring(info.minecraft_date_text or ""),
      " " .. t("clock.mc_day", "MC-Tag") .. ": " .. tostring(date.day_index or 0),
      " " .. t("clock.uptime", "Uptime") .. ": " .. string.format("%.1fs", info.uptime or 0),
      " " .. t("clock.computer", "Computer-ID") .. ": " .. tostring(info.computer_id or "?"),
      " " .. t("clock.hostname", "Hostname") .. ": " .. tostring(info.hostname or ""),
      " " .. t("clock.network", "Netzwerk") .. ": " .. (net.active and t("status.online", "online") or t("status.offline", "offline")),
    }
    local box_w = math.min(scale_value(30, 36, 44), width)
    local box_h = #rows + 2
    local x = math.max(1, width - box_w + 1)
    local y = math.max(1, height - box_h)
    self.ui.clear_rect(x, y, box_w, box_h, theme.menu)
    self.ui.write_at(x, y, " " .. t("clock.title", "ShadowOS Info"), box_w, theme.text, theme.taskbar_active)
    for index, row in ipairs(rows) do
      self.ui.write_at(x, y + index, row, box_w, theme.text, theme.menu)
    end
  end

  function self:draw_notifications()
    local width, _ = term.getSize()
    local theme = self.kernel.theme:current()
    local y = 2
    local items = self.kernel.notifications:visible()
    for index = #items, 1, -1 do
      local note = items[index]
      local bg = theme.notification or colors.blue
      local fg = theme.text or colors.white
      if note.kind == "error" then
        bg = theme.error or colors.red
      elseif note.kind == "success" then
        bg = theme.success or colors.lime
      end
      local note_w = math.min(scale_value(24, 31, 39), width)
      local text = self.ui.pad(note.text, note_w - 1)
      self.ui.write_at(width - note_w, y, " " .. text, note_w, fg, bg)
      y = y + 1
    end
  end

  function self:draw_panels()
    self:draw_taskbar()
    self:draw_start_menu()
    self:draw_clock_popup()
    self:draw_notifications()
  end

  function self:handle_event(event)
    if event[1] == "mouse_drag" and self.icon_dragging then
      return self:move_dragged_icon(event[3], event[4])
    elseif event[1] == "mouse_up" then
      self.icon_dragging = nil
      return false
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    local _, height = term.getSize()
    local source = event[5] or "terminal"

    if y == height and self.clock_x and x >= self.clock_x and x < self.clock_x + self.clock_w then
      self.clock_open = not self.clock_open
      self.start_open = false
      return true
    end

    if y == height and x <= 7 then
      self.start_open = not self.start_open
      self.clock_open = false
      return true
    end

    if y == height then
      for _, win in ipairs(self.kernel.window_manager:list()) do
        if win.taskbar_x and x >= win.taskbar_x and x < win.taskbar_x + win.taskbar_w then
          if win.minimized then
            self.kernel.window_manager:restore(win.id)
          else
            self.kernel.window_manager:focus(win.id)
          end
          return true
        end
      end
    end

    if not self.start_open then
      if self.kernel.window_manager and self.kernel.window_manager:window_at(x, y) then
        return false
      end
      local icon = self.kernel.desktop_icons:at(x, y)
      if icon then
        local app = self.kernel.app_manager:get(icon.app_id)
        if not app or not self.kernel.app_manager:is_visible(app) then
          return false
        end
        if desktop_edit_enabled() then
          self.kernel.settings:set("desktop_auto_arrange", false)
          self.icon_dragging = {
            id = icon.id,
            dx = x - icon.x,
            dy = y - icon.y,
            source = source,
          }
          self.kernel.redraw:mark("desktop_icon_pickup")
          return true
        end
        self.kernel:launch_app(icon.app_id)
        return true
      end
      return false
    end

    local rows = start_rows()
    local menu_h = #rows + 1
    local menu_y = math.max(1, height - menu_h)
    local menu_w = scale_value(22, 26, 34)
    if x > menu_w or y < menu_y or y >= menu_y + menu_h then
      self.start_open = false
      return true
    end

    local row_index = y - menu_y
    local row = rows[row_index]
    if row and row.app then
      self.kernel:launch_app(row.app)
      self.start_open = false
      return true
    end
    if row and row.action == "exit" then
      self.kernel:request_exit_shell()
      return true
    end

    if row and row.action == "lock" then
      self.kernel:request_lock()
      self.start_open = false
      return true
    end

    if row and row.action == "reboot" then
      self.kernel:request_reboot()
      return true
    end

    if row and row.action == "shutdown" then
      self.kernel:request_shutdown()
      return true
    end

    return true
  end

  return self
end

return desktop
]],
  },
  {
    path = "system/ui.lua",
    content = [[
local ui = {}

function ui.set_colors(fg, bg)
  if bg then
    term.setBackgroundColor(bg)
  end
  if fg then
    term.setTextColor(fg)
  end
end

function ui.pad(text, width)
  text = tostring(text or "")
  if width and #text > width then
    if width <= 1 then
      return string.sub(text, 1, width)
    end
    return string.sub(text, 1, width - 1) .. "~"
  end
  if not width then
    return text
  end
  return text .. string.rep(" ", math.max(0, width - #text))
end

function ui.write_at(x, y, text, width, fg, bg)
  local max_w, max_h = term.getSize()
  if y < 1 or y > max_h or x > max_w then
    return
  end
  if x < 1 then
    local trim = 2 - x
    text = string.sub(tostring(text or ""), trim)
    x = 1
  end
  if width then
    width = math.min(width, max_w - x + 1)
    if width <= 0 then
      return
    end
    text = ui.pad(text, width)
  end
  ui.set_colors(fg, bg)
  term.setCursorPos(x, y)
  term.write(text)
end

function ui.clear_rect(x, y, width, height, bg)
  if width <= 0 or height <= 0 then
    return
  end
  ui.set_colors(colors.white, bg or colors.black)
  for row = 0, height - 1 do
    ui.write_at(x, y + row, "", width, colors.white, bg or colors.black)
  end
end

function ui.frame(x, y, width, height, title, focused, theme)
  if width < 4 or height < 3 then
    return
  end

  theme = theme or {}
  local border = focused and (theme.border or colors.cyan) or (theme.border_inactive or colors.gray)
  local title_bg = focused and (theme.title or colors.blue) or (theme.title_inactive or colors.gray)
  local title_fg = theme.text or colors.white
  local body_bg = theme.window or colors.black
  local inactive_bg = theme.window_inactive or colors.gray

  ui.write_at(x, y, "+" .. string.rep("-", width - 2) .. "+", width, title_fg, title_bg)
  for row = 1, height - 2 do
    ui.write_at(x, y + row, "|", 1, border, body_bg)
    ui.write_at(x + width - 1, y + row, "|", 1, border, body_bg)
  end
  ui.write_at(x, y + height - 1, "+" .. string.rep("-", width - 2) .. "+", width, border, body_bg)

  local label = " " .. tostring(title or "Fenster") .. " "
  ui.write_at(x + 1, y, label, math.max(1, width - 8), title_fg, title_bg)
  ui.write_at(x + width - 6, y, "^", 1, title_fg, focused and title_bg or inactive_bg)
  ui.write_at(x + width - 4, y, "_", 1, title_fg, focused and title_bg or inactive_bg)
  ui.write_at(x + width - 2, y, "x", 1, title_fg, focused and title_bg or inactive_bg)
end

return ui
]],
  },
  {
    path = "lib/shadow_api.lua",
    content = [[
local shadow_api = {}

function shadow_api.create(kernel)
  local api = {}

  local function arrange_desktop_if_needed()
    if kernel.settings:get("desktop_auto_arrange") ~= false then
      local width, height = term.getSize()
      kernel.desktop_icons:arrange(width, height, kernel.settings:get("desktop_icon_spacing"))
    end
  end

  local function safe_snapshot(reason, paths)
    if not kernel.backups or not kernel.backups.snapshot then
      return nil, "Backup-System nicht verfuegbar."
    end
    local ok, path_or_err, err = pcall(function()
      return kernel.backups:snapshot(reason, paths)
    end)
    if ok then
      return path_or_err, err
    end
    if kernel.logger and kernel.logger.error then
      pcall(function()
        kernel.logger:error("Snapshot uebersprungen: " .. tostring(path_or_err))
      end)
    end
    return nil, tostring(path_or_err)
  end

  local function invalidate_statistics()
    if kernel.statistics then
      kernel.statistics.cache = nil
      kernel.statistics.cache_at = 0
    end
  end

  function api.log(message)
    kernel.logger:info(message)
  end

  function api.notify(message)
    kernel.notifications:add(message)
    kernel.redraw:mark("notification")
    kernel.bus:broadcast("notification:new", {
      message = message,
    })
  end

  function api.openWindow(app_id)
    return kernel:launch_app(app_id)
  end

  function api.closeWindow(window_id)
    return kernel.window_manager:close(window_id)
  end

  function api.getTheme()
    return kernel.theme:current()
  end

  function api.getThemeId()
    return kernel.settings:get("theme")
  end

  function api.listThemes()
    return kernel.theme:list()
  end

  function api.setTheme(theme_id)
    safe_snapshot("theme_change")
    local ok, err = kernel.theme:set(theme_id)
    if ok then
      kernel.redraw:mark("theme")
    end
    return ok, err
  end

  function api.nextTheme()
    return api.setTheme(kernel.theme:next_id())
  end

  function api.getWallpaper()
    return kernel.settings:get("wallpaper")
  end

  function api.listWallpapers()
    return kernel.wallpaper:list()
  end

  function api.setWallpaper(path)
    safe_snapshot("wallpaper_change")
    local ok, err = kernel.wallpaper:set(path)
    if ok then
      kernel.redraw:mark("wallpaper")
    end
    return ok, err
  end

  function api.resetWallpaper()
    return api.setWallpaper("data/wallpapers/shadowos.nfp")
  end

  function api.saveCurrentWallpaper(name)
    local ok, path_or_err = kernel.wallpaper:save_current(name)
    if ok then
      kernel.redraw:mark("wallpaper_saved")
    end
    return ok, path_or_err
  end

  function api.t(key, fallback)
    return kernel.language:t(key, fallback)
  end

  function api.getLanguage()
    return kernel.language:current()
  end

  function api.listLanguages()
    return kernel.language:list()
  end

  function api.setLanguage(language_id)
    local ok, err = kernel.language:set(language_id)
    if ok then
      kernel.redraw:mark("language")
      kernel.bus:broadcast("language:changed", {
        language = language_id,
      })
    end
    return ok, err
  end

  function api.getSystemInfo()
    return kernel:system_info()
  end

  function api.getStatistics()
    if kernel.statistics and kernel.statistics.collect then
      return kernel.statistics:collect()
    end
    return {}
  end

  function api.getStorageInfo()
    if kernel.statistics and kernel.statistics.storage then
      return kernel.statistics:storage()
    end
    return {}
  end

  function api.getChangelogSummary()
    if kernel.changelog and kernel.changelog.summary then
      return kernel.changelog:summary()
    end
    return {}
  end

  function api.listChangelogReleases()
    if kernel.changelog and kernel.changelog.releases then
      return kernel.changelog:releases()
    end
    return {}
  end

  function api.listUpdateHistory()
    if kernel.changelog and kernel.changelog.updates then
      return kernel.changelog:updates()
    end
    return {}
  end

  function api.hasPendingWhatsNew()
    return kernel.changelog and kernel.changelog.has_pending_whats_new and kernel.changelog:has_pending_whats_new() or false
  end

  function api.acknowledgeWhatsNew()
    if kernel.changelog and kernel.changelog.acknowledge_whats_new then
      return kernel.changelog:acknowledge_whats_new()
    end
    return false
  end

  function api.getStorageWarning(percent)
    if kernel.statistics and kernel.statistics.warning_for_percent then
      return kernel.statistics:warning_for_percent(percent)
    end
    return nil
  end

  function api.previewBootAnimation()
    if kernel.animations and kernel.animations.boot then
      kernel.animations:boot(kernel.name, kernel.settings:get("boot_animation_duration"))
      kernel.redraw:mark("boot_preview")
      return true
    end
    return false
  end

  function api.playSystemSound(name)
    return kernel.sounds:play(name)
  end

  function api.listDesktopIcons()
    return kernel.desktop_icons:list()
  end

  function api.isAppOnDesktop(app_id)
    return kernel.desktop_icons:has(app_id)
  end

  function api.showAppOnDesktop(app_id)
    local app = kernel.app_manager:get(app_id)
    local ok = kernel.desktop_icons:show_app(app)
    if ok then
      arrange_desktop_if_needed()
      kernel.redraw:mark("desktop_icon")
    end
    return ok
  end

  function api.hideAppFromDesktop(app_id)
    local ok = kernel.desktop_icons:remove(app_id)
    if ok then
      arrange_desktop_if_needed()
      kernel.redraw:mark("desktop_icon")
    end
    return ok
  end

  function api.moveDesktopIcon(id, x, y)
    local width, height = term.getSize()
    local ok = kernel.desktop_icons:move(id, x, y, width, height)
    if ok then
      kernel.redraw:mark("desktop_icon")
    end
    return ok
  end

  function api.saveDesktopLayout()
    local ok = kernel.desktop_icons:save_layout({
      desktop_auto_arrange = kernel.settings:get("desktop_auto_arrange"),
      desktop_icon_spacing = kernel.settings:get("desktop_icon_spacing"),
      desktop_edit_mode = kernel.settings:get("desktop_edit_mode"),
    })
    if ok then
      kernel.redraw:mark("desktop_save")
    end
    return ok
  end

  function api.loadDesktopLayout()
    local ok, config_or_err = kernel.desktop_icons:load_layout()
    if ok and type(config_or_err) == "table" then
      if config_or_err.desktop_auto_arrange ~= nil then
        kernel.settings:set("desktop_auto_arrange", config_or_err.desktop_auto_arrange)
      end
      if config_or_err.desktop_icon_spacing ~= nil then
        kernel.settings:set("desktop_icon_spacing", config_or_err.desktop_icon_spacing)
      end
      if config_or_err.desktop_edit_mode ~= nil then
        kernel.settings:set("desktop_edit_mode", config_or_err.desktop_edit_mode)
      end
    end
    if ok then
      kernel.redraw:mark("desktop_load")
    end
    return ok, config_or_err
  end

  function api.arrangeDesktopIcons()
    local width, height = term.getSize()
    local ok = kernel.desktop_icons:arrange(width, height, kernel.settings:get("desktop_icon_spacing"))
    kernel.redraw:mark("desktop_arrange")
    return ok
  end

  function api.resetDesktopIcons()
    local ok = kernel.desktop_icons:reset()
    arrange_desktop_if_needed()
    kernel.redraw:mark("desktop_reset")
    return ok
  end

  function api.listNotifications()
    return kernel.notifications:list_history()
  end

  function api.getRedrawStats()
    return kernel.redraw:stats()
  end

  function api.getPerformanceStats()
    return kernel.performance:stats()
  end

  function api.listMonitors()
    return kernel.monitors:list()
  end

  function api.listPeripherals(kind)
    return kernel.peripherals:list(kind)
  end

  function api.listPrinters()
    return kernel.printers:list()
  end

  function api.refreshPrinters()
    return kernel.printers:scan()
  end

  function api.getPrinterStatus()
    return kernel.printers:status()
  end

  function api.setDefaultPrinter(printer_id)
    local ok, err = kernel.printers:set_default(printer_id)
    kernel.redraw:mark("printer")
    return ok, err
  end

  function api.printText(text, title, printer_id)
    local ok, err = kernel.printers:print_text(text, title, printer_id)
    kernel.redraw:mark("printer")
    return ok, err
  end

  function api.printFile(path, printer_id)
    local ok, err = kernel.printers:print_file(path, printer_id)
    kernel.redraw:mark("printer")
    return ok, err
  end

  function api.listSpeakers()
    return kernel.sounds:list()
  end

  function api.refreshPeripherals()
    kernel.peripherals:refresh()
    kernel.monitors:refresh()
    kernel.sounds:scan()
    kernel.printers:scan()
    return kernel.peripherals:list()
  end

  function api.getPeripheralSummary()
    return kernel.peripherals:summary()
  end

  function api.refreshMonitors()
    return kernel.monitors:refresh()
  end

  function api.assignMonitor(display_id, role)
    return kernel.monitors:assign(display_id, role)
  end

  function api.nextMonitorRole(display_id)
    return kernel.monitors:next_role(display_id)
  end

  function api.getMonitorLayout()
    return kernel.monitors:layout()
  end

  function api.getSettings()
    return kernel.settings:all()
  end

  function api.getSetting(key)
    return kernel.settings:get(key)
  end

  function api.setSetting(key, value)
    kernel.settings:set(key, value)
    kernel.redraw:mark("settings")
  end

  function api.listScreensavers()
    return kernel.screensavers:list()
  end

  function api.getScreensaver()
    return kernel.screensavers:current()
  end

  function api.setScreensaver(id)
    local ok, err = kernel.screensavers:set(id)
    kernel.redraw:mark("screensaver")
    return ok, err
  end

  function api.toggleScreensaver()
    local value = kernel.screensavers:toggle()
    kernel.redraw:mark("screensaver")
    return value
  end

  function api.previewScreensaver()
    if kernel.screensavers then
      kernel.screensavers:draw("Vorschau")
      kernel.redraw:mark("screensaver_preview")
      return true
    end
    return false
  end

  function api.lock()
    return kernel:request_lock()
  end

  function api.openKeyboard(title, initial)
    if kernel.keyboard and kernel.keyboard.input then
      return kernel.keyboard:input(title, initial)
    end
    return false, initial
  end

  function api.sendNetwork(target, payload)
    return kernel.network:send(target, "direct_message", payload)
  end

  function api.getNetworkStatus()
    return kernel.network:status()
  end

  function api.startNetwork(side)
    local ok, err = kernel.network:start(side)
    kernel.redraw:mark("network_start")
    return ok, err
  end

  function api.stopNetwork()
    kernel.network:stop()
    kernel.redraw:mark("network_stop")
  end

  function api.discoverNetwork()
    return kernel.network:discover()
  end

  function api.pingContact(contact_id)
    return kernel.network:ping(tonumber(contact_id))
  end

  function api.listContacts()
    return kernel.contacts:list()
  end

  function api.searchContacts(query)
    return kernel.contacts:search(query)
  end

  function api.getContact(contact_id)
    return kernel.contacts:get(contact_id)
  end

  function api.createContact(profile)
    local contact, err = kernel.contacts:create(profile)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("contact_create")
    return contact, err
  end

  function api.updateContact(contact_id, profile)
    local contact, err = kernel.contacts:save_contact(contact_id, profile)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("contact_update")
    return contact, err
  end

  function api.deleteContact(contact_id)
    local ok, err = kernel.contacts:delete(contact_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("contact_delete")
    return ok, err
  end

  function api.listContactTags()
    return kernel.contacts:tags()
  end

  function api.getShadowNetSummary()
    return kernel.shadownet and kernel.shadownet:summary() or {}
  end

  function api.getShadowNetModels()
    return kernel.shadownet and kernel.shadownet:models() or {}
  end

  function api.listShadowNetProfiles()
    return kernel.shadownet and kernel.shadownet:list("profiles") or {}
  end

  function api.listShadowNetCompanies()
    return kernel.shadownet and kernel.shadownet:list("companies") or {}
  end

  function api.getShadowNetCompany(company_id)
    return kernel.shadownet and kernel.shadownet:get("companies", company_id) or nil
  end

  function api.listShadowNetFactions()
    return kernel.shadownet and kernel.shadownet:list("factions") or {}
  end

  function api.getShadowNetFaction(faction_id)
    return kernel.shadownet and kernel.shadownet:get("factions", faction_id) or nil
  end

  function api.listShadowNetMessages()
    return kernel.shadownet and kernel.shadownet:list("messages") or {}
  end

  function api.getShadowNetMessage(message_id)
    return kernel.shadownet and kernel.shadownet:get("messages", message_id) or nil
  end

  function api.getShadowNetPermissions()
    return kernel.shadownet and kernel.shadownet:permissions() or {}
  end

  function api.getShadowNetCompanyRoles()
    local models = api.getShadowNetModels()
    return models.company_roles or {}
  end

  function api.getShadowNetFactionRanks()
    local models = api.getShadowNetModels()
    return models.faction_ranks or {}
  end

  local function save_shadownet(kind, payload)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local item, err = kernel.shadownet:upsert(kind, payload)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_" .. tostring(kind))
    return item, err
  end

  function api.saveShadowNetProfile(profile)
    return save_shadownet("profiles", profile)
  end

  function api.saveShadowNetCompany(company)
    return save_shadownet("companies", company)
  end

  function api.saveShadowNetFaction(faction)
    return save_shadownet("factions", faction)
  end

  function api.saveShadowNetMessage(message)
    return save_shadownet("messages", message)
  end

  function api.deleteShadowNetMessage(message_id)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local ok, err = kernel.shadownet:delete("messages", message_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_messages")
    return ok, err
  end

  function api.deleteShadowNetCompany(company_id)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local ok, err = kernel.shadownet:delete("companies", company_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_companies")
    return ok, err
  end

  function api.deleteShadowNetFaction(faction_id)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local ok, err = kernel.shadownet:delete("factions", faction_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_factions")
    return ok, err
  end

  function api.sendDirectMessage(contact_id, text)
    local ok, err = kernel.network:send_direct(tonumber(contact_id), text)
    kernel.redraw:mark("chat_send")
    return ok, err
  end

  function api.sendGroupMessage(room, text)
    local ok, err = kernel.network:send_group(room, text)
    kernel.redraw:mark("chat_send")
    return ok, err
  end

  function api.getDirectChatHistory(contact_id)
    return kernel.chat_history:list_direct(contact_id)
  end

  function api.getGroupChatHistory(room)
    return kernel.chat_history:list_group(room)
  end

  function api.getAllChatHistory()
    return kernel.chat_history:all()
  end

  function api.listInstalledApps()
    return kernel.app_manager:list(true)
  end

  function api.searchApps(query, category, include_disabled)
    return kernel.app_manager:search(query, category, include_disabled ~= false)
  end

  function api.listAppCategories()
    return kernel.app_manager:categories()
  end

  function api.getAppMetadata(app_id)
    return kernel.app_manager:get(app_id)
  end

  function api.enableApp(app_id)
    local ok, err = kernel.app_manager:enable(app_id)
    if ok then
      arrange_desktop_if_needed()
    end
    kernel.redraw:mark("app_state")
    return ok, err
  end

  function api.disableApp(app_id)
    local ok, err = kernel.app_manager:disable(app_id)
    if ok then
      kernel.desktop_icons:remove(app_id)
      arrange_desktop_if_needed()
    end
    kernel.redraw:mark("app_state")
    return ok, err
  end

  function api.hasPermission(app_id, permission)
    return kernel.app_manager:has_permission(app_id, permission)
  end

  function api.listKnownPermissions()
    return kernel.permissions:list_known()
  end

  function api.listStorePackages()
    return kernel.package_manager:list_store()
  end

  function api.listInstalledPackages()
    return kernel.package_manager:list_installed()
  end

  function api.installPackage(package_id)
    safe_snapshot("package_install_" .. tostring(package_id))
    local ok, err = kernel.package_manager:install(package_id)
    kernel.redraw:mark("package_install")
    if ok then
      api.notify("Package installiert: " .. tostring(package_id))
    end
    return ok, err
  end

  function api.removePackage(package_id)
    safe_snapshot("package_remove_" .. tostring(package_id))
    local ok, err = kernel.package_manager:remove(package_id)
    kernel.redraw:mark("package_remove")
    if ok then
      api.notify("Package entfernt: " .. tostring(package_id))
    end
    return ok, err
  end

  function api.listPlugins()
    return kernel.plugins:list()
  end

  function api.enablePlugin(plugin_id)
    safe_snapshot("plugin_enable_" .. tostring(plugin_id))
    local ok, err = kernel.plugins:enable(plugin_id)
    kernel.redraw:mark("plugin_enable")
    return ok, err
  end

  function api.disablePlugin(plugin_id)
    safe_snapshot("plugin_disable_" .. tostring(plugin_id))
    local ok, err = kernel.plugins:disable(plugin_id)
    kernel.redraw:mark("plugin_disable")
    return ok, err
  end

  function api.listPluginCommands()
    return kernel.plugins:list_commands()
  end

  function api.listPluginWidgets()
    return kernel.plugins:list_widgets()
  end

  function api.createBackup(reason)
    return kernel.backups:create("backup", reason or "manuell")
  end

  function api.createSnapshot(reason)
    return safe_snapshot(reason or "manuell")
  end

  function api.listBackups()
    return kernel.backups:list()
  end

  function api.restoreBackup(path)
    return kernel.backups:restore(path)
  end

  function api.deleteBackup(path)
    return kernel.backups:delete(path)
  end

  function api.listCrashReports()
    return kernel.crashes:list()
  end

  function api.createCrashReport(context)
    return kernel.crashes:create(context)
  end

  function api.deleteCrashReport(path)
    return kernel.crashes:delete(path)
  end

  function api.enterSafeMode(reason)
    return kernel.recovery:enter_safe_mode(reason)
  end

  function api.exitSafeMode()
    return kernel.recovery:exit_safe_mode()
  end

  function api.isSafeMode()
    return kernel.safe_mode == true or kernel.recovery:is_safe_mode()
  end

  function api.listRecoveryOptions()
    return kernel.recovery:options()
  end

  function api.resetSettingsForRecovery()
    return kernel.recovery:reset_settings()
  end

  function api.getDeveloperStatus()
    return kernel.developer:status()
  end

  function api.listRecentEvents()
    return kernel.developer:list_events()
  end

  function api.isDeveloperMode()
    return kernel.developer and kernel.developer.enabled and kernel.developer:enabled() or false
  end

  function api.getDeveloperOverview()
    if kernel.developer and kernel.developer.overview and kernel.developer:enabled() then
      return kernel.developer:overview()
    end
    return {}
  end

  function api.listDeveloperLogs(query)
    if kernel.developer and kernel.developer.list_logs and kernel.developer:enabled() then
      return kernel.developer:list_logs(query)
    end
    return {}
  end

  function api.readDeveloperLog(path)
    if kernel.developer and kernel.developer.read_log and kernel.developer:enabled() then
      return kernel.developer:read_log(path)
    end
    return nil, "Entwicklermodus ist deaktiviert."
  end

  function api.deleteDeveloperLog(path)
    if kernel.developer and kernel.developer.delete_log and kernel.developer:enabled() then
      return kernel.developer:delete_log(path)
    end
    return false, "Entwicklermodus ist deaktiviert."
  end

  function api.listDeveloperCrashReports()
    if kernel.developer and kernel.developer.list_crash_reports and kernel.developer:enabled() then
      return kernel.developer:list_crash_reports()
    end
    return {}
  end

  function api.readDeveloperCrashReport(path)
    if kernel.developer and kernel.developer.read_crash_report and kernel.developer:enabled() then
      return kernel.developer:read_crash_report(path)
    end
    return nil, "Entwicklermodus ist deaktiviert."
  end

  function api.getDeveloperPerformance()
    if kernel.developer and kernel.developer.performance and kernel.developer:enabled() then
      return kernel.developer:performance()
    end
    return {}
  end

  function api.getDeveloperShadowNetDiagnostics()
    if kernel.developer and kernel.developer.shadownet_diagnostics and kernel.developer:enabled() then
      return kernel.developer:shadownet_diagnostics()
    end
    return { ok = false, issues = {}, summary = {} }
  end

  function api.getDeveloperDatabaseCheck()
    if kernel.developer and kernel.developer.database_check and kernel.developer:enabled() then
      return kernel.developer:database_check()
    end
    return { ok = false, checks = {}, issue_count = 0 }
  end

  function api.openFile(path)
    kernel.bus:broadcast("file:open", {
      path = path,
    })
    api.notify("Datei angefordert: " .. tostring(path))
  end

  function api.invalidateStatistics()
    invalidate_statistics()
    return true
  end

  function api.createFolder(path)
    path = tostring(path or "")
    if path == "" then
      return false, "Ordnername fehlt."
    end
    local full_path = kernel:path(path)
    if fs.exists(full_path) then
      return false, "Pfad existiert bereits."
    end
    local ok, err = pcall(fs.makeDir, full_path)
    if not ok then
      return false, tostring(err)
    end
    invalidate_statistics()
    kernel.redraw:mark("files")
    return true
  end

  function api.renamePath(source, target)
    source = tostring(source or "")
    target = tostring(target or "")
    if source == "" or target == "" then
      return false, "Pfad fehlt."
    end
    local full_source = kernel:path(source)
    local full_target = kernel:path(target)
    if not fs.exists(full_source) then
      return false, "Quelle nicht gefunden."
    end
    if fs.exists(full_target) then
      return false, "Ziel existiert bereits."
    end
    local ok, err = pcall(fs.move, full_source, full_target)
    if not ok then
      return false, tostring(err)
    end
    invalidate_statistics()
    kernel.redraw:mark("files")
    return true
  end

  function api.launchApp(app_id)
    return kernel:launch_app(app_id)
  end

  function api.listApps()
    return kernel:list_apps()
  end

  function api.getMinecraftDate(day)
    if day ~= nil then
      local date = kernel.minecraft_date:date_for_day(day)
      date.text = kernel.minecraft_date:format(day)
      return date
    end
    local date = kernel.minecraft_date:current()
    date.text = kernel.minecraft_date:format()
    return date
  end

  function api.setMinecraftDay(day)
    local value = kernel.minecraft_date:set_day(day)
    kernel.redraw:mark("minecraft_date")
    return value
  end

  function api.listProcesses()
    return kernel.process_manager:list()
  end

  function api.getRoot()
    return kernel.root
  end

  function api.path(path)
    return kernel:path(path)
  end

  function api.shutdown()
    kernel:request_shutdown()
  end

  function api.reboot()
    kernel:request_reboot()
  end

  function api.exitShadowOS()
    kernel:request_exit_shell()
  end

  function api.moveToTrash(path)
    local ok, err = kernel.trash:move(path)
    if ok then
      invalidate_statistics()
    end
    kernel.redraw:mark("trash")
    return ok, err
  end

  function api.listTrash()
    return kernel.trash:list()
  end

  function api.restoreTrash(path)
    local ok, err = kernel.trash:restore(path)
    if ok then
      invalidate_statistics()
    end
    kernel.redraw:mark("trash")
    return ok, err
  end

  function api.emptyTrash()
    local ok, err = kernel.trash:empty()
    if ok then
      invalidate_statistics()
    end
    kernel.redraw:mark("trash")
    return ok, err
  end

  return api
end

return shadow_api
]],
  },
  {
    path = "apps/terminal.lua",
    content = [[
local terminal = {}

local function display_path(path)
  if not path or path == "" then
    return "/"
  end
  return "/" .. path
end

local function normalize_path(cwd, input)
  input = input or ""
  if input == "" then
    return cwd or ""
  end
  if string.sub(input, 1, 1) == "/" then
    input = string.sub(input, 2)
    return fs.combine("", input)
  end
  return fs.combine(cwd or "", input)
end

local function split_words(line)
  local result = {}
  for word in string.gmatch(line or "", "%S+") do
    table.insert(result, word)
  end
  return result
end

function terminal.create(api)
  local self = {
    cwd = "",
    input = "",
    lines = {
      "ShadowOS Terminal",
      "Tippe 'help' fuer Befehle.",
    },
  }

  function self:add(line)
    table.insert(self.lines, tostring(line or ""))
    if #self.lines > 100 then
      table.remove(self.lines, 1)
    end
  end

  function self:run_command(line)
    self:add("> " .. line)
    local args = split_words(line)
    local command = args[1]

    if not command then
      return
    end

    if command == "help" then
      self:add("help clear pwd cd ls cat apps open settings files chat")
      self:add("network contacts ping dm packages install remove")
      self:add("plugins backup backups crashes safe recovery dev perf monitors monitor")
      self:add("sysinfo whoami hostname theme lang mcday paint printer appmanager")
      self:add("log exit reboot shutdown")
    elseif command == "clear" then
      self.lines = {}
    elseif command == "pwd" then
      self:add(display_path(self.cwd))
    elseif command == "cd" then
      local target = normalize_path(self.cwd, args[2] or "")
      if fs.exists(target) and fs.isDir(target) then
        self.cwd = target
      else
        self:add("Ordner nicht gefunden.")
      end
    elseif command == "ls" then
      local target = normalize_path(self.cwd, args[2] or "")
      if fs.exists(target) and fs.isDir(target) then
        local items = fs.list(target)
        table.sort(items)
        if #items == 0 then
          self:add("(leer)")
        end
        for _, item in ipairs(items) do
          local path = fs.combine(target, item)
          if fs.isDir(path) then
            self:add(item .. "/")
          else
            self:add(item)
          end
        end
      else
        self:add("Ordner nicht gefunden.")
      end
    elseif command == "cat" then
      local target = normalize_path(self.cwd, args[2] or "")
      if fs.exists(target) and not fs.isDir(target) then
        local handle = fs.open(target, "r")
        if handle then
          local content = handle.readAll() or ""
          handle.close()
          for text in string.gmatch(content .. "\n", "([^\n]*)\n") do
            self:add(text)
          end
        end
      else
        self:add("Datei nicht gefunden.")
      end
    elseif command == "apps" then
      for _, app in ipairs(api.listInstalledApps()) do
        local state = app.active and "aktiv" or "inaktiv"
        self:add(app.id .. " - " .. app.name .. " [" .. state .. "]")
      end
    elseif command == "open" then
      if args[2] then
        api.launchApp(args[2])
      else
        self:add("Nutzung: open <app-id>")
      end
    elseif command == "settings" then
      api.launchApp("settings")
    elseif command == "files" then
      api.launchApp("files")
    elseif command == "chat" then
      api.launchApp("chat")
    elseif command == "notes" then
      api.launchApp("notes")
    elseif command == "calc" then
      api.launchApp("calculator")
    elseif command == "games" then
      api.launchApp("games")
    elseif command == "paint" then
      api.launchApp("paint")
    elseif command == "printer" then
      api.launchApp("printer")
    elseif command == "appmanager" or command == "app-manager" then
      api.launchApp("appmanager")
    elseif command == "network" then
      local action = args[2] or "status"
      if action == "start" then
        local ok, err = api.startNetwork()
        self:add(ok and "Netzwerk gestartet." or tostring(err))
      elseif action == "stop" then
        api.stopNetwork()
        self:add("Netzwerk gestoppt.")
      elseif action == "discover" then
        local ok, err = api.discoverNetwork()
        self:add(ok and "Discovery gesendet." or tostring(err))
      else
        local status = api.getNetworkStatus()
        self:add(status.active and ("online " .. tostring(status.modem_side)) or ("offline " .. tostring(status.last_error or "")))
      end
    elseif command == "contacts" then
      local contacts = api.listContacts()
      if #contacts == 0 then
        self:add("Keine Kontakte.")
      end
      for _, contact in ipairs(contacts) do
        self:add(tostring(contact.id) .. " " .. tostring(contact.nickname) .. " " .. tostring(contact.status))
      end
    elseif command == "ping" then
      if args[2] then
        local ok, err = api.pingContact(args[2])
        self:add(ok and "Ping gesendet." or tostring(err))
      else
        self:add("Nutzung: ping <computer-id>")
      end
    elseif command == "dm" then
      if args[2] and args[3] then
        local body = string.sub(line, #command + #args[2] + 3)
        local ok, err = api.sendDirectMessage(args[2], body)
        self:add(ok and "Direktnachricht gesendet." or ("Lokal gespeichert: " .. tostring(err)))
      else
        self:add("Nutzung: dm <id> <text>")
      end
    elseif command == "packages" then
      for _, package in ipairs(api.listStorePackages()) do
        local state = package.installed and "installiert" or "verfuegbar"
        self:add(package.id .. " - " .. package.name .. " [" .. state .. "]")
      end
    elseif command == "install" then
      if args[2] then
        local ok, err = api.installPackage(args[2])
        self:add(ok and ("Installiert: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: install <package-id>")
      end
    elseif command == "remove" then
      if args[2] then
        local ok, err = api.removePackage(args[2])
        self:add(ok and ("Entfernt: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: remove <package-id>")
      end
    elseif command == "enable" then
      if args[2] then
        local ok, err = api.enableApp(args[2])
        self:add(ok and ("App aktiviert: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: enable <app-id>")
      end
    elseif command == "disable" then
      if args[2] then
        local ok, err = api.disableApp(args[2])
        self:add(ok and ("App deaktiviert: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: disable <app-id>")
      end
    elseif command == "plugins" then
      for _, plugin in ipairs(api.listPlugins()) do
        local state = plugin.active and "aktiv" or "inaktiv"
        self:add(plugin.id .. " - " .. plugin.name .. " [" .. state .. "]")
      end
    elseif command == "backup" then
      local path = api.createBackup(args[2] or "terminal")
      self:add(path and ("Backup erstellt: " .. path) or "Backup fehlgeschlagen.")
    elseif command == "backups" then
      for _, backup in ipairs(api.listBackups()) do
        self:add(backup.name)
      end
    elseif command == "crashes" then
      for _, crash in ipairs(api.listCrashReports()) do
        self:add(crash.name)
      end
    elseif command == "safe" then
      if args[2] == "on" then
        api.enterSafeMode("terminal")
        self:add("Safe Mode fuer naechsten Start aktiviert.")
      elseif args[2] == "off" then
        api.exitSafeMode()
        self:add("Safe Mode deaktiviert.")
      else
        self:add("Safe Mode: " .. tostring(api.isSafeMode()))
      end
    elseif command == "recovery" then
      for _, option in ipairs(api.listRecoveryOptions()) do
        self:add(option)
      end
    elseif command == "dev" then
      local status = api.getDeveloperStatus()
      self:add("Dev Mode: " .. tostring(status.enabled) .. " Redraws: " .. tostring(status.redraw.draw_count))
    elseif command == "sysinfo" then
      local info = api.getSystemInfo()
      local net = info.network or {}
      self:add("ShadowOS: " .. tostring(info.version) .. " Kanal: " .. tostring(info.update_channel))
      self:add("ID: " .. tostring(info.computer_id or "?") .. " Host: " .. tostring(info.hostname or ""))
      self:add("Uptime: " .. string.format("%.1fs", info.uptime or 0))
      self:add("Speicher frei/gesamt: " .. tostring(info.free_space) .. "/" .. tostring(info.capacity))
      self:add("Prozesse: " .. tostring(#info.processes) .. " Fenster: " .. tostring(#info.windows))
      self:add("Netzwerk: " .. (net.active and "online" or "offline") .. " Rednet: " .. tostring(info.rednet))
      self:add("Speaker: " .. tostring(info.speaker_found) .. " Monitor: " .. tostring(info.monitor_found))
      self:add("Sprache: " .. tostring(info.language) .. " UI: " .. tostring(info.ui_scale))
      self:add("MC-Datum: " .. tostring(info.minecraft_date_text) .. " Drucker: " .. tostring(info.printer_found))
    elseif command == "perf" then
      local stats = api.getPerformanceStats()
      self:add("Events: " .. tostring(stats.event_count) .. " Draws: " .. tostring(stats.draw_count))
      self:add("Letzter Draw: " .. string.format("%.4f", stats.last_draw_duration))
      self:add("Grund: " .. tostring(stats.last_draw_reason))
    elseif command == "monitors" then
      for _, display in ipairs(api.listMonitors()) do
        local size = ""
        if display.width and display.height then
          size = " " .. tostring(display.width) .. "x" .. tostring(display.height)
        end
        self:add(display.id .. " " .. display.kind .. " " .. display.role .. size)
      end
    elseif command == "monitor" then
      if args[2] and args[3] then
        local ok, err = api.assignMonitor(args[2], args[3])
        self:add(ok and "Monitor-Rolle gespeichert." or tostring(err))
      else
        self:add("Nutzung: monitor <display-id> <rolle>")
      end
    elseif command == "whoami" then
      self:add(tostring(api.getSetting("username")))
    elseif command == "hostname" then
      self:add(tostring(api.getSetting("hostname")))
    elseif command == "theme" then
      if args[2] then
        local ok, err = api.setTheme(args[2])
        self:add(ok and ("Theme gesetzt: " .. args[2]) or tostring(err))
      else
        self:add(tostring(api.getThemeId()))
      end
    elseif command == "lang" then
      if args[2] then
        local ok, err = api.setLanguage(args[2])
        self:add(ok and ("Sprache gesetzt: " .. args[2]) or tostring(err))
      else
        self:add("Sprache: " .. tostring(api.getLanguage()))
        for _, language in ipairs(api.listLanguages()) do
          self:add(language.id .. " - " .. language.name)
        end
      end
    elseif command == "mcday" then
      if args[2] then
        local value = api.setMinecraftDay(tonumber(args[2]) or 0)
        local date = api.getMinecraftDate()
        self:add("MC-Tag: " .. tostring(value) .. " -> " .. tostring(date.text))
      else
        local date = api.getMinecraftDate()
        self:add("MC-Tag: " .. tostring(date.day_index) .. " -> " .. tostring(date.text))
      end
    elseif command == "log" then
      local msg = string.sub(line, 5)
      api.log(msg)
      self:add("Log geschrieben.")
    elseif command == "reboot" then
      api.reboot()
    elseif command == "shutdown" then
      api.shutdown()
    elseif command == "exit" then
      api.exitShadowOS()
    else
      self:add("Unbekannter Befehl: " .. command)
    end
  end

  function self:render(rect)
    local theme = api.getTheme()
    local start = math.max(1, #self.lines - rect.h + 2)
    local y = rect.y
    for index = start, #self.lines do
      term.setCursorPos(rect.x, y)
      term.setTextColor(theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(self.lines[index], 1, rect.w))
      y = y + 1
      if y >= rect.y + rect.h then
        break
      end
    end

    local prompt = display_path(self.cwd) .. "> " .. self.input
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(prompt, 1, rect.w))
    term.setCursorBlink(true)
    term.setCursorPos(math.min(rect.x + #prompt, rect.x + rect.w - 1), rect.y + rect.h - 1)
  end

  function self:handle_event(event, rect)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    end

    if event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        local line = self.input
        self.input = ""
        self:run_command(line)
        return true
      end
    elseif event[1] == "mouse_click" and rect and event[4] == rect.y + rect.h - 1 and api.openKeyboard then
      local ok, value = api.openKeyboard("Terminal", self.input)
      if ok then
        self.input = ""
        self:run_command(value or "")
      end
      return true
    end

    return false
  end

  return self
end

return terminal
]],
  },
  {
    path = "apps/file_manager.lua",
    content = [[
local file_manager = {}

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

local function normalize(path)
  path = tostring(path or "")
  if string.sub(path, 1, 1) == "/" then
    path = string.sub(path, 2)
  end
  if path == "." then
    return ""
  end
  return fs.combine("", path)
end

local function display_path(path)
  path = normalize(path)
  if path == "" then
    return "/"
  end
  return "/" .. path
end

local function parent(path)
  path = normalize(path)
  if path == "" then
    return ""
  end
  local dir = fs.getDir(path)
  if dir == "." then
    return ""
  end
  return dir
end

local function format_bytes(value)
  value = tonumber(value)
  if not value then
    return "-"
  end
  local units = { "B", "KB", "MB", "GB" }
  local index = 1
  while value >= 1024 and index < #units do
    value = value / 1024
    index = index + 1
  end
  if index == 1 then
    return tostring(math.floor(value)) .. " " .. units[index]
  end
  return string.format("%.1f %s", value, units[index])
end

local function extension_type(name, is_dir)
  if is_dir then
    return "Ordner"
  end
  local ext = string.match(string.lower(tostring(name or "")), "%.([%w_%-]+)$")
  if ext == "lua" then
    return "Lua"
  elseif ext == "cfg" then
    return "Config"
  elseif ext == "txt" or ext == "md" then
    return "Text"
  elseif ext == "nfp" then
    return "Bild"
  elseif ext == "log" then
    return "Log"
  elseif ext == "json" then
    return "JSON"
  elseif ext and ext ~= "" then
    return string.upper(ext)
  end
  return "Datei"
end

local function safe_size(path, is_dir)
  if is_dir then
    return nil
  end
  local ok, size = pcall(fs.getSize, path)
  if ok and type(size) == "number" then
    return size
  end
  return nil
end

local function clean_name(name)
  name = trim(name)
  name = string.gsub(name, "[/\\:]", "_")
  name = string.gsub(name, "^%.+$", "")
  return trim(name)
end

local function pad(text, width)
  text = tostring(text or "")
  if #text > width then
    return string.sub(text, 1, math.max(0, width - 1)) .. ">"
  end
  return text .. string.rep(" ", math.max(0, width - #text))
end

function file_manager.create(api)
  local self = {
    path = "",
    view = "files",
    selected = 1,
    scroll = 0,
    confirm_delete = nil,
    confirm_empty = false,
    message = "Enter oeffnet, N Ordner, R umbenennen, D loescht.",
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  function self:storage_line()
    local ok, storage = pcall(api.getStorageInfo)
    storage = ok and storage or {}
    local usage = tostring(storage.percent_text or "unbekannt")
    local free = tostring(storage.free_text or "unbekannt")
    return "Speicher: " .. usage .. " belegt, " .. free .. " frei"
  end

  local function real_path(path)
    if api.path then
      return api.path(normalize(path))
    end
    return normalize(path)
  end

  function self:file_item(name, path, physical_path)
    physical_path = physical_path or real_path(path)
    local is_dir = fs.isDir(physical_path)
    return {
      name = name,
      path = path,
      dir = is_dir,
      type = extension_type(name, is_dir),
      size = safe_size(physical_path, is_dir),
    }
  end

  function self:list_files()
    local items = {}
    local path = normalize(self.path)
    if path ~= "" then
      table.insert(items, {
        name = "..",
        path = parent(path),
        dir = true,
        parent = true,
        type = "Zurueck",
        size = nil,
      })
    end

    local physical_path = real_path(path)
    if fs.exists(physical_path) and fs.isDir(physical_path) then
      local names = fs.list(physical_path)
      table.sort(names, function(a, b)
        local ap = fs.combine(physical_path, a)
        local bp = fs.combine(physical_path, b)
        local ad = fs.isDir(ap)
        local bd = fs.isDir(bp)
        if ad ~= bd then
          return ad
        end
        return string.lower(a) < string.lower(b)
      end)
      for _, name in ipairs(names) do
        local child_path = fs.combine(path, name)
        local child_physical_path = fs.combine(physical_path, name)
        table.insert(items, self:file_item(name, child_path, child_physical_path))
      end
    end
    return items
  end

  function self:list_items()
    if self.view == "trash" then
      local items = api.listTrash()
      for _, item in ipairs(items) do
        item.dir = false
        item.path = item.trash_path
        item.type = "Papierkorb"
        item.size = safe_size(item.trash_path, false)
      end
      return items
    end
    return self:list_files()
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:list_items() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:list_items()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
    local visible = self:visible_rows(rect)
    if count > 0 then
      if self.selected < self.scroll + 1 then
        self.scroll = self.selected - 1
      elseif self.selected > self.scroll + visible then
        self.scroll = self.selected - visible
      end
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
  end

  function self:scroll_by(delta, rect)
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local items = self:list_items()
    if #items > 0 then
      local first = self.scroll + 1
      local last = math.min(#items, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:selected_item()
    self:clamp()
    return self:list_items()[self.selected]
  end

  function self:open_selected()
    local item = self:selected_item()
    if not item then
      self.message = "Kein Eintrag ausgewaehlt."
      return true
    end
    self.confirm_delete = nil
    if self.view == "trash" then
      self.message = "R stellt wieder her, E leert Papierkorb."
      return true
    end
    if item.dir then
      self.path = normalize(item.path)
      self.selected = 1
      self.scroll = 0
      self.message = item.parent and "Zurueck: " .. display_path(self.path) or ("Ordner geoeffnet: " .. display_path(self.path))
    else
      self.message = "Datei geoeffnet: " .. tostring(item.name)
      api.openFile(item.path)
    end
    return true
  end

  function self:create_folder()
    if self.view ~= "files" then
      self.message = "Ordner nur in Dateien erstellbar."
      return true
    end
    local ok, value = api.openKeyboard("Neuer Ordner", "Neuer Ordner")
    if not ok then
      self.message = "Ordner-Erstellung abgebrochen."
      return true
    end
    local name = clean_name(value)
    if name == "" then
      self.message = "Ordnername fehlt."
      return true
    end
    local target = fs.combine(normalize(self.path), name)
    local created, err = api.createFolder(target)
    if created then
      self.message = "Ordner erstellt: " .. name
      self.selected = 1
      self.scroll = 0
    else
      self.message = tostring(err or "Ordner konnte nicht erstellt werden.")
    end
    return true
  end

  function self:rename_selected()
    local item = self:selected_item()
    if not item or self.view ~= "files" or item.parent then
      self.message = "Dieser Eintrag kann nicht umbenannt werden."
      return true
    end
    local ok, value = api.openKeyboard("Umbenennen", item.name)
    if not ok then
      self.message = "Umbenennen abgebrochen."
      return true
    end
    local name = clean_name(value)
    if name == "" then
      self.message = "Neuer Name fehlt."
      return true
    end
    local target = fs.combine(parent(item.path), name)
    local renamed, err = api.renamePath(item.path, target)
    if renamed then
      self.message = "Umbenannt: " .. name
      self.confirm_delete = nil
      self:clamp()
    else
      self.message = tostring(err or "Umbenennen fehlgeschlagen.")
    end
    return true
  end

  function self:delete_selected()
    local item = self:selected_item()
    if not item or self.view ~= "files" then
      return false
    end
    if item.parent then
      self.message = "Zurueck-Eintrag kann nicht geloescht werden."
      return true
    end
    if item.dir then
      self.message = "Ordnerloeschen ist noch gesperrt."
      return true
    end
    if self.confirm_delete ~= item.path then
      self.confirm_delete = item.path
      self.message = "Zum Loeschen D erneut druecken: " .. tostring(item.name)
      return true
    end
    local ok, err = api.moveToTrash(item.path)
    self.confirm_delete = nil
    self.message = ok and ("In Papierkorb: " .. item.name) or tostring(err)
    self:clamp()
    return true
  end

  function self:restore_selected()
    local item = self:selected_item()
    if not item or self.view ~= "trash" then
      return false
    end
    local ok, err = api.restoreTrash(item.trash_path)
    self.message = ok and ("Wiederhergestellt: " .. item.name) or tostring(err)
    self:clamp()
    return true
  end

  function self:empty_trash()
    if self.view ~= "trash" then
      return false
    end
    if not self.confirm_empty then
      self.confirm_empty = true
      self.message = "Zum endgueltigen Leeren erneut E druecken."
      return true
    end
    local ok, err = api.emptyTrash()
    self.confirm_empty = false
    self.message = ok and "Papierkorb geleert." or tostring(err)
    return true
  end

  function self:toggle_trash()
    self.view = self.view == "trash" and "files" or "trash"
    self.selected = 1
    self.scroll = 0
    self.confirm_empty = false
    self.confirm_delete = nil
    self.message = self.view == "trash" and "Papierkorb: R Restore, E Leeren." or "Dateien: Enter, N, R, D, T."
    return true
  end

  function self:go_parent()
    if self.view ~= "files" then
      return self:toggle_trash()
    end
    self.path = parent(self.path)
    self.selected = 1
    self.scroll = 0
    self.message = "Pfad: " .. display_path(self.path)
    return true
  end

  function self:paint_line(rect, y, text, color, theme)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(theme.window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:row_text(item, selected, width)
    local marker = selected and ">" or " "
    local icon = item.parent and "<" or (item.dir and "D" or "F")
    local label = item.name or fs.getName(item.path or "")
    if self.view == "trash" then
      icon = "T"
      label = tostring(item.name) .. " -> /" .. tostring(item.original_path)
    end
    local size_text = item.dir and "-" or format_bytes(item.size)
    if width >= 48 then
      local name_width = math.max(10, width - 24)
      return marker .. "[" .. icon .. "] " .. pad(label, name_width) .. " " .. pad(item.type or "", 9) .. " " .. pad(size_text, 8)
    elseif width >= 30 then
      local name_width = math.max(8, width - 13)
      return marker .. "[" .. icon .. "] " .. pad(label, name_width) .. " " .. size_text
    end
    return marker .. "[" .. icon .. "] " .. label
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:clamp(rect)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", theme.text, theme)
    end

    local title = self.view == "trash" and t("files.trash", "Papierkorb") or (t("files.path", "Pfad") .. ": " .. display_path(self.path))
    self:paint_line(rect, rect.y, title, theme.accent, theme)
    self:paint_line(rect, rect.y + 1, self:storage_line(), theme.muted, theme)

    local header = rect.w >= 48 and "    Name" .. string.rep(" ", math.max(1, rect.w - 31)) .. "Typ       Groesse" or "    Name / Groesse"
    self:paint_line(rect, rect.y + 2, header, theme.muted, theme)

    local items = self:list_items()
    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#items, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local item = items[index]
      local y = rect.y + 2 + row
      if item then
        local color = index == self.selected and theme.accent or (item.dir and theme.warning or theme.text)
        self:paint_line(rect, y, self:row_text(item, index == self.selected, rect.w), color, theme)
      else
        self:paint_line(rect, y, "", theme.text, theme)
      end
    end

    if #items == 0 then
      self:paint_line(rect, rect.y + 3, "(leer)", theme.muted, theme)
    elseif first > 1 or last < #items then
      local counter = tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#items)
      self:paint_line(rect, rect.y, title .. "  " .. counter, theme.accent, theme)
    end

    local footer = "Enter Oeffnen  N Ordner  R Umbenennen  D Loeschen  T Papierkorb"
    if self.view == "trash" then
      footer = "R Restore  E Leeren  T Dateien"
    end
    self:paint_line(rect, rect.y + rect.h - 2, footer, theme.muted, theme)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, theme.muted, theme)
  end

  function self:handle_key(key, rect)
    local count = #self:list_items()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.pageUp then
      self.confirm_delete = nil
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      self.confirm_delete = nil
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      self.confirm_delete = nil
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      self.confirm_delete = nil
      return self:create_folder()
    elseif key == keys.r then
      self.confirm_delete = nil
      if self.view == "trash" then
        return self:restore_selected()
      end
      return self:rename_selected()
    elseif key == keys.d then
      return self:delete_selected()
    elseif key == keys.t then
      return self:toggle_trash()
    elseif key == keys.e then
      return self:empty_trash()
    elseif key == keys.backspace or key == keys.left then
      self.confirm_delete = nil
      return self:go_parent()
    end
    return false
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.view == "trash" then
      if rel <= 10 then
        return self:restore_selected()
      elseif rel <= 20 then
        return self:empty_trash()
      end
      return self:toggle_trash()
    end
    if rel <= 8 then
      return self:open_selected()
    elseif rel <= 18 then
      return self:create_folder()
    elseif rel <= 33 then
      return self:rename_selected()
    elseif rel <= 45 then
      return self:delete_selected()
    end
    return self:toggle_trash()
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      return self:handle_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      self.confirm_delete = nil
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y == rect.y and self.view == "files" then
        return self:go_parent()
      end
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if x >= rect.x + rect.w - 2 then
        if y >= rect.y + math.floor(rect.h / 2) then
          return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
        end
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      end
      local row = y - rect.y - 2
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:list_items()[index] then
          self.selected = index
          self.confirm_delete = nil
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return file_manager
]],
  },
  {
    path = "apps/settings.lua",
    content = [[
local settings_app = {}

local function next_value(current, values)
  for index, value in ipairs(values) do
    if tostring(current) == tostring(value) then
      local next_index = index + 1
      if next_index > #values then
        next_index = 1
      end
      return values[next_index]
    end
  end
  return values[1]
end

local function bool_text(value)
  return tostring(value == true)
end

function settings_app.create(api)
  local self = {
    view = "main",
    scroll = 0,
    message = api.t("settings.help", "Klick auf Eintrag, Pfeile zum Scrollen."),
    confirm_desktop_reset = false,
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  local function scale_label(value)
    return t("settings.scale." .. tostring(value or "normal"), tostring(value or "normal"))
  end

  local function spacing_label(value)
    value = tonumber(value) or 12
    if value <= 8 then
      return "Klein"
    elseif value >= 16 then
      return "Gross"
    end
    return "Normal"
  end

  local function language_label(id)
    for _, language in ipairs(api.listLanguages()) do
      if language.id == id then
        return language.name
      end
    end
    return tostring(id)
  end

  local function screensaver_label(id)
    for _, screensaver in ipairs(api.listScreensavers()) do
      if screensaver.id == id then
        return screensaver.name
      end
    end
    return tostring(id)
  end

  local function screensaver_timeout_label(value)
    value = tonumber(value) or 0
    if value <= 0 then
      return "Nie"
    elseif value <= 60 then
      return "1 Minute"
    elseif value <= 300 then
      return "5 Minuten"
    elseif value <= 600 then
      return "10 Minuten"
    end
    return "30 Minuten"
  end

  function self:set_view(view, message)
    self.view = view
    self.scroll = 0
    self.confirm_desktop_reset = false
    self.message = message or self.message
  end

  function self:main_rows()
    local values = api.getSettings()
    local theme = api.getTheme()
    local current_theme = theme and theme.name or tostring(values.theme)
    local peripherals = api.getPeripheralSummary()
    local speakers = api.listSpeakers()
    local printers = api.listPrinters()
    local mc_date = api.getMinecraftDate()
    local language = api.getLanguage()
    return {
      { id = "language", text = t("settings.language", "Sprache") .. ": " .. language_label(language), clickable = true },
      { id = "ui_scale", text = t("settings.ui_scale", "UI-Skalierung") .. ": " .. scale_label(values.ui_scale), clickable = true },
      { id = "minecraft_day", text = t("settings.minecraft_day", "Minecraft-Tag") .. ": " .. tostring(values.minecraft_day or 0) .. " (+1)", clickable = true },
      { id = "minecraft_date", text = t("settings.minecraft_date", "Minecraft-Datum") .. ": " .. tostring(mc_date.text or ""), clickable = false },
      { id = "username", text = "Benutzer: " .. tostring(values.username) },
      { id = "hostname", text = "Hostname: " .. tostring(values.hostname) },
      { id = "nickname", text = "Nickname: " .. tostring(values.nickname) },
      { id = "theme", text = "Theme: " .. current_theme, clickable = true },
      { id = "wallpaper", text = "Wallpaper: " .. tostring(values.wallpaper or "(kein)"), clickable = true },
      { id = "network", text = "Netzwerk-Autostart: " .. bool_text(values.network_autostart), clickable = true },
      { id = "modem", text = "Modem: " .. tostring(values.modem_side or "") },
      { id = "developer", text = "Entwickler-Modus: " .. bool_text(values.developer_mode), clickable = true },
      { id = "developer_debug", text = "Debug-Informationen anzeigen: " .. bool_text(values.developer_show_debug), clickable = values.developer_mode == true, disabled = values.developer_mode ~= true },
      { id = "developer_perf", text = "Performance-Monitor aktivieren: " .. bool_text(values.developer_performance_monitor ~= false), clickable = values.developer_mode == true, disabled = values.developer_mode ~= true },
      { id = "developer_tools_visible", text = "Developer-Tools-App anzeigen: " .. bool_text(values.developer_tools_visible ~= false), clickable = values.developer_mode == true, disabled = values.developer_mode ~= true },
      { id = "boot_animation", text = "Boot-Animation: " .. bool_text(values.boot_animation), clickable = true },
      { id = "boot_duration", text = "Boot-Dauer: " .. tostring(values.boot_animation_duration or 1) .. "s", clickable = true },
      { id = "boot_preview", text = "Boot-Vorschau anzeigen", clickable = true },
      { id = "shutdown_animation", text = "Shutdown-Animation: " .. bool_text(values.shutdown_animation), clickable = true },
      { id = "boot_sound", text = "Boot-Sound: " .. bool_text(values.boot_sound), clickable = true },
      { id = "shutdown_sound", text = "Shutdown-Sound: " .. bool_text(values.shutdown_sound), clickable = true },
      { id = "sound_volume", text = "Sound-Lautstaerke: " .. tostring(values.system_sound_volume or 1), clickable = true },
      { id = "screensaver_enabled", text = "Bildschirmschoner: " .. bool_text(values.screensaver_enabled ~= false), clickable = true },
      { id = "screensaver", text = "Bildschirmschoner-Auswahl: " .. screensaver_label(api.getScreensaver()), clickable = true },
      { id = "screensaver_timeout", text = "Bildschirmschoner-Timeout: " .. screensaver_timeout_label(values.screensaver_timeout), clickable = true },
      { id = "screensaver_preview", text = "Bildschirmschoner-Vorschau", clickable = true },
      { id = "auto_redraw", text = "Auto-Redraw: " .. tostring(values.auto_redraw_interval or 1) .. "s", clickable = true },
      { id = "taskbar_storage", text = "Taskleisten-Speicheranzeige: " .. bool_text(values.taskbar_storage), clickable = true },
      { id = "update_channel", text = "Update-Kanal: " .. tostring(values.update_channel or "stable"), clickable = true },
      { id = "desktop_settings", text = "Desktop-Einstellungen", clickable = true },
      { id = "safe_mode", text = "Safe Mode: " .. bool_text(api.isSafeMode()), clickable = true },
      { id = "wallpaper_browser", text = t("settings.wallpaper_select", "Wallpaper-Auswahl"), clickable = true },
      { id = "displays", text = t("settings.displays", "Displays") .. ": " .. tostring(#api.listMonitors()), clickable = true },
      { id = "peripherals", text = t("settings.peripherals", "Peripherie") .. ": " .. tostring(peripherals.total) .. " erkannt", clickable = true },
      { id = "printers", text = t("settings.printers", "Drucker") .. ": " .. tostring(#printers), clickable = true },
      { id = "speakers", text = t("settings.speakers", "Speaker") .. ": " .. tostring(#speakers), clickable = true },
    }
  end

  function self:device_rows()
    local rows = {
      { id = "header", text = t("settings.devices", "Geraete") .. " (" .. t("settings.back", "R: zurueck") .. ")" },
    }

    table.insert(rows, { id = "monitors", text = "Monitore:" })
    for _, monitor in ipairs(api.listMonitors()) do
      local size = ""
      if monitor.width and monitor.height then
        size = " " .. tostring(monitor.width) .. "x" .. tostring(monitor.height)
      end
      table.insert(rows, {
        id = "monitor",
        monitor_id = monitor.id,
        text = "M " .. monitor.id .. " -> " .. tostring(monitor.role) .. size,
        clickable = true,
      })
    end

    table.insert(rows, { id = "printers", text = t("settings.printers", "Drucker") .. ":" })
    local printers = api.listPrinters()
    if #printers == 0 then
      table.insert(rows, { id = "empty_printers", text = "(keine Drucker erkannt)" })
    else
      for _, printer in ipairs(printers) do
        local marker = printer.default and "* " or "  "
        table.insert(rows, { id = "printer", printer_id = printer.id, text = marker .. "P " .. printer.id, clickable = true })
      end
    end

    table.insert(rows, { id = "speakers", text = t("settings.speakers", "Speaker") .. ":" })
    local speakers = api.listSpeakers()
    if #speakers == 0 then
      table.insert(rows, { id = "empty_speakers", text = "(kein Speaker erkannt)" })
    else
      for _, speaker in ipairs(speakers) do
        table.insert(rows, { id = "speaker", text = "S " .. speaker.id })
      end
    end

    local others = api.listPeripherals()
    table.insert(rows, { id = "all", text = "Alle Peripherals: " .. tostring(#others) })
    for _, device in ipairs(others) do
      table.insert(rows, {
        id = "device",
        text = tostring(device.id) .. " [" .. tostring(device.type) .. "]",
      })
    end
    return rows
  end

  function self:desktop_rows()
    local values = api.getSettings()
    local rows = {
      { id = "header", text = "Desktop-Einstellungen (" .. t("settings.back", "R: zurueck") .. ")" },
      { id = "desktop_edit", text = "Icons frei verschieben: " .. bool_text(values.desktop_edit_mode == true), clickable = true },
      { id = "desktop_auto", text = "Automatische Sortierung: " .. bool_text(values.desktop_auto_arrange ~= false), clickable = true },
      { id = "desktop_spacing", text = "Icon-Abstand: " .. spacing_label(values.desktop_icon_spacing), clickable = true },
      { id = "desktop_save", text = "Layout speichern", clickable = true },
      { id = "desktop_load", text = "Layout laden", clickable = true },
      { id = "desktop_arrange", text = "Icons jetzt neu anordnen", clickable = true },
      { id = "desktop_reset", text = self.confirm_desktop_reset and "Desktop wirklich zuruecksetzen?" or "Desktop zuruecksetzen", clickable = true },
    }
    table.insert(rows, { id = "desktop_hint", text = "Bearbeitungsmodus: Icon antippen, Ziel antippen oder ziehen." })
    for _, icon in ipairs(api.listDesktopIcons()) do
      table.insert(rows, {
        id = "desktop_icon",
        icon_id = icon.id,
        x = icon.x,
        y = icon.y,
        text = "Icon " .. tostring(icon.label or icon.id) .. " @ " .. tostring(icon.x) .. "," .. tostring(icon.y),
        clickable = true,
      })
    end
    return rows
  end

  function self:wallpaper_rows()
    local rows = {
      { id = "header", text = t("settings.wallpaper_select", "Wallpaper-Auswahl") .. " (" .. t("settings.back", "R: zurueck") .. ", D " .. t("settings.default", "Standard") .. ", C Save)" },
    }
    local current = api.getWallpaper()
    table.insert(rows, { id = "current", text = t("settings.wallpaper_current", "Aktuell") .. ": " .. tostring(current or "") })
    for _, name in ipairs(api.listWallpapers()) do
      local path = "data/wallpapers/" .. name
      local marker = path == current and "* " or "  "
      table.insert(rows, {
        id = "wallpaper",
        path = path,
        text = marker .. name,
        clickable = true,
      })
    end
    if #rows == 2 then
      table.insert(rows, { id = "empty", text = "(keine Wallpaper gefunden)" })
    end
    return rows
  end

  function self:rows()
    if self.view == "devices" then
      return self:device_rows()
    elseif self.view == "wallpapers" then
      return self:wallpaper_rows()
    elseif self.view == "desktop" then
      return self:desktop_rows()
    end
    return self:main_rows()
  end

  function self:draw_wallpaper_preview(rect, theme)
    if self.view ~= "wallpapers" or rect.w < 42 then
      return
    end
    local current = api.getWallpaper()
    if not current or current == "" then
      return
    end
    local path = api.path(current)
    if not fs.exists(path) then
      return
    end
    local ok, image = pcall(paintutils.loadImage, path)
    if not ok or not image then
      return
    end
    local preview_x = rect.x + math.floor(rect.w / 2) + 2
    local preview_y = rect.y + 2
    term.setCursorPos(preview_x, rect.y)
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(t("settings.wallpaper_preview", "Vorschau"), 1, math.max(1, rect.x + rect.w - preview_x)))
    paintutils.drawImage(image, preview_x, preview_y)
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()
    local visible = math.max(1, rect.h - 1)
    local text_w = rect.w
    if self.view == "wallpapers" and rect.w >= 42 then
      text_w = math.floor(rect.w / 2)
    end
    if self.scroll > math.max(0, #rows - visible) then
      self.scroll = math.max(0, #rows - visible)
    end

    for screen_index = 1, visible do
      local index = self.scroll + screen_index
      local row = rows[index]
      term.setCursorPos(rect.x, rect.y + screen_index - 1)
      term.setBackgroundColor(theme.window)
      if row then
        term.setTextColor(row.disabled and theme.muted or (row.clickable and theme.accent or theme.text))
        term.write(string.sub(row.text, 1, text_w))
      else
        term.write(string.rep(" ", text_w))
      end
    end

    self:draw_wallpaper_preview(rect, theme)

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_key(key)
    local rows = self:rows()
    if key == keys.up then
      self.scroll = math.max(0, self.scroll - 1)
      return true
    elseif key == keys.down then
      self.scroll = math.min(math.max(0, #rows - 1), self.scroll + 1)
      return true
    elseif key == keys.r and self.view ~= "main" then
      self:set_view("main", "Zurueck zu Einstellungen.")
      return true
    elseif key == keys.a and self.view == "desktop" then
      api.arrangeDesktopIcons()
      self.message = "Desktop neu angeordnet."
      return true
    elseif key == keys.d and self.view == "desktop" then
      if self.confirm_desktop_reset then
        api.resetDesktopIcons()
        api.setSetting("desktop_edit_mode", false)
        self.confirm_desktop_reset = false
        self.message = "Desktop zurueckgesetzt."
      else
        self.confirm_desktop_reset = true
        self.message = "Zum Zuruecksetzen erneut D druecken."
      end
      return true
    elseif key == keys.d and self.view == "wallpapers" then
      local ok, err = api.resetWallpaper()
      self.message = ok and t("settings.wallpaper_restore", "Standard-Wallpaper wiederhergestellt.") or tostring(err)
      return true
    elseif key == keys.c and self.view == "wallpapers" then
      local ok, path_or_err = api.saveCurrentWallpaper()
      self.message = ok and ("Wallpaper gespeichert: " .. tostring(path_or_err)) or tostring(path_or_err)
      return true
    end
    return false
  end

  function self:activate(row)
    if not row then
      return false
    end
    if self.view == "devices" then
      if row.id == "monitor" then
        local ok, role_or_err = api.nextMonitorRole(row.monitor_id)
        self.message = ok and ("Monitor " .. row.monitor_id .. ": " .. tostring(role_or_err)) or tostring(role_or_err)
        api.notify("Monitorrolle gespeichert.")
        return true
      elseif row.id == "printer" then
        local ok, err = api.setDefaultPrinter(row.printer_id)
        self.message = ok and ("Standarddrucker: " .. row.printer_id) or tostring(err)
        return true
      end
      return row.clickable == true
    elseif self.view == "wallpapers" then
      if row.id == "wallpaper" then
        local ok, err = api.setWallpaper(row.path)
        self.message = ok and ("Wallpaper gesetzt: " .. row.path) or tostring(err)
        return true
      end
      return false
    elseif self.view == "desktop" then
      if row.id ~= "desktop_reset" then
        self.confirm_desktop_reset = false
      end
      if row.id == "desktop_edit" then
        local value = not api.getSetting("desktop_edit_mode")
        api.setSetting("desktop_edit_mode", value)
        if value then
          api.setSetting("desktop_auto_arrange", false)
        end
        self.message = "Icons frei verschieben: " .. tostring(value)
        return true
      elseif row.id == "desktop_auto" then
        local value = not api.getSetting("desktop_auto_arrange")
        api.setSetting("desktop_auto_arrange", value)
        if value then
          api.setSetting("desktop_edit_mode", false)
          api.arrangeDesktopIcons()
        end
        self.message = "Automatische Sortierung: " .. tostring(value)
        return true
      elseif row.id == "desktop_spacing" then
        local value = next_value(api.getSetting("desktop_icon_spacing"), { 8, 12, 16 })
        api.setSetting("desktop_icon_spacing", value)
        if api.getSetting("desktop_auto_arrange") ~= false then
          api.arrangeDesktopIcons()
        end
        self.message = "Icon-Abstand: " .. spacing_label(value)
        return true
      elseif row.id == "desktop_save" then
        local ok = api.saveDesktopLayout()
        self.message = ok and "Desktop-Layout gespeichert." or "Desktop-Layout konnte nicht gespeichert werden."
        return true
      elseif row.id == "desktop_load" then
        local ok, err = api.loadDesktopLayout()
        self.message = ok and "Desktop-Layout geladen." or tostring(err or "Desktop-Layout konnte nicht geladen werden.")
        return true
      elseif row.id == "desktop_arrange" then
        api.arrangeDesktopIcons()
        self.message = "Desktop neu angeordnet."
        return true
      elseif row.id == "desktop_reset" then
        if self.confirm_desktop_reset then
          api.resetDesktopIcons()
          api.setSetting("desktop_edit_mode", false)
          self.confirm_desktop_reset = false
          self.message = "Desktop zurueckgesetzt."
        else
          self.confirm_desktop_reset = true
          self.message = "Zum Zuruecksetzen erneut klicken."
        end
        return true
      elseif row.id == "desktop_icon" then
        api.setSetting("desktop_auto_arrange", false)
        api.setSetting("desktop_edit_mode", true)
        api.moveDesktopIcon(row.icon_id, (row.x or 2) + 2, (row.y or 5) + 1)
        self.message = "Icon verschoben: " .. tostring(row.icon_id)
        return true
      end
      return row.clickable == true
    end

    if row.id == "language" then
      local value = next_value(api.getLanguage(), { "de", "en" })
      local ok, err = api.setLanguage(value)
      self.message = ok and t("settings.language_changed", "Sprache gespeichert.") or tostring(err)
      return true
    elseif row.id == "ui_scale" then
      local value = next_value(api.getSetting("ui_scale"), { "small", "normal", "large" })
      api.setSetting("ui_scale", value)
      self.message = t("settings.scale_changed", "UI-Skalierung gespeichert.") .. " " .. scale_label(value)
      return true
    elseif row.id == "minecraft_day" then
      local value = api.setMinecraftDay((tonumber(api.getSetting("minecraft_day")) or 0) + 1)
      self.message = t("settings.mc_day_changed", "Minecraft-Tag gespeichert.") .. " " .. tostring(value)
      return true
    elseif row.id == "theme" then
      local ok, err = api.nextTheme()
      local theme = api.getTheme()
      self.message = ok and ("Theme gespeichert: " .. theme.name) or tostring(err)
      api.notify("Theme geaendert.")
      return true
    elseif row.id == "wallpaper" or row.id == "wallpaper_browser" then
      self:set_view("wallpapers", t("settings.wallpaper_hint", "Wallpaper per Klick auswaehlen."))
      return true
    elseif row.id == "network" then
      local value = not api.getSetting("network_autostart")
      api.setSetting("network_autostart", value)
      self.message = "Netzwerk-Autostart: " .. tostring(value)
      return true
    elseif row.id == "developer" then
      local value = not api.getSetting("developer_mode")
      api.setSetting("developer_mode", value)
      self.message = "Entwickler-Modus: " .. tostring(value)
      return true
    elseif row.id == "developer_debug" then
      if not api.getSetting("developer_mode") then
        self.message = "Entwicklermodus ist deaktiviert."
        return true
      end
      local value = not api.getSetting("developer_show_debug")
      api.setSetting("developer_show_debug", value)
      self.message = "Debug-Informationen: " .. tostring(value)
      return true
    elseif row.id == "developer_perf" then
      if not api.getSetting("developer_mode") then
        self.message = "Entwicklermodus ist deaktiviert."
        return true
      end
      local value = not (api.getSetting("developer_performance_monitor") ~= false)
      api.setSetting("developer_performance_monitor", value)
      self.message = "Performance-Monitor: " .. tostring(value)
      return true
    elseif row.id == "developer_tools_visible" then
      if not api.getSetting("developer_mode") then
        self.message = "Entwicklermodus ist deaktiviert."
        return true
      end
      local value = not (api.getSetting("developer_tools_visible") ~= false)
      api.setSetting("developer_tools_visible", value)
      self.message = "Developer-Tools-App anzeigen: " .. tostring(value)
      return true
    elseif row.id == "boot_animation" then
      local value = not api.getSetting("boot_animation")
      api.setSetting("boot_animation", value)
      self.message = "Boot-Animation: " .. tostring(value)
      return true
    elseif row.id == "boot_duration" then
      local value = next_value(api.getSetting("boot_animation_duration"), { 0.5, 1, 1.5, 2, 3 })
      api.setSetting("boot_animation_duration", value)
      self.message = "Boot-Dauer: " .. tostring(value) .. "s"
      return true
    elseif row.id == "boot_preview" then
      local ok = api.previewBootAnimation()
      self.message = ok and "Boot-Vorschau angezeigt." or "Boot-Vorschau nicht verfuegbar."
      return true
    elseif row.id == "shutdown_animation" then
      local value = not api.getSetting("shutdown_animation")
      api.setSetting("shutdown_animation", value)
      self.message = "Shutdown-Animation: " .. tostring(value)
      return true
    elseif row.id == "boot_sound" then
      local value = not api.getSetting("boot_sound")
      api.setSetting("boot_sound", value)
      self.message = "Boot-Sound: " .. tostring(value)
      return true
    elseif row.id == "shutdown_sound" then
      local value = not api.getSetting("shutdown_sound")
      api.setSetting("shutdown_sound", value)
      self.message = "Shutdown-Sound: " .. tostring(value)
      return true
    elseif row.id == "screensaver_enabled" then
      local value = api.toggleScreensaver()
      self.message = "Bildschirmschoner: " .. tostring(value)
      return true
    elseif row.id == "screensaver" then
      local current = api.getScreensaver()
      local list = api.listScreensavers()
      local ids = {}
      for _, item in ipairs(list) do
        table.insert(ids, item.id)
      end
      local value = next_value(current, ids)
      api.setScreensaver(value)
      self.message = "Bildschirmschoner: " .. screensaver_label(value)
      return true
    elseif row.id == "screensaver_timeout" then
      local value = next_value(api.getSetting("screensaver_timeout"), { 0, 60, 300, 600, 1800 })
      api.setSetting("screensaver_timeout", value)
      self.message = "Bildschirmschoner-Timeout: " .. screensaver_timeout_label(value)
      return true
    elseif row.id == "screensaver_preview" then
      local ok = api.previewScreensaver()
      self.message = ok and "Bildschirmschoner-Vorschau angezeigt." or "Vorschau nicht verfuegbar."
      return true
    elseif row.id == "sound_volume" then
      local value = next_value(api.getSetting("system_sound_volume"), { 0.25, 0.5, 1, 2, 3 })
      api.setSetting("system_sound_volume", value)
      self.message = "Sound-Lautstaerke: " .. tostring(value)
      return true
    elseif row.id == "auto_redraw" then
      local value = next_value(api.getSetting("auto_redraw_interval"), { 0.5, 1, 2, 5 })
      api.setSetting("auto_redraw_interval", value)
      self.message = "Auto-Redraw: " .. tostring(value) .. "s"
      return true
    elseif row.id == "taskbar_storage" then
      local value = not api.getSetting("taskbar_storage")
      api.setSetting("taskbar_storage", value)
      self.message = "Taskleisten-Speicheranzeige: " .. tostring(value)
      return true
    elseif row.id == "update_channel" then
      local value = next_value(api.getSetting("update_channel"), { "stable", "beta", "developer" })
      api.setSetting("update_channel", value)
      self.message = "Update-Kanal: " .. tostring(value)
      return true
    elseif row.id == "desktop_settings" then
      self:set_view("desktop", "Desktop-Einstellungen.")
      return true
    elseif row.id == "safe_mode" then
      if api.isSafeMode() then
        api.exitSafeMode()
        self.message = "Safe Mode deaktiviert."
      else
        api.enterSafeMode("settings")
        self.message = "Safe Mode fuer naechsten Start aktiviert."
      end
      return true
    elseif row.id == "displays" or row.id == "peripherals" or row.id == "speakers" or row.id == "printers" then
      api.refreshPeripherals()
      api.refreshPrinters()
      self:set_view("devices", "Monitore per Klick Rollen zuweisen.")
      return true
    end
    return false
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      return self:handle_key(event[2])
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local y = event[4]
    local row_index = self.scroll + y - rect.y + 1
    local row = self:rows()[row_index]
    return self:activate(row)
  end

  return self
end

return settings_app
]],
  },
  {
    path = "apps/chat.lua",
    content = [[
local chat = {}

function chat.create(api)
  local self = {
    input = "",
    room = "global",
    message = "Chat bereit. /help fuer Befehle.",
  }

  function self:add(message)
    self.message = tostring(message)
  end

  function self:split(line)
    local result = {}
    for word in string.gmatch(line or "", "%S+") do
      table.insert(result, word)
    end
    return result
  end

  function self:remaining(line, skip)
    local index = 1
    local start_at = 1
    for pos, word in string.gmatch(line, "()(%S+)") do
      if index > skip then
        start_at = pos
        break
      end
      index = index + 1
    end
    if index <= skip then
      return ""
    end
    return string.sub(line, start_at)
  end

  function self:send()
    if self.input == "" then
      return
    end
    local text = self.input
    self.input = ""

    if string.sub(text, 1, 1) == "/" then
      self:command(text)
      return
    end

    local ok, err = api.sendGroupMessage(self.room, text)
    self:add(ok and ("Gesendet an #" .. self.room) or ("Lokal gespeichert: " .. tostring(err)))
  end

  function self:command(line)
    local args = self:split(line)
    local command = args[1]
    if command == "/help" then
      self:add("/contacts /discover /net /to <id> <text> /g <raum> <text>")
    elseif command == "/contacts" then
      local contacts = api.listContacts()
      if #contacts == 0 then
        self:add("Keine Kontakte bekannt.")
      else
        self:add("Kontakte: " .. tostring(#contacts))
      end
    elseif command == "/discover" then
      local ok, err = api.discoverNetwork()
      self:add(ok and "Discovery gesendet." or tostring(err))
    elseif command == "/net" then
      local action = args[2] or "status"
      if action == "start" then
        local ok, err = api.startNetwork()
        self:add(ok and "Netzwerk gestartet." or tostring(err))
      elseif action == "stop" then
        api.stopNetwork()
        self:add("Netzwerk gestoppt.")
      else
        local status = api.getNetworkStatus()
        self:add(status.active and ("Online: " .. tostring(status.modem_side)) or ("Offline: " .. tostring(status.last_error or "kein Modem")))
      end
    elseif command == "/to" and args[2] then
      local body = self:remaining(line, 2)
      if body == "" then
        self:add("Nutzung: /to <id> <text>")
      else
        local ok, err = api.sendDirectMessage(args[2], body)
        self:add(ok and ("Direkt gesendet an " .. args[2]) or ("Lokal gespeichert: " .. tostring(err)))
      end
    elseif command == "/g" and args[2] then
      self.room = args[2]
      local body = self:remaining(line, 2)
      if body ~= "" then
        local ok, err = api.sendGroupMessage(self.room, body)
        self:add(ok and ("Gesendet an #" .. self.room) or ("Lokal gespeichert: " .. tostring(err)))
      else
        self:add("Raum gewechselt: #" .. self.room)
      end
    else
      self:add("Unbekannter Chat-Befehl.")
    end
  end

  function self:rows(rect)
    local rows = {}
    local status = api.getNetworkStatus()
    local contacts = api.listContacts()
    table.insert(rows, api.t("chat.room", "Raum") .. " #" .. self.room .. " | " .. (status.active and api.t("status.online", "online") or api.t("status.offline", "offline")))
    table.insert(rows, api.t("chat.contacts", "Kontakte") .. ": " .. tostring(#contacts))
    for _, contact in ipairs(contacts) do
      table.insert(rows, tostring(contact.id) .. " " .. tostring(contact.nickname) .. " [" .. tostring(contact.status) .. "]")
      if #rows >= 5 then
        break
      end
    end
    table.insert(rows, string.rep("-", math.min(rect.w, 24)))
    local history = api.getGroupChatHistory(self.room)
    local visible = math.max(1, rect.h - #rows - 2)
    local start = math.max(1, #history - visible + 1)
    for index = start, #history do
      local item = history[index]
      local prefix = item.direction == "out" and "Ich" or tostring(item.sender or "?")
      table.insert(rows, prefix .. ": " .. tostring(item.text or ""))
    end
    return rows
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows(rect)
    local y = rect.y
    for index = 1, math.min(#rows, rect.h - 2) do
      term.setCursorPos(rect.x, y)
      term.setTextColor(theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(rows[index], 1, rect.w))
      y = y + 1
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))

    local prompt = "#" .. self.room .. "> " .. self.input
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.accent)
    term.write(string.sub(prompt, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    end
    if event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        self:send()
        return true
      end
    elseif event[1] == "mouse_click" and rect and event[4] == rect.y + rect.h - 1 and api.openKeyboard then
      local ok, value = api.openKeyboard("Chat", self.input)
      if ok then
        self.input = value or ""
        self:send()
      end
      return true
    end
    return false
  end

  return self
end

return chat
]],
  },
  {
    path = "apps/contacts.lua",
    content = [[
local contacts_app = {}

local edit_fields = {
  { key = "name", label = "Name", required = true },
  { key = "nickname", label = "Spitzname" },
  { key = "description", label = "Kurzbeschreibung" },
  { key = "notes", label = "Notizen" },
  { key = "location", label = "Standort" },
  { key = "faction", label = "Fraktion" },
  { key = "company", label = "Firma" },
  { key = "phone", label = "Telefon" },
  { key = "email", label = "E-Mail" },
  { key = "shadownet_id", label = "ShadowNet-ID" },
  { key = "shadownet_name", label = "ShadowNet-Name" },
  { key = "tags", label = "Tags" },
}

local function join_tags(tags)
  if type(tags) ~= "table" then
    return tostring(tags or "")
  end
  return table.concat(tags, ", ")
end

local function split_tags(text)
  local result = {}
  local seen = {}
  for tag in string.gmatch(tostring(text or ""), "([^,;]+)") do
    tag = string.gsub(tag, "^%s+", "")
    tag = string.gsub(tag, "%s+$", "")
    if tag ~= "" then
      local key = string.lower(tag)
      if not seen[key] then
        table.insert(result, tag)
        seen[key] = true
      end
    end
  end
  table.sort(result, function(a, b)
    return string.lower(a) < string.lower(b)
  end)
  return result
end

local function line(text, kind)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
  }
end

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

function contacts_app.create(api)
  local self = {
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    query = "",
    current_id = nil,
    confirm_delete = nil,
    message = "N Neu  S Suche  Enter Details  E Edit  D Loeschen",
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  function self:contacts()
    if self.query ~= "" and api.searchContacts then
      return api.searchContacts(self.query)
    end
    return api.listContacts()
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 4)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:contacts() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:contacts()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), self.scroll or 0))
    local visible = self:visible_rows(rect)
    if self.selected < self.scroll + 1 then
      self.scroll = self.selected - 1
    elseif self.selected > self.scroll + visible then
      self.scroll = self.selected - visible
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), self.scroll or 0))
  end

  function self:scroll_by(delta, rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (self.scroll or 0) + (tonumber(delta) or 0)))
    local contacts = self:contacts()
    local visible = self:visible_rows(rect)
    if #contacts > 0 then
      local first = self.scroll + 1
      local last = math.min(#contacts, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:selected_contact()
    self:clamp()
    return self:contacts()[self.selected]
  end

  function self:detail_rows(contact)
    if not contact then
      return { line("Kein Kontakt ausgewaehlt.", "muted") }
    end
    local rows = {
      line("Kontakt: " .. tostring(contact.name or contact.id), "title"),
      line("ID: " .. tostring(contact.id or "")),
      line("Name: " .. tostring(contact.name or "")),
      line("Spitzname: " .. tostring(contact.nickname or "")),
      line("Beschreibung: " .. tostring(contact.description or "")),
      line("Standort: " .. tostring(contact.location or "")),
      line("Fraktion: " .. tostring(contact.faction or "")),
      line("Firma: " .. tostring(contact.company or "")),
      line("Telefon: " .. tostring(contact.phone or "")),
      line("E-Mail: " .. tostring(contact.email or "")),
      line("ShadowNet-ID: " .. tostring(contact.shadownet_id or "")),
      line("ShadowNet-Name: " .. tostring(contact.shadownet_name or "")),
      line("Hostname: " .. tostring(contact.hostname or "")),
      line("Status: " .. tostring(contact.status or "")),
      line("Tags: " .. join_tags(contact.tags)),
      line(""),
      line("Notizen", "section"),
    }
    local notes = tostring(contact.notes or "")
    if notes == "" then
      table.insert(rows, line("(keine Notizen)", "muted"))
    else
      for note_line in string.gmatch(notes .. "\n", "([^\n]*)\n") do
        table.insert(rows, line(note_line))
      end
    end
    return rows
  end

  function self:paint_line(rect, y, text, color, theme)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(theme.window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:render_list(rect, theme)
    local contacts = self:contacts()
    self:clamp(rect)
    self:paint_line(rect, rect.y, t("app.contacts.name", "Kontakte"), theme.accent, theme)
    local search = "Suche: " .. (self.query ~= "" and self.query or "-")
    self:paint_line(rect, rect.y + 1, search, theme.muted, theme)

    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local contact = contacts[index]
      local y = rect.y + row + 1
      if contact then
        local marker = index == self.selected and ">" or " "
        local nick = contact.nickname ~= "" and " (" .. tostring(contact.nickname) .. ")" or ""
        local description = contact.description ~= "" and " - " .. tostring(contact.description) or ""
        local text = marker .. " " .. tostring(contact.name or contact.id) .. nick .. description
        self:paint_line(rect, y, text, index == self.selected and theme.accent or theme.text, theme)
      else
        self:paint_line(rect, y, "", theme.text, theme)
      end
    end

    if #contacts == 0 then
      self:paint_line(rect, rect.y + 2, "(keine Kontakte)", theme.muted, theme)
    end
    local footer = "N Neu  S Suche  Enter Details  E Edit  D Loeschen"
    if #contacts > visible then
      footer = tostring(first) .. "-" .. tostring(math.min(#contacts, first + visible - 1)) .. "/" .. tostring(#contacts) .. "  " .. footer
    end
    self:paint_line(rect, rect.y + rect.h - 2, footer, theme.muted, theme)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, theme.muted, theme)
  end

  function self:render_detail(rect, theme)
    local contact = api.getContact(self.current_id or "")
    local rows = self:detail_rows(contact)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), self.detail_scroll or 0))
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = theme.text
      if item and item.kind == "title" then
        color = theme.accent
      elseif item and (item.kind == "section" or item.kind == "muted") then
        color = theme.muted
      end
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, theme)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "B Zurueck  E Bearbeiten  D Loeschen", theme.muted, theme)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, theme.muted, theme)
  end

  function self:render(rect)
    local theme = api.getTheme()
    if self.mode == "detail" then
      self:render_detail(rect, theme)
    else
      self:render_list(rect, theme)
    end
  end

  function self:prompt_contact(existing)
    local payload = {}
    existing = existing or {}
    for _, field in ipairs(edit_fields) do
      local initial = field.key == "tags" and join_tags(existing.tags) or tostring(existing[field.key] or "")
      local ok, value = api.openKeyboard(field.label, initial)
      if not ok then
        self.message = "Bearbeitung abgebrochen."
        return nil
      end
      value = trim(value or "")
      if field.required and value == "" then
        self.message = field.label .. " fehlt."
        return nil
      end
      if field.key == "tags" then
        payload.tags = split_tags(value)
      else
        payload[field.key] = value
      end
    end
    return payload
  end

  function self:create_contact()
    local payload = self:prompt_contact({})
    if not payload then
      return true
    end
    local contact, err = api.createContact(payload)
    if contact then
      self.query = ""
      self.current_id = contact.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Kontakt erstellt."
      api.notify("Kontakt erstellt: " .. tostring(contact.name))
    else
      self.message = tostring(err or "Kontakt konnte nicht erstellt werden.")
    end
    return true
  end

  function self:edit_contact()
    local contact = self.mode == "detail" and api.getContact(self.current_id or "") or self:selected_contact()
    if not contact then
      self.message = "Kein Kontakt ausgewaehlt."
      return true
    end
    local payload = self:prompt_contact(contact)
    if not payload then
      return true
    end
    local updated, err = api.updateContact(contact.id, payload)
    if updated then
      self.current_id = updated.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Kontakt gespeichert."
      api.notify("Kontakt gespeichert: " .. tostring(updated.name))
    else
      self.message = tostring(err or "Kontakt konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:delete_contact()
    local contact = self.mode == "detail" and api.getContact(self.current_id or "") or self:selected_contact()
    if not contact then
      self.message = "Kein Kontakt ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= contact.id then
      self.confirm_delete = contact.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    local ok, err = api.deleteContact(contact.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Kontakt geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Kontakt konnte nicht geloescht werden.")
    end
    return true
  end

  function self:open_search()
    local ok, value = api.openKeyboard("Kontakte suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.mode = "list"
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:open_selected()
    local contact = self:selected_contact()
    if not contact then
      self.message = "Kein Kontakt ausgewaehlt."
      return true
    end
    self.current_id = contact.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.confirm_delete = nil
    self.message = "Details geoeffnet."
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(api.getContact(self.current_id or ""))
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (self.detail_scroll or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      return true
    elseif key == keys.pageUp then
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      return true
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      return self:create_contact()
    elseif key == keys.e then
      return self:edit_contact()
    elseif key == keys.d then
      return self:delete_contact()
    elseif key == keys.s then
      return self:open_search()
    elseif key == keys.backspace then
      self.query = string.sub(self.query, 1, -2)
      self.selected = 1
      self.scroll = 0
      return true
    end
    return false
  end

  function self:handle_detail_key(key, rect)
    if key == keys.up then
      return self:detail_scroll_by(-1, rect)
    elseif key == keys.down then
      return self:detail_scroll_by(1, rect)
    elseif key == keys.pageUp then
      return self:detail_scroll_by(-math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.pageDown then
      return self:detail_scroll_by(math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.b or key == keys.left then
      self.mode = "list"
      self.message = "Zurueck zur Kontaktliste."
      return true
    elseif key == keys.e then
      return self:edit_contact()
    elseif key == keys.d then
      return self:delete_contact()
    end
    return false
  end

  function self:handle_event(event, rect)
    if event[1] == "char" and self.mode == "list" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      self.confirm_delete = event[2] == keys.d and self.confirm_delete or nil
      if self.mode == "detail" then
        return self:handle_detail_key(event[2], rect)
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if self.mode == "detail" then
        if y >= rect.y + rect.h - 2 then
          local rel = x - rect.x + 1
          if rel <= 12 then
            self.mode = "list"
            self.message = "Zurueck zur Kontaktliste."
            return true
          elseif rel <= 28 then
            return self:edit_contact()
          end
          return self:delete_contact()
        end
        if x >= rect.x + rect.w - 2 or y >= rect.y + math.floor(rect.h / 2) then
          return self:detail_scroll_by(3, rect)
        end
        return self:detail_scroll_by(-3, rect)
      end

      if y == rect.y + 1 then
        return self:open_search()
      end
      if y >= rect.y + rect.h - 2 then
        local rel = x - rect.x + 1
        if rel <= 10 then
          return self:create_contact()
        elseif rel <= 22 then
          return self:open_search()
        elseif rel <= 34 then
          return self:edit_contact()
        end
        return self:delete_contact()
      end
      if x >= rect.x + rect.w - 2 then
        if y >= rect.y + math.floor(rect.h / 2) then
          return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
        end
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      end
      local row = y - rect.y - 1
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:contacts()[index] then
          self.selected = index
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return contacts_app
]],
  },
  {
    path = "apps/shadownet_messages.lua",
    content = [[
local shadownet_messages = {}

local folders = {
  { id = "inbox", label = "Posteingang" },
  { id = "sent", label = "Gesendet" },
  { id = "drafts", label = "Entwuerfe" },
  { id = "archive", label = "Archiv" },
}

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

local function lower(text)
  return string.lower(tostring(text or ""))
end

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

local function pad(text, width)
  text = tostring(text or "")
  if #text > width then
    return string.sub(text, 1, math.max(0, width - 1)) .. ">"
  end
  return text .. string.rep(" ", math.max(0, width - #text))
end

local function status_label(status)
  if status == "draft" then
    return "Entwurf"
  elseif status == "unread" then
    return "Ungelesen"
  elseif status == "archived" then
    return "Archiviert"
  end
  return "Gelesen"
end

local function folder_for(message, local_sender)
  if message.status == "draft" or message.folder == "drafts" then
    return "drafts"
  elseif message.status == "archived" or message.folder == "archive" then
    return "archive"
  elseif message.folder == "sent" or (trim(message.sender) ~= "" and trim(message.sender) == trim(local_sender)) then
    return "sent"
  end
  return "inbox"
end

local function contact_recipient(contact)
  if not contact then
    return ""
  end
  if trim(contact.shadownet_id) ~= "" then
    return trim(contact.shadownet_id)
  elseif trim(contact.shadownet_name) ~= "" then
    return trim(contact.shadownet_name)
  end
  return trim(contact.id)
end

local function contact_label(contact)
  if not contact then
    return "Unbekannt"
  end
  local parts = { tostring(contact.name or contact.id or "?") }
  local sn = contact_recipient(contact)
  if sn ~= "" then
    table.insert(parts, "[" .. sn .. "]")
  end
  if trim(contact.shadownet_name) ~= "" then
    table.insert(parts, "(" .. trim(contact.shadownet_name) .. ")")
  end
  return table.concat(parts, " ")
end

local function line(text, kind)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
  }
end

local function wrap_text(text, width)
  local rows = {}
  width = math.max(8, tonumber(width) or 20)
  for raw in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    if raw == "" then
      table.insert(rows, "")
    else
      local current = raw
      while #current > width do
        table.insert(rows, string.sub(current, 1, width))
        current = string.sub(current, width + 1)
      end
      table.insert(rows, current)
    end
  end
  if #rows == 0 then
    table.insert(rows, "")
  end
  return rows
end

function shadownet_messages.create(api)
  local self = {
    folder = "inbox",
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    contact_selected = 1,
    contact_scroll = 0,
    query = "",
    contact_query = "",
    current_id = nil,
    confirm_delete = nil,
    compose = nil,
    message = "N Neu  Enter Lesen  A Archiv  D Loeschen  Tab Ordner",
    skip_window_clear = true,
  }

  local function theme()
    return api.getTheme()
  end

  function self:local_sender()
    local hostname = api.getSetting and trim(api.getSetting("hostname")) or ""
    local username = api.getSetting and trim(api.getSetting("username")) or ""
    if hostname ~= "" then
      return hostname
    elseif username ~= "" then
      return username
    end
    return "local"
  end

  function self:shadow_time()
    local date = api.getMinecraftDate and api.getMinecraftDate() or nil
    local date_text = date and date.text or "Tag 0"
    local time_text = "00:00"
    if textutils and textutils.formatTime and os.time then
      local ok, value = pcall(function()
        return textutils.formatTime(os.time(), true)
      end)
      if ok and value then
        time_text = tostring(value)
      end
    end
    return tostring(date_text) .. " " .. tostring(time_text)
  end

  function self:contacts()
    if self.contact_query ~= "" and api.searchContacts then
      return api.searchContacts(self.contact_query)
    end
    return api.listContacts and api.listContacts() or {}
  end

  function self:contact_lookup()
    local lookup = {}
    for _, contact in ipairs(api.listContacts and api.listContacts() or {}) do
      local label = contact_label(contact)
      lookup[tostring(contact.id or "")] = label
      if trim(contact.shadownet_id) ~= "" then
        lookup[trim(contact.shadownet_id)] = label
      end
      if trim(contact.shadownet_name) ~= "" then
        lookup[trim(contact.shadownet_name)] = label
      end
    end
    return lookup
  end

  function self:display_name(value, lookup)
    value = trim(value)
    if value == "" then
      return "-"
    end
    return lookup[value] or value
  end

  function self:messages()
    local lookup = self:contact_lookup()
    local query = lower(trim(self.query))
    local local_sender = self:local_sender()
    local result = {}
    for _, message in ipairs(api.listShadowNetMessages and api.listShadowNetMessages() or {}) do
      local folder = folder_for(message, local_sender)
      local matches_folder = folder == self.folder
      local haystack = lower(table.concat({
        tostring(message.sender or ""),
        tostring(message.recipient or ""),
        self:display_name(message.sender, lookup),
        self:display_name(message.recipient, lookup),
        tostring(message.subject or ""),
        tostring(message.text or ""),
      }, " "))
      if matches_folder and (query == "" or string.find(haystack, query, 1, true)) then
        table.insert(result, message)
      end
    end
    table.sort(result, function(a, b)
      local at = tonumber(a.timestamp) or 0
      local bt = tonumber(b.timestamp) or 0
      if at == bt then
        return tostring(a.id or "") > tostring(b.id or "")
      end
      return at > bt
    end)
    return result
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 6)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:messages() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:messages()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
    local visible = self:visible_rows(rect)
    if count > 0 then
      if self.selected < self.scroll + 1 then
        self.scroll = self.selected - 1
      elseif self.selected > self.scroll + visible then
        self.scroll = self.selected - visible
      end
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
  end

  function self:scroll_by(delta, rect)
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local messages = self:messages()
    if #messages > 0 then
      local first = self.scroll + 1
      local last = math.min(#messages, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:selected_message()
    self:clamp()
    return self:messages()[self.selected]
  end

  function self:switch_folder(id)
    for _, folder in ipairs(folders) do
      if folder.id == id then
        self.folder = id
        self.mode = "list"
        self.selected = 1
        self.scroll = 0
        self.detail_scroll = 0
        self.current_id = nil
        self.confirm_delete = nil
        self.message = folder.label
        return true
      end
    end
    return false
  end

  function self:next_folder()
    for index, folder in ipairs(folders) do
      if folder.id == self.folder then
        local next_folder = folders[(index % #folders) + 1]
        return self:switch_folder(next_folder.id)
      end
    end
    return self:switch_folder("inbox")
  end

  function self:paint_line(rect, y, text, color, bg)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(bg or theme().window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:clear_rect(rect, colorset)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", colorset.text, colorset.window)
    end
  end

  function self:render_tabs(rect, colorset)
    local text = {}
    for index, folder in ipairs(folders) do
      local label = tostring(index) .. " " .. folder.label
      if folder.id == self.folder then
        label = "[" .. label .. "]"
      end
      table.insert(text, label)
    end
    self:paint_line(rect, rect.y + 1, table.concat(text, "  "), colorset.accent, colorset.window)
  end

  function self:row_text(message, selected, lookup)
    local marker = selected and ">" or " "
    local person = self.folder == "sent" and self:display_name(message.recipient, lookup) or self:display_name(message.sender, lookup)
    local subject = trim(message.subject)
    if subject == "" then
      subject = "(ohne Betreff)"
    end
    return marker .. " " .. status_label(message.status) .. " | " .. person .. " | " .. subject
  end

  function self:render_list(rect, colorset)
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local messages = self:messages()
    local lookup = self:contact_lookup()
    self:paint_line(rect, rect.y, "ShadowNet Messages", colorset.accent, colorset.window)
    self:render_tabs(rect, colorset)
    self:paint_line(rect, rect.y + 2, "Suche: " .. (self.query ~= "" and self.query or "-"), colorset.muted, colorset.window)

    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#messages, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local message = messages[index]
      local y = rect.y + 2 + row
      if message then
        local color = index == self.selected and colorset.accent or colorset.text
        if message.status == "unread" then
          color = index == self.selected and colorset.accent or colors.yellow
        elseif message.status == "draft" then
          color = index == self.selected and colorset.accent or colors.lightBlue
        elseif message.status == "archived" then
          color = colorset.muted
        end
        self:paint_line(rect, y, self:row_text(message, index == self.selected, lookup), color, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end

    if #messages == 0 then
      self:paint_line(rect, rect.y + 3, "(keine Nachrichten)", colorset.muted, colorset.window)
    elseif first > 1 or last < #messages then
      self:paint_line(rect, rect.y, "ShadowNet Messages  " .. tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#messages), colorset.accent, colorset.window)
    end

    self:paint_line(rect, rect.y + rect.h - 2, "N Neu  S Suche  Enter Lesen  A Archiv  D Loeschen  Tab Ordner", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:detail_rows(message, rect)
    local lookup = self:contact_lookup()
    if not message then
      return { line("Keine Nachricht ausgewaehlt.", "muted") }
    end
    local rows = {
      line(trim(message.subject) ~= "" and message.subject or "(ohne Betreff)", "title"),
      line("Von: " .. self:display_name(message.sender, lookup)),
      line("An: " .. self:display_name(message.recipient, lookup)),
      line("Zeit: " .. tostring(message.shadow_time or message.timestamp or "-")),
      line("Status: " .. status_label(message.status)),
      line(""),
      line("Nachricht", "section"),
    }
    for _, item in ipairs(wrap_text(message.text or "", math.max(8, (rect and rect.w or 40)))) do
      table.insert(rows, line(item))
    end
    return rows
  end

  function self:render_detail(rect, colorset)
    self:clear_rect(rect, colorset)
    local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
    local rows = self:detail_rows(message, rect)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), self.detail_scroll or 0))
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = colorset.text
      if item and (item.kind == "title" or item.kind == "section") then
        color = colorset.accent
      elseif item and item.kind == "muted" then
        color = colorset.muted
      end
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, colorset.window)
    end
    local footer = "B Zurueck  A Archiv  D Loeschen"
    if message and (message.status == "draft" or message.folder == "drafts") then
      footer = "B Zurueck  E Bearbeiten  S Senden  D Loeschen"
    end
    self:paint_line(rect, rect.y + rect.h - 2, footer, colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:contact_visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:contact_max_scroll(rect)
    return math.max(0, #self:contacts() - self:contact_visible_rows(rect))
  end

  function self:contact_scroll_by(delta, rect)
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), (self.contact_scroll or 0) + (tonumber(delta) or 0)))
    local contacts = self:contacts()
    if #contacts > 0 then
      local first = self.contact_scroll + 1
      local last = math.min(#contacts, self.contact_scroll + visible)
      self.contact_selected = math.max(first, math.min(last, self.contact_selected))
    else
      self.contact_selected = 1
    end
    return true
  end

  function self:render_pick(rect, colorset)
    self:clear_rect(rect, colorset)
    local contacts = self:contacts()
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), self.contact_scroll or 0))
    if self.contact_selected < 1 then
      self.contact_selected = 1
    elseif self.contact_selected > math.max(1, #contacts) then
      self.contact_selected = math.max(1, #contacts)
    end
    self:paint_line(rect, rect.y, "Empfaenger aus Kontakte waehlen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.contact_query ~= "" and self.contact_query or "-"), colorset.muted, colorset.window)
    local first = self.contact_scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local contact = contacts[index]
      local y = rect.y + 1 + row
      if contact then
        local marker = index == self.contact_selected and ">" or " "
        self:paint_line(rect, y, marker .. " " .. contact_label(contact), index == self.contact_selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #contacts == 0 then
      self:paint_line(rect, rect.y + 2, "Keine Kontakte vorhanden. M fuer manuelle ID.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  M Manuell  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_compose_action(rect, colorset)
    self:clear_rect(rect, colorset)
    local compose = self.compose or {}
    local rows = {
      line("Nachricht vorbereiten", "title"),
      line("An: " .. tostring(compose.recipient_label or compose.recipient or "-")),
      line("Betreff: " .. tostring(compose.subject or "")),
      line(""),
      line("Text", "section"),
    }
    for _, item in ipairs(wrap_text(compose.text or "", rect.w)) do
      table.insert(rows, line(item))
    end
    for row = 1, math.min(#rows, rect.h - 2) do
      local item = rows[row]
      local color = colorset.text
      if item.kind == "title" or item.kind == "section" then
        color = colorset.accent
      end
      self:paint_line(rect, rect.y + row - 1, item.text, color, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "S Senden  D Entwurf speichern  E Bearbeiten  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render(rect)
    local colorset = theme()
    if self.mode == "detail" then
      self:render_detail(rect, colorset)
    elseif self.mode == "pick" then
      self:render_pick(rect, colorset)
    elseif self.mode == "compose_action" then
      self:render_compose_action(rect, colorset)
    else
      self:render_list(rect, colorset)
    end
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Nachrichten suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:prompt_contact_search()
    local ok, value = api.openKeyboard("Kontakte suchen", self.contact_query)
    if ok then
      self.contact_query = trim(value or "")
      self.contact_selected = 1
      self.contact_scroll = 0
      self.message = self.contact_query ~= "" and ("Kontaktsuche: " .. self.contact_query) or "Kontaktsuche geloescht."
    end
    return true
  end

  function self:begin_compose(existing)
    self.compose = {
      id = existing and existing.id or nil,
      subject = existing and existing.subject or "",
      text = existing and existing.text or "",
      recipient = existing and existing.recipient or "",
      recipient_label = existing and existing.recipient or "",
    }
    self.contact_query = ""
    self.contact_selected = 1
    self.contact_scroll = 0
    self.mode = "pick"
    self.message = "Empfaenger auswaehlen."
    return true
  end

  function self:select_manual_recipient()
    local ok, value = api.openKeyboard("ShadowNet-ID oder Name", self.compose and self.compose.recipient or "")
    if not ok then
      self.message = "Empfaenger-Auswahl abgebrochen."
      return true
    end
    value = trim(value)
    if value == "" then
      self.message = "Empfaenger fehlt."
      return true
    end
    self.compose.recipient = value
    self.compose.recipient_label = value
    return self:prompt_subject_text()
  end

  function self:select_contact()
    local contact = self:contacts()[self.contact_selected]
    if not contact then
      return self:select_manual_recipient()
    end
    self.compose.recipient = contact_recipient(contact)
    self.compose.recipient_label = contact_label(contact)
    if self.compose.recipient == "" then
      self.compose.recipient = tostring(contact.id or "")
    end
    return self:prompt_subject_text()
  end

  function self:prompt_subject_text()
    local ok_subject, subject = api.openKeyboard("Betreff", self.compose.subject or "")
    if not ok_subject then
      self.message = "Nachricht abgebrochen."
      self.mode = "list"
      return true
    end
    local ok_text, text = api.openKeyboard("Nachricht", self.compose.text or "")
    if not ok_text then
      self.message = "Nachricht abgebrochen."
      self.mode = "list"
      return true
    end
    self.compose.subject = trim(subject or "")
    self.compose.text = tostring(text or "")
    self.mode = "compose_action"
    self.message = "S senden oder D als Entwurf speichern."
    return true
  end

  function self:save_compose(as_draft)
    local compose = self.compose or {}
    if trim(compose.recipient) == "" then
      self.message = "Empfaenger fehlt."
      return true
    end
    local payload = {
      id = compose.id,
      sender = self:local_sender(),
      local_sender = self:local_sender(),
      recipient = compose.recipient,
      subject = compose.subject or "",
      text = compose.text or "",
      timestamp = now(),
      shadow_time = self:shadow_time(),
      status = as_draft and "draft" or "read",
      folder = as_draft and "drafts" or "sent",
    }
    local saved, err = api.saveShadowNetMessage(payload)
    if saved then
      self.mode = "detail"
      self.current_id = saved.id
      self.detail_scroll = 0
      self.compose = nil
      self.folder = as_draft and "drafts" or "sent"
      self.message = as_draft and "Entwurf gespeichert." or "Nachricht lokal gesendet."
      api.notify(self.message)
    else
      self.message = tostring(err or "Nachricht konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:open_selected()
    local message = self:selected_message()
    if not message then
      self.message = "Keine Nachricht ausgewaehlt."
      return true
    end
    self.current_id = message.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.confirm_delete = nil
    if message.status == "unread" then
      message.status = "read"
      api.saveShadowNetMessage(message)
    end
    self.message = "Nachricht geoeffnet."
    return true
  end

  function self:archive_current()
    local message = self.mode == "detail" and api.getShadowNetMessage(self.current_id or "") or self:selected_message()
    if not message then
      self.message = "Keine Nachricht ausgewaehlt."
      return true
    end
    if message.status == "draft" then
      self.message = "Entwuerfe koennen nicht archiviert werden."
      return true
    end
    message.status = "archived"
    message.folder = "archive"
    local saved, err = api.saveShadowNetMessage(message)
    if saved then
      self.folder = "archive"
      self.current_id = saved.id
      self.mode = "detail"
      self.message = "Nachricht archiviert."
    else
      self.message = tostring(err or "Archivieren fehlgeschlagen.")
    end
    return true
  end

  function self:delete_current()
    local message = self.mode == "detail" and api.getShadowNetMessage(self.current_id or "") or self:selected_message()
    if not message then
      self.message = "Keine Nachricht ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= message.id then
      self.confirm_delete = message.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    local ok, err = api.deleteShadowNetMessage(message.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Nachricht geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Loeschen fehlgeschlagen.")
    end
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil, rect)
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (self.detail_scroll or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:messages()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.pageUp then
      self.confirm_delete = nil
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      self.confirm_delete = nil
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      self.confirm_delete = nil
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.tab then
      return self:next_folder()
    elseif key == keys.one or key == keys.numPad1 then
      return self:switch_folder("inbox")
    elseif key == keys.two or key == keys.numPad2 then
      return self:switch_folder("sent")
    elseif key == keys.three or key == keys.numPad3 then
      return self:switch_folder("drafts")
    elseif key == keys.four or key == keys.numPad4 then
      return self:switch_folder("archive")
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      return self:begin_compose()
    elseif key == keys.s then
      return self:prompt_search()
    elseif key == keys.a then
      return self:archive_current()
    elseif key == keys.d then
      return self:delete_current()
    elseif key == keys.backspace then
      self.query = string.sub(self.query, 1, -2)
      self.selected = 1
      self.scroll = 0
      return true
    end
    return false
  end

  function self:handle_detail_key(key, rect)
    if key == keys.up then
      return self:detail_scroll_by(-1, rect)
    elseif key == keys.down then
      return self:detail_scroll_by(1, rect)
    elseif key == keys.pageUp then
      return self:detail_scroll_by(-math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.pageDown then
      return self:detail_scroll_by(math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.b or key == keys.left then
      self.mode = "list"
      self.message = "Zurueck zur Liste."
      return true
    elseif key == keys.a then
      return self:archive_current()
    elseif key == keys.d then
      return self:delete_current()
    elseif key == keys.e then
      local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
      if message and (message.status == "draft" or message.folder == "drafts") then
        return self:begin_compose(message)
      end
      self.message = "Nur Entwuerfe koennen bearbeitet werden."
      return true
    elseif key == keys.s then
      local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
      if message and (message.status == "draft" or message.folder == "drafts") then
        self.compose = {
          id = message.id,
          recipient = message.recipient,
          recipient_label = message.recipient,
          subject = message.subject,
          text = message.text,
        }
        return self:save_compose(false)
      end
    end
    return false
  end

  function self:handle_pick_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.contact_selected = math.max(1, self.contact_selected - 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.down then
      self.contact_selected = math.min(math.max(1, count), self.contact_selected + 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:contact_scroll_by(-math.max(1, self:contact_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:contact_scroll_by(math.max(1, self:contact_visible_rows(rect) - 1), rect)
    elseif key == keys.enter then
      return self:select_contact()
    elseif key == keys.s then
      return self:prompt_contact_search()
    elseif key == keys.m then
      return self:select_manual_recipient()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    end
    return false
  end

  function self:handle_compose_action_key(key)
    if key == keys.s then
      return self:save_compose(false)
    elseif key == keys.d then
      return self:save_compose(true)
    elseif key == keys.e then
      return self:prompt_subject_text()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    end
    return false
  end

  function self:click_tabs(x, rect)
    local rel = x - rect.x + 1
    local width = math.max(1, math.floor(rect.w / #folders))
    local index = math.max(1, math.min(#folders, math.floor((rel - 1) / width) + 1))
    return self:switch_folder(folders[index].id)
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.mode == "detail" then
      if rel <= 10 then
        self.mode = "list"
        self.message = "Zurueck zur Liste."
        return true
      elseif rel <= 23 then
        local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
        if message and (message.status == "draft" or message.folder == "drafts") then
          return self:begin_compose(message)
        end
        return self:archive_current()
      elseif rel <= 34 then
        local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
        if message and (message.status == "draft" or message.folder == "drafts") then
          self.compose = {
            id = message.id,
            recipient = message.recipient,
            recipient_label = message.recipient,
            subject = message.subject,
            text = message.text,
          }
          return self:save_compose(false)
        end
      end
      return self:delete_current()
    elseif self.mode == "pick" then
      if rel <= 16 then
        return self:select_contact()
      elseif rel <= 26 then
        return self:prompt_contact_search()
      elseif rel <= 38 then
        return self:select_manual_recipient()
      end
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    elseif self.mode == "compose_action" then
      if rel <= 10 then
        return self:save_compose(false)
      elseif rel <= 30 then
        return self:save_compose(true)
      elseif rel <= 44 then
        return self:prompt_subject_text()
      end
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    end

    if rel <= 8 then
      return self:begin_compose()
    elseif rel <= 18 then
      return self:prompt_search()
    elseif rel <= 32 then
      return self:open_selected()
    elseif rel <= 43 then
      return self:archive_current()
    end
    return self:delete_current()
  end

  function self:handle_event(event, rect)
    if event[1] == "char" and self.mode == "list" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      if self.mode == "detail" then
        return self:handle_detail_key(event[2], rect)
      elseif self.mode == "pick" then
        return self:handle_pick_key(event[2], rect)
      elseif self.mode == "compose_action" then
        return self:handle_compose_action_key(event[2])
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick" then
        return self:contact_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y == rect.y + 1 and self.mode == "list" then
        return self:click_tabs(x, rect)
      end
      if y == rect.y + 2 and self.mode == "list" then
        return self:prompt_search()
      end
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if x >= rect.x + rect.w - 2 then
        if self.mode == "detail" then
          return self:detail_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        elseif self.mode == "pick" then
          return self:contact_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        end
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      end
      if self.mode == "detail" then
        return self:detail_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      elseif self.mode == "pick" then
        local row = y - rect.y - 1
        if row >= 1 and row <= self:contact_visible_rows(rect) then
          local index = self.contact_scroll + row
          if self:contacts()[index] then
            self.contact_selected = index
            return self:select_contact()
          end
        end
        return true
      elseif self.mode == "compose_action" then
        return true
      end
      local row = y - rect.y - 2
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:messages()[index] then
          self.selected = index
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return shadownet_messages
]],
  },
  {
    path = "apps/companies.lua",
    content = [[
local companies_app = {}

local edit_fields = {
  { key = "name", label = "Firmenname", required = true },
  { key = "short_description", label = "Kurzbeschreibung" },
  { key = "long_description", label = "Ausfuehrliche Beschreibung" },
  { key = "owner", label = "Eigentuemer (Kontakt, ID oder ShadowNet-ID)" },
  { key = "faction_id", label = "Fraktion (optional: Name oder ID)" },
  { key = "founded_at", label = "Gruendungsdatum" },
  { key = "status", label = "Status active/inactive" },
  { key = "tags", label = "Tags" },
}

local role_labels = {
  owner = "Eigentuemer",
  director = "Geschaeftsfuehrer",
  manager = "Manager",
  employee = "Mitarbeiter",
  guest = "Gast",
}

local role_aliases = {
  eigentuemer = "owner",
  owner = "owner",
  besitzer = "owner",
  geschaeftsfuehrer = "director",
  geschaeftsfuhrer = "director",
  director = "director",
  ceo = "director",
  manager = "manager",
  mitarbeiter = "employee",
  employee = "employee",
  staff = "employee",
  gast = "guest",
  guest = "guest",
}

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

local function lower(text)
  return string.lower(tostring(text or ""))
end

local function normalize_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function status_label(value)
  if normalize_status(value) == "inactive" then
    return "inaktiv"
  end
  return "aktiv"
end

local function normalize_role(value)
  value = lower(trim(value))
  if value == "" then
    return "employee"
  end
  return role_aliases[value] or value
end

local function role_label(value)
  value = normalize_role(value)
  return role_labels[value] or value
end

local function join_tags(tags)
  if type(tags) ~= "table" then
    return tostring(tags or "")
  end
  return table.concat(tags, ", ")
end

local function split_tags(text)
  local result = {}
  local seen = {}
  for tag in string.gmatch(tostring(text or ""), "([^,;]+)") do
    tag = trim(tag)
    if tag ~= "" then
      local key = lower(tag)
      if not seen[key] then
        seen[key] = true
        table.insert(result, tag)
      end
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function line(text, kind, member_index)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    member_index = member_index,
  }
end

local function wrap_text(text, width)
  local rows = {}
  width = math.max(8, tonumber(width) or 40)
  for raw in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    if raw == "" then
      table.insert(rows, "")
    else
      local current = raw
      while #current > width do
        table.insert(rows, string.sub(current, 1, width))
        current = string.sub(current, width + 1)
      end
      table.insert(rows, current)
    end
  end
  if #rows == 0 then
    table.insert(rows, "")
  end
  return rows
end

local function contact_shadow_id(contact)
  if not contact then
    return ""
  end
  if trim(contact.shadownet_id) ~= "" then
    return trim(contact.shadownet_id)
  elseif trim(contact.shadownet_name) ~= "" then
    return trim(contact.shadownet_name)
  end
  return trim(contact.id)
end

local function contact_label(contact)
  if not contact then
    return "Unbekannt"
  end
  local label = trim(contact.name)
  if label == "" then
    label = trim(contact.id)
  end
  local shadow_id = contact_shadow_id(contact)
  if shadow_id ~= "" then
    label = label .. " [" .. shadow_id .. "]"
  end
  if trim(contact.shadownet_name) ~= "" then
    label = label .. " (" .. trim(contact.shadownet_name) .. ")"
  end
  return label
end

function companies_app.create(api)
  local self = {
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    contact_selected = 1,
    contact_scroll = 0,
    query = "",
    contact_query = "",
    current_id = nil,
    selected_member = 1,
    confirm_delete = nil,
    pending_member_action = nil,
    message = "N Neu  S Suche  Enter Details  E Edit  D Loeschen",
    skip_window_clear = true,
    detail_visible = {},
  }

  local function theme()
    return api.getTheme()
  end

  function self:shadow_time()
    local date = api.getMinecraftDate and api.getMinecraftDate() or nil
    local date_text = date and date.text or "Tag 0"
    local time_text = "00:00"
    if textutils and textutils.formatTime and os.time then
      local ok, value = pcall(function()
        return textutils.formatTime(os.time(), true)
      end)
      if ok and value then
        time_text = tostring(value)
      end
    end
    return tostring(date_text) .. " " .. tostring(time_text)
  end

  function self:contacts()
    if self.contact_query ~= "" and api.searchContacts then
      return api.searchContacts(self.contact_query)
    end
    return api.listContacts and api.listContacts() or {}
  end

  function self:all_contacts()
    return api.listContacts and api.listContacts() or {}
  end

  function self:resolve_contact(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, contact in ipairs(self:all_contacts()) do
      local candidates = {
        contact.id,
        contact.name,
        contact.nickname,
        contact.shadownet_id,
        contact.shadownet_name,
      }
      for _, candidate in ipairs(candidates) do
        if lower(trim(candidate)) == needle then
          return contact
        end
      end
    end
    return nil
  end

  function self:contact_for_member(member)
    if type(member) ~= "table" then
      return self:resolve_contact(member)
    end
    return self:resolve_contact(member.contact_id or member.id or "")
  end

  function self:owner_label(company)
    local owner = trim(company and company.owner or "")
    if owner == "" then
      return "-"
    end
    local contact = self:resolve_contact(owner)
    return contact and contact_label(contact) or owner
  end

  function self:member_label(member)
    local contact = self:contact_for_member(member)
    local label = contact and contact_label(contact) or trim(member and member.contact_id or member)
    if label == "" then
      label = "Unbekannt"
    end
    return label
  end

  function self:resolve_faction(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, faction in ipairs(api.listShadowNetFactions and api.listShadowNetFactions() or {}) do
      if lower(trim(faction.id)) == needle or lower(trim(faction.name)) == needle then
        return faction
      end
    end
    return nil
  end

  function self:faction_label(company)
    local faction_id = trim(company and company.faction_id or "")
    if faction_id == "" then
      return "-"
    end
    local faction = self:resolve_faction(faction_id)
    return faction and tostring(faction.name or faction.id) or faction_id
  end

  function self:company_matches(company, query)
    query = lower(trim(query))
    if query == "" then
      return true
    end
    local parts = {
      company.id,
      company.name,
      company.short_description,
      company.long_description,
      company.description,
      self:owner_label(company),
      self:faction_label(company),
      join_tags(company.tags),
    }
    for _, member in ipairs(company.members or {}) do
      table.insert(parts, self:member_label(member))
      table.insert(parts, member.contact_id)
      table.insert(parts, member.role)
    end
    local haystack = lower(table.concat(parts, " "))
    return string.find(haystack, query, 1, true) ~= nil
  end

  function self:companies()
    local result = {}
    for _, company in ipairs(api.listShadowNetCompanies and api.listShadowNetCompanies() or {}) do
      if self:company_matches(company, self.query) then
        table.insert(result, company)
      end
    end
    table.sort(result, function(a, b)
      local left = lower(a.name or a.id)
      local right = lower(b.name or b.id)
      if left == right then
        return tostring(a.id or "") < tostring(b.id or "")
      end
      return left < right
    end)
    return result
  end

  function self:selected_company()
    self:clamp()
    return self:companies()[self.selected]
  end

  function self:current_company()
    return api.getShadowNetCompany and api.getShadowNetCompany(self.current_id or "") or nil
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:companies() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:companies()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
    local visible = self:visible_rows(rect)
    if count > 0 then
      if self.selected < self.scroll + 1 then
        self.scroll = self.selected - 1
      elseif self.selected > self.scroll + visible then
        self.scroll = self.selected - visible
      end
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
  end

  function self:scroll_by(delta, rect)
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local companies = self:companies()
    if #companies > 0 then
      local first = self.scroll + 1
      local last = math.min(#companies, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:contact_visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:contact_max_scroll(rect)
    return math.max(0, #self:contacts() - self:contact_visible_rows(rect))
  end

  function self:contact_scroll_by(delta, rect)
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), (tonumber(self.contact_scroll) or 0) + (tonumber(delta) or 0)))
    local contacts = self:contacts()
    if #contacts > 0 then
      local first = self.contact_scroll + 1
      local last = math.min(#contacts, self.contact_scroll + visible)
      self.contact_selected = math.max(first, math.min(last, self.contact_selected))
    else
      self.contact_selected = 1
    end
    return true
  end

  function self:paint_line(rect, y, text, color, bg)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(bg or theme().window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:clear_rect(rect, colorset)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", colorset.text, colorset.window)
    end
  end

  function self:row_text(company, selected)
    local marker = selected and ">" or " "
    local name = trim(company.name) ~= "" and company.name or company.id
    return marker .. " " .. name .. " | " .. self:owner_label(company) .. " | " .. self:faction_label(company) .. " | " .. tostring(#(company.members or {})) .. " | " .. status_label(company.status)
  end

  function self:render_list(rect, colorset)
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local companies = self:companies()
    self:paint_line(rect, rect.y, "Firmen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.query ~= "" and self.query or "-"), colorset.muted, colorset.window)
    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#companies, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local company = companies[index]
      local y = rect.y + 1 + row
      if company then
        self:paint_line(rect, y, self:row_text(company, index == self.selected), index == self.selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #companies == 0 then
      self:paint_line(rect, rect.y + 2, "(keine Firmen)", colorset.muted, colorset.window)
    elseif first > 1 or last < #companies then
      self:paint_line(rect, rect.y, "Firmen  " .. tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#companies), colorset.accent, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "N Neu  S Suche  Enter Details  E Edit  D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:detail_rows(company, rect)
    if not company then
      return { line("Keine Firma ausgewaehlt.", "muted") }
    end
    local rows = {
      line("Firma: " .. tostring(company.name or company.id), "title"),
      line("ID: " .. tostring(company.id or "")),
      line("Eigentuemer: " .. self:owner_label(company)),
      line("Fraktion: " .. self:faction_label(company)),
      line("Gruendung: " .. tostring(company.founded_at or "")),
      line("Status: " .. status_label(company.status)),
      line("Mitglieder: " .. tostring(#(company.members or {}))),
      line("Tags: " .. join_tags(company.tags)),
      line(""),
      line("Kurzbeschreibung", "section"),
      line(tostring(company.short_description or company.description or ""), "muted"),
      line(""),
      line("Beschreibung", "section"),
    }
    for _, item in ipairs(wrap_text(company.long_description or company.description or "", math.max(8, rect and rect.w or 40))) do
      table.insert(rows, line(item))
    end
    table.insert(rows, line(""))
    table.insert(rows, line("Mitglieder", "section"))
    if #(company.members or {}) == 0 then
      table.insert(rows, line("(keine Mitglieder)", "muted"))
    else
      for index, member in ipairs(company.members or {}) do
        local selected = index == (self.selected_member or 1)
        local prefix = selected and ">" or " "
        local contact = self:contact_for_member(member)
        local shadow_id = contact and contact_shadow_id(contact) or trim(member.contact_id)
        local shadow_text = shadow_id ~= "" and (" [" .. shadow_id .. "]") or ""
        table.insert(rows, line(prefix .. " " .. self:member_label(member) .. shadow_text .. " - " .. role_label(member.role), "member", index))
      end
    end
    table.insert(rows, line(""))
    table.insert(rows, line("ShadowNet-Verknuepfungen werden aus den Kontaktfeldern ShadowNet-ID und ShadowNet-Name gelesen.", "muted"))
    return rows
  end

  function self:render_detail(rect, colorset)
    self:clear_rect(rect, colorset)
    local company = self:current_company()
    local rows = self:detail_rows(company, rect)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), tonumber(self.detail_scroll) or 0))
    self.detail_visible = {}
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = colorset.text
      if item and (item.kind == "title" or item.kind == "section") then
        color = colorset.accent
      elseif item and item.kind == "muted" then
        color = colorset.muted
      elseif item and item.kind == "member" and item.member_index == self.selected_member then
        color = colorset.accent
      end
      self.detail_visible[row] = item
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "B Zurueck E Edit A Mitglied R Rolle X Entfernen D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_pick(rect, colorset)
    self:clear_rect(rect, colorset)
    local contacts = self:contacts()
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), tonumber(self.contact_scroll) or 0))
    if self.contact_selected < 1 then
      self.contact_selected = 1
    elseif self.contact_selected > math.max(1, #contacts) then
      self.contact_selected = math.max(1, #contacts)
    end
    self:paint_line(rect, rect.y, "Mitglied aus Kontakte waehlen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.contact_query ~= "" and self.contact_query or "-"), colorset.muted, colorset.window)
    local first = self.contact_scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local contact = contacts[index]
      local y = rect.y + 1 + row
      if contact then
        local marker = index == self.contact_selected and ">" or " "
        self:paint_line(rect, y, marker .. " " .. contact_label(contact), index == self.contact_selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #contacts == 0 then
      self:paint_line(rect, rect.y + 2, "Keine Kontakte vorhanden.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render(rect)
    local colorset = theme()
    if self.mode == "detail" then
      self:render_detail(rect, colorset)
    elseif self.mode == "pick_member" then
      self:render_pick(rect, colorset)
    else
      self:render_list(rect, colorset)
    end
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Firmen suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.mode = "list"
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:prompt_contact_search()
    local ok, value = api.openKeyboard("Kontakte suchen", self.contact_query)
    if ok then
      self.contact_query = trim(value or "")
      self.contact_selected = 1
      self.contact_scroll = 0
      self.message = self.contact_query ~= "" and ("Kontaktsuche: " .. self.contact_query) or "Kontaktsuche geloescht."
    end
    return true
  end

  function self:prompt_company(existing)
    existing = existing or {}
    local payload = {
      id = existing.id,
      members = existing.members or {},
      created_at = existing.created_at,
      founded_at = trim(existing.founded_at or ""),
    }
    if payload.founded_at == "" then
      payload.founded_at = self:shadow_time()
    end
    for _, field in ipairs(edit_fields) do
      local initial
      if field.key == "tags" then
        initial = join_tags(existing.tags)
      elseif field.key == "owner" then
        initial = self:owner_label(existing)
        if initial == "-" then
          initial = ""
        end
      elseif field.key == "faction_id" then
        initial = self:faction_label(existing)
        if initial == "-" then
          initial = ""
        end
      elseif field.key == "status" then
        initial = normalize_status(existing.status or "active")
      else
        initial = tostring(payload[field.key] or existing[field.key] or "")
      end
      local ok, value = api.openKeyboard(field.label, initial)
      if not ok then
        self.message = "Bearbeitung abgebrochen."
        return nil
      end
      value = trim(value or "")
      if field.required and value == "" then
        self.message = field.label .. " fehlt."
        return nil
      end
      if field.key == "tags" then
        payload.tags = split_tags(value)
      elseif field.key == "owner" then
        local contact = value ~= "" and self:resolve_contact(value) or nil
        if value ~= "" and not contact then
          self.message = "Eigentuemer nicht in Kontakte gefunden."
          return nil
        end
        payload.owner = contact and contact.id or ""
      elseif field.key == "faction_id" then
        local faction = value ~= "" and self:resolve_faction(value) or nil
        if value ~= "" and not faction then
          self.message = "Fraktion nicht gefunden."
          return nil
        end
        payload.faction_id = faction and faction.id or ""
      elseif field.key == "status" then
        payload.status = normalize_status(value)
      else
        payload[field.key] = value
      end
    end
    if payload.short_description == "" and payload.long_description ~= "" then
      payload.short_description = string.sub(payload.long_description, 1, 40)
    end
    if payload.owner ~= "" then
      self:add_member_to_payload(payload, payload.owner, "owner")
    end
    return payload
  end

  function self:sync_company_faction(company_id, faction_id)
    company_id = trim(company_id)
    faction_id = trim(faction_id)
    if company_id == "" or not api.listShadowNetFactions or not api.saveShadowNetFaction then
      return true
    end
    for _, faction in ipairs(api.listShadowNetFactions()) do
      local changed = false
      local companies = {}
      local has = false
      for _, current_id in ipairs(faction.companies or {}) do
        current_id = trim(current_id)
        if current_id ~= "" and lower(current_id) ~= lower(company_id) then
          table.insert(companies, current_id)
        elseif lower(current_id) == lower(company_id) then
          has = true
          changed = true
        end
      end
      if trim(faction.id) == faction_id then
        table.insert(companies, company_id)
        changed = changed or not has
      end
      if changed then
        faction.companies = companies
        api.saveShadowNetFaction(faction)
      end
    end
    return true
  end

  function self:add_member_to_payload(payload, contact_id, role)
    payload.members = type(payload.members) == "table" and payload.members or {}
    local key = lower(trim(contact_id))
    if key == "" then
      return false
    end
    for _, member in ipairs(payload.members) do
      if lower(trim(member.contact_id)) == key then
        member.role = normalize_role(role or member.role)
        return true
      end
    end
    table.insert(payload.members, {
      contact_id = trim(contact_id),
      role = normalize_role(role),
    })
    return true
  end

  function self:create_company()
    local payload = self:prompt_company({})
    if not payload then
      return true
    end
    local company, err = api.saveShadowNetCompany(payload)
    if company then
      self:sync_company_faction(company.id, company.faction_id)
      self.query = ""
      self.current_id = company.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.selected_member = 1
      self.message = "Firma erstellt."
      api.notify("Firma erstellt: " .. tostring(company.name))
    else
      self.message = tostring(err or "Firma konnte nicht erstellt werden.")
    end
    return true
  end

  function self:edit_company()
    local company = self.mode == "detail" and self:current_company() or self:selected_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    local payload = self:prompt_company(company)
    if not payload then
      return true
    end
    local saved, err = api.saveShadowNetCompany(payload)
    if saved then
      self:sync_company_faction(saved.id, saved.faction_id)
      self.current_id = saved.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Firma gespeichert."
      api.notify("Firma gespeichert: " .. tostring(saved.name))
    else
      self.message = tostring(err or "Firma konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:open_selected()
    local company = self:selected_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    self.current_id = company.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.selected_member = 1
    self.confirm_delete = nil
    self.message = "Details geoeffnet."
    return true
  end

  function self:delete_company()
    local company = self.mode == "detail" and self:current_company() or self:selected_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= company.id then
      self.confirm_delete = company.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    self:sync_company_faction(company.id, "")
    local ok, err = api.deleteShadowNetCompany(company.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Firma geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Firma konnte nicht geloescht werden.")
    end
    return true
  end

  function self:begin_add_member()
    local company = self:current_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    self.mode = "pick_member"
    self.pending_member_action = "add"
    self.contact_query = ""
    self.contact_selected = 1
    self.contact_scroll = 0
    self.message = "Kontakt als Mitglied waehlen."
    return true
  end

  function self:add_contact_member(contact, role)
    local company = self:current_company()
    if not company or not contact then
      self.message = "Kein Kontakt gewaehlt."
      return true
    end
    local payload = company
    local ok = self:add_member_to_payload(payload, contact.id, role or "employee")
    if not ok then
      self.message = "Kontakt konnte nicht hinzugefuegt werden."
      return true
    end
    local saved, err = api.saveShadowNetCompany(payload)
    if saved then
      self.current_id = saved.id
      self.mode = "detail"
      self.selected_member = #(saved.members or {})
      self.detail_scroll = 0
      self.message = "Mitglied hinzugefuegt."
    else
      self.message = tostring(err or "Mitglied konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:select_member_contact()
    local contact = self:contacts()[self.contact_selected]
    if not contact then
      self.message = "Kein Kontakt vorhanden."
      self.mode = "detail"
      return true
    end
    local ok, role = api.openKeyboard("Rolle", "Mitarbeiter")
    if not ok then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return self:add_contact_member(contact, normalize_role(role))
  end

  function self:change_member_role()
    local company = self:current_company()
    if not company or #(company.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#company.members, tonumber(self.selected_member) or 1))
    local member = company.members[self.selected_member]
    local ok, role = api.openKeyboard("Neue Rolle", role_label(member.role))
    if not ok then
      self.message = "Rollenwechsel abgebrochen."
      return true
    end
    member.role = normalize_role(role)
    local saved, err = api.saveShadowNetCompany(company)
    if saved then
      self.current_id = saved.id
      self.message = "Rolle geaendert."
    else
      self.message = tostring(err or "Rolle konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:remove_member()
    local company = self:current_company()
    if not company or #(company.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#company.members, tonumber(self.selected_member) or 1))
    table.remove(company.members, self.selected_member)
    self.selected_member = math.max(1, math.min(self.selected_member, #(company.members or {})))
    local saved, err = api.saveShadowNetCompany(company)
    if saved then
      self.current_id = saved.id
      self.message = "Mitglied entfernt."
    else
      self.message = tostring(err or "Mitglied konnte nicht entfernt werden.")
    end
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(self:current_company(), rect)
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (tonumber(self.detail_scroll) or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:companies()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      return true
    elseif key == keys.pageUp then
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      return true
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      return self:create_company()
    elseif key == keys.e then
      return self:edit_company()
    elseif key == keys.d then
      return self:delete_company()
    elseif key == keys.s then
      return self:prompt_search()
    elseif key == keys.backspace then
      self.query = string.sub(self.query, 1, -2)
      self.selected = 1
      self.scroll = 0
      return true
    end
    return false
  end

  function self:handle_detail_key(key, rect)
    if key == keys.up then
      return self:detail_scroll_by(-1, rect)
    elseif key == keys.down then
      return self:detail_scroll_by(1, rect)
    elseif key == keys.pageUp then
      return self:detail_scroll_by(-math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.pageDown then
      return self:detail_scroll_by(math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.b or key == keys.left then
      self.mode = "list"
      self.message = "Zurueck zur Firmenliste."
      return true
    elseif key == keys.e then
      return self:edit_company()
    elseif key == keys.d then
      return self:delete_company()
    elseif key == keys.a then
      return self:begin_add_member()
    elseif key == keys.r then
      return self:change_member_role()
    elseif key == keys.x then
      return self:remove_member()
    end
    return false
  end

  function self:handle_pick_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.contact_selected = math.max(1, self.contact_selected - 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.down then
      self.contact_selected = math.min(math.max(1, count), self.contact_selected + 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:contact_scroll_by(-math.max(1, self:contact_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:contact_scroll_by(math.max(1, self:contact_visible_rows(rect) - 1), rect)
    elseif key == keys.enter then
      return self:select_member_contact()
    elseif key == keys.s then
      return self:prompt_contact_search()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return false
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.mode == "detail" then
      if rel <= 10 then
        self.mode = "list"
        self.message = "Zurueck zur Firmenliste."
        return true
      elseif rel <= 18 then
        return self:edit_company()
      elseif rel <= 31 then
        return self:begin_add_member()
      elseif rel <= 39 then
        return self:change_member_role()
      elseif rel <= 51 then
        return self:remove_member()
      end
      return self:delete_company()
    elseif self.mode == "pick_member" then
      if rel <= 16 then
        return self:select_member_contact()
      elseif rel <= 26 then
        return self:prompt_contact_search()
      end
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end

    if rel <= 8 then
      return self:create_company()
    elseif rel <= 18 then
      return self:prompt_search()
    elseif rel <= 34 then
      return self:open_selected()
    elseif rel <= 43 then
      return self:edit_company()
    end
    return self:delete_company()
  end

  function self:handle_event(event, rect)
    if event[1] == "char" and self.mode == "list" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      self.confirm_delete = event[2] == keys.d and self.confirm_delete or nil
      if self.mode == "detail" then
        return self:handle_detail_key(event[2], rect)
      elseif self.mode == "pick_member" then
        return self:handle_pick_key(event[2], rect)
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick_member" then
        return self:contact_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if self.mode == "detail" then
        local row = y - rect.y + 1
        local item = self.detail_visible[row]
        if item and item.member_index then
          self.selected_member = item.member_index
          self.message = "Mitglied gewaehlt: " .. tostring(item.member_index)
          return true
        end
        if x >= rect.x + rect.w - 2 or y >= rect.y + math.floor(rect.h / 2) then
          return self:detail_scroll_by(3, rect)
        end
        return self:detail_scroll_by(-3, rect)
      elseif self.mode == "pick_member" then
        if y == rect.y + 1 then
          return self:prompt_contact_search()
        end
        local row = y - rect.y - 1
        if row >= 1 and row <= self:contact_visible_rows(rect) then
          local index = self.contact_scroll + row
          if self:contacts()[index] then
            self.contact_selected = index
            return self:select_member_contact()
          end
        end
        if x >= rect.x + rect.w - 2 then
          return self:contact_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        end
        return true
      end

      if y == rect.y + 1 then
        return self:prompt_search()
      end
      if x >= rect.x + rect.w - 2 then
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      end
      local row = y - rect.y - 1
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:companies()[index] then
          self.selected = index
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return companies_app
]],
  },
  {
    path = "apps/factions.lua",
    content = [[
local factions_app = {}

local edit_fields = {
  { key = "name", label = "Fraktionsname", required = true },
  { key = "short_description", label = "Kurzbeschreibung" },
  { key = "long_description", label = "Ausfuehrliche Beschreibung" },
  { key = "founder", label = "Gruender (Kontakt, ID oder ShadowNet-ID)" },
  { key = "founded_at", label = "Gruendungsdatum" },
  { key = "status", label = "Status active/inactive" },
  { key = "tags", label = "Tags" },
}

local rank_labels = {
  founder = "Gruender",
  deputy = "Stellvertreter",
  administrator = "Administrator",
  officer = "Offizier",
  member = "Mitglied",
  recruit = "Rekrut",
}

local rank_aliases = {
  gruender = "founder",
  grunder = "founder",
  founder = "founder",
  stellvertreter = "deputy",
  deputy = "deputy",
  administrator = "administrator",
  admin = "administrator",
  offizier = "officer",
  officer = "officer",
  mitglied = "member",
  member = "member",
  rekrut = "recruit",
  recruit = "recruit",
}

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

local function lower(text)
  return string.lower(tostring(text or ""))
end

local function normalize_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function status_label(value)
  if normalize_status(value) == "inactive" then
    return "inaktiv"
  end
  return "aktiv"
end

local function normalize_rank(value)
  value = lower(trim(value))
  if value == "" then
    return "member"
  end
  return rank_aliases[value] or value
end

local function rank_label(value)
  value = normalize_rank(value)
  return rank_labels[value] or value
end

local function join_tags(tags)
  if type(tags) ~= "table" then
    return tostring(tags or "")
  end
  return table.concat(tags, ", ")
end

local function split_tags(text)
  local result = {}
  local seen = {}
  for tag in string.gmatch(tostring(text or ""), "([^,;]+)") do
    tag = trim(tag)
    if tag ~= "" then
      local key = lower(tag)
      if not seen[key] then
        seen[key] = true
        table.insert(result, tag)
      end
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function line(text, kind, index)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    index = index,
  }
end

local function wrap_text(text, width)
  local rows = {}
  width = math.max(8, tonumber(width) or 40)
  for raw in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    if raw == "" then
      table.insert(rows, "")
    else
      local current = raw
      while #current > width do
        table.insert(rows, string.sub(current, 1, width))
        current = string.sub(current, width + 1)
      end
      table.insert(rows, current)
    end
  end
  if #rows == 0 then
    table.insert(rows, "")
  end
  return rows
end

local function contact_shadow_id(contact)
  if not contact then
    return ""
  end
  if trim(contact.shadownet_id) ~= "" then
    return trim(contact.shadownet_id)
  elseif trim(contact.shadownet_name) ~= "" then
    return trim(contact.shadownet_name)
  end
  return trim(contact.id)
end

local function contact_label(contact)
  if not contact then
    return "Unbekannt"
  end
  local label = trim(contact.name)
  if label == "" then
    label = trim(contact.id)
  end
  local shadow_id = contact_shadow_id(contact)
  if shadow_id ~= "" then
    label = label .. " [" .. shadow_id .. "]"
  end
  if trim(contact.shadownet_name) ~= "" then
    label = label .. " (" .. trim(contact.shadownet_name) .. ")"
  end
  return label
end

function factions_app.create(api)
  local self = {
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    contact_selected = 1,
    contact_scroll = 0,
    company_selected = 1,
    company_scroll = 0,
    query = "",
    contact_query = "",
    company_query = "",
    current_id = nil,
    selected_member = 1,
    selected_company = 1,
    confirm_delete = nil,
    message = "N Neu  S Suche  Enter Details  E Edit  D Loeschen",
    skip_window_clear = true,
    detail_visible = {},
  }

  local function theme()
    return api.getTheme()
  end

  function self:shadow_time()
    local date = api.getMinecraftDate and api.getMinecraftDate() or nil
    local date_text = date and date.text or "Tag 0"
    local time_text = "00:00"
    if textutils and textutils.formatTime and os.time then
      local ok, value = pcall(function()
        return textutils.formatTime(os.time(), true)
      end)
      if ok and value then
        time_text = tostring(value)
      end
    end
    return tostring(date_text) .. " " .. tostring(time_text)
  end

  function self:all_contacts()
    return api.listContacts and api.listContacts() or {}
  end

  function self:contacts()
    if self.contact_query ~= "" and api.searchContacts then
      return api.searchContacts(self.contact_query)
    end
    return self:all_contacts()
  end

  function self:all_companies()
    return api.listShadowNetCompanies and api.listShadowNetCompanies() or {}
  end

  function self:companies()
    local result = {}
    local query = lower(trim(self.company_query))
    for _, company in ipairs(self:all_companies()) do
      local haystack = lower(table.concat({
        company.id,
        company.name,
        company.owner,
        company.short_description,
        join_tags(company.tags),
      }, " "))
      if query == "" or string.find(haystack, query, 1, true) then
        table.insert(result, company)
      end
    end
    return result
  end

  function self:resolve_contact(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, contact in ipairs(self:all_contacts()) do
      local candidates = {
        contact.id,
        contact.name,
        contact.nickname,
        contact.shadownet_id,
        contact.shadownet_name,
      }
      for _, candidate in ipairs(candidates) do
        if lower(trim(candidate)) == needle then
          return contact
        end
      end
    end
    return nil
  end

  function self:resolve_company(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, company in ipairs(self:all_companies()) do
      if lower(trim(company.id)) == needle or lower(trim(company.name)) == needle then
        return company
      end
    end
    return nil
  end

  function self:contact_for_member(member)
    if type(member) ~= "table" then
      return self:resolve_contact(member)
    end
    return self:resolve_contact(member.contact_id or member.id or "")
  end

  function self:member_label(member)
    local contact = self:contact_for_member(member)
    local label = contact and contact_label(contact) or trim(member and member.contact_id or member)
    if label == "" then
      label = "Unbekannt"
    end
    return label
  end

  function self:founder_label(faction)
    local founder = trim(faction and faction.founder or "")
    if founder == "" then
      return "-"
    end
    local contact = self:resolve_contact(founder)
    return contact and contact_label(contact) or founder
  end

  function self:company_label(company_or_id)
    local company = type(company_or_id) == "table" and company_or_id or self:resolve_company(company_or_id)
    if not company then
      return trim(company_or_id)
    end
    return tostring(company.name or company.id)
  end

  function self:faction_matches(faction, query)
    query = lower(trim(query))
    if query == "" then
      return true
    end
    local parts = {
      faction.id,
      faction.name,
      faction.short_description,
      faction.long_description,
      faction.description,
      self:founder_label(faction),
      join_tags(faction.tags),
    }
    for _, member in ipairs(faction.members or {}) do
      table.insert(parts, self:member_label(member))
      table.insert(parts, member.contact_id)
      table.insert(parts, member.rank)
    end
    for _, company_id in ipairs(faction.companies or {}) do
      table.insert(parts, self:company_label(company_id))
      table.insert(parts, company_id)
    end
    local haystack = lower(table.concat(parts, " "))
    return string.find(haystack, query, 1, true) ~= nil
  end

  function self:factions()
    local result = {}
    for _, faction in ipairs(api.listShadowNetFactions and api.listShadowNetFactions() or {}) do
      if self:faction_matches(faction, self.query) then
        table.insert(result, faction)
      end
    end
    table.sort(result, function(a, b)
      local left = lower(a.name or a.id)
      local right = lower(b.name or b.id)
      if left == right then
        return tostring(a.id or "") < tostring(b.id or "")
      end
      return left < right
    end)
    return result
  end

  function self:selected_faction()
    self:clamp()
    return self:factions()[self.selected]
  end

  function self:current_faction()
    return api.getShadowNetFaction and api.getShadowNetFaction(self.current_id or "") or nil
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:factions() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:factions()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
    local visible = self:visible_rows(rect)
    if count > 0 then
      if self.selected < self.scroll + 1 then
        self.scroll = self.selected - 1
      elseif self.selected > self.scroll + visible then
        self.scroll = self.selected - visible
      end
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
  end

  function self:scroll_by(delta, rect)
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local factions = self:factions()
    if #factions > 0 then
      local first = self.scroll + 1
      local last = math.min(#factions, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:list_visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:contact_max_scroll(rect)
    return math.max(0, #self:contacts() - self:list_visible_rows(rect))
  end

  function self:company_max_scroll(rect)
    return math.max(0, #self:companies() - self:list_visible_rows(rect))
  end

  function self:contact_scroll_by(delta, rect)
    local visible = self:list_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), (tonumber(self.contact_scroll) or 0) + (tonumber(delta) or 0)))
    local contacts = self:contacts()
    if #contacts > 0 then
      local first = self.contact_scroll + 1
      local last = math.min(#contacts, self.contact_scroll + visible)
      self.contact_selected = math.max(first, math.min(last, self.contact_selected))
    else
      self.contact_selected = 1
    end
    return true
  end

  function self:company_scroll_by(delta, rect)
    local visible = self:list_visible_rows(rect)
    self.company_scroll = math.max(0, math.min(self:company_max_scroll(rect), (tonumber(self.company_scroll) or 0) + (tonumber(delta) or 0)))
    local companies = self:companies()
    if #companies > 0 then
      local first = self.company_scroll + 1
      local last = math.min(#companies, self.company_scroll + visible)
      self.company_selected = math.max(first, math.min(last, self.company_selected))
    else
      self.company_selected = 1
    end
    return true
  end

  function self:paint_line(rect, y, text, color, bg)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(bg or theme().window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:clear_rect(rect, colorset)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", colorset.text, colorset.window)
    end
  end

  function self:row_text(faction, selected)
    local marker = selected and ">" or " "
    local name = trim(faction.name) ~= "" and faction.name or faction.id
    return marker .. " " .. name .. " | " .. self:founder_label(faction) .. " | M:" .. tostring(#(faction.members or {})) .. " | F:" .. tostring(#(faction.companies or {})) .. " | " .. status_label(faction.status)
  end

  function self:render_list(rect, colorset)
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local factions = self:factions()
    self:paint_line(rect, rect.y, "Fraktionen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.query ~= "" and self.query or "-"), colorset.muted, colorset.window)
    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#factions, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local faction = factions[index]
      local y = rect.y + 1 + row
      if faction then
        self:paint_line(rect, y, self:row_text(faction, index == self.selected), index == self.selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #factions == 0 then
      self:paint_line(rect, rect.y + 2, "(keine Fraktionen)", colorset.muted, colorset.window)
    elseif first > 1 or last < #factions then
      self:paint_line(rect, rect.y, "Fraktionen  " .. tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#factions), colorset.accent, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "N Neu  S Suche  Enter Details  E Edit  D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:detail_rows(faction, rect)
    if not faction then
      return { line("Keine Fraktion ausgewaehlt.", "muted") }
    end
    local rows = {
      line("Fraktion: " .. tostring(faction.name or faction.id), "title"),
      line("ID: " .. tostring(faction.id or "")),
      line("Gruender: " .. self:founder_label(faction)),
      line("Gruendung: " .. tostring(faction.founded_at or "")),
      line("Status: " .. status_label(faction.status)),
      line("Mitglieder: " .. tostring(#(faction.members or {}))),
      line("Firmen: " .. tostring(#(faction.companies or {}))),
      line("Tags: " .. join_tags(faction.tags)),
      line(""),
      line("Kurzbeschreibung", "section"),
      line(tostring(faction.short_description or faction.description or ""), "muted"),
      line(""),
      line("Beschreibung", "section"),
    }
    for _, item in ipairs(wrap_text(faction.long_description or faction.description or "", math.max(8, rect and rect.w or 40))) do
      table.insert(rows, line(item))
    end
    table.insert(rows, line(""))
    table.insert(rows, line("Mitglieder", "section"))
    if #(faction.members or {}) == 0 then
      table.insert(rows, line("(keine Mitglieder)", "muted"))
    else
      for index, member in ipairs(faction.members or {}) do
        local selected = index == (self.selected_member or 1)
        local prefix = selected and ">" or " "
        local contact = self:contact_for_member(member)
        local shadow_id = contact and contact_shadow_id(contact) or trim(member.contact_id)
        local shadow_text = shadow_id ~= "" and (" [" .. shadow_id .. "]") or ""
        table.insert(rows, line(prefix .. " " .. self:member_label(member) .. shadow_text .. " - " .. rank_label(member.rank), "member", index))
      end
    end
    table.insert(rows, line(""))
    table.insert(rows, line("Firmen", "section"))
    if #(faction.companies or {}) == 0 then
      table.insert(rows, line("(keine Firmen)", "muted"))
    else
      for index, company_id in ipairs(faction.companies or {}) do
        local selected = index == (self.selected_company or 1)
        local prefix = selected and ">" or " "
        local company = self:resolve_company(company_id)
        local extra = ""
        if company and trim(company.faction_id) ~= trim(faction.id) then
          extra = " (!)"
        end
        table.insert(rows, line(prefix .. " " .. self:company_label(company_id) .. extra, "company", index))
      end
    end
    table.insert(rows, line(""))
    table.insert(rows, line("ShadowNet-Verknuepfungen werden aus Kontakten und Firmen gelesen.", "muted"))
    return rows
  end

  function self:render_detail(rect, colorset)
    self:clear_rect(rect, colorset)
    local faction = self:current_faction()
    local rows = self:detail_rows(faction, rect)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), tonumber(self.detail_scroll) or 0))
    self.detail_visible = {}
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = colorset.text
      if item and (item.kind == "title" or item.kind == "section") then
        color = colorset.accent
      elseif item and item.kind == "muted" then
        color = colorset.muted
      elseif item and item.kind == "member" and item.index == self.selected_member then
        color = colorset.accent
      elseif item and item.kind == "company" and item.index == self.selected_company then
        color = colorset.accent
      end
      self.detail_visible[row] = item
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "B Zurueck E Edit A Mitglied R Rang X Weg C Firma V Weg D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_pick_contacts(rect, colorset)
    self:clear_rect(rect, colorset)
    local contacts = self:contacts()
    local visible = self:list_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), tonumber(self.contact_scroll) or 0))
    self:paint_line(rect, rect.y, "Mitglied aus Kontakte waehlen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.contact_query ~= "" and self.contact_query or "-"), colorset.muted, colorset.window)
    local first = self.contact_scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local contact = contacts[index]
      local y = rect.y + 1 + row
      if contact then
        local marker = index == self.contact_selected and ">" or " "
        self:paint_line(rect, y, marker .. " " .. contact_label(contact), index == self.contact_selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #contacts == 0 then
      self:paint_line(rect, rect.y + 2, "Keine Kontakte vorhanden.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_pick_companies(rect, colorset)
    self:clear_rect(rect, colorset)
    local companies = self:companies()
    local visible = self:list_visible_rows(rect)
    self.company_scroll = math.max(0, math.min(self:company_max_scroll(rect), tonumber(self.company_scroll) or 0))
    self:paint_line(rect, rect.y, "Firma zuordnen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.company_query ~= "" and self.company_query or "-"), colorset.muted, colorset.window)
    local first = self.company_scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local company = companies[index]
      local y = rect.y + 1 + row
      if company then
        local marker = index == self.company_selected and ">" or " "
        local assigned = trim(company.faction_id) ~= "" and (" [" .. trim(company.faction_id) .. "]") or ""
        self:paint_line(rect, y, marker .. " " .. self:company_label(company) .. assigned, index == self.company_selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #companies == 0 then
      self:paint_line(rect, rect.y + 2, "Keine Firmen vorhanden.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render(rect)
    local colorset = theme()
    if self.mode == "detail" then
      self:render_detail(rect, colorset)
    elseif self.mode == "pick_member" then
      self:render_pick_contacts(rect, colorset)
    elseif self.mode == "pick_company" then
      self:render_pick_companies(rect, colorset)
    else
      self:render_list(rect, colorset)
    end
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Fraktionen suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.mode = "list"
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:prompt_contact_search()
    local ok, value = api.openKeyboard("Kontakte suchen", self.contact_query)
    if ok then
      self.contact_query = trim(value or "")
      self.contact_selected = 1
      self.contact_scroll = 0
      self.message = self.contact_query ~= "" and ("Kontaktsuche: " .. self.contact_query) or "Kontaktsuche geloescht."
    end
    return true
  end

  function self:prompt_company_search()
    local ok, value = api.openKeyboard("Firmen suchen", self.company_query)
    if ok then
      self.company_query = trim(value or "")
      self.company_selected = 1
      self.company_scroll = 0
      self.message = self.company_query ~= "" and ("Firmensuche: " .. self.company_query) or "Firmensuche geloescht."
    end
    return true
  end

  function self:add_member_to_payload(payload, contact_id, rank)
    payload.members = type(payload.members) == "table" and payload.members or {}
    local key = lower(trim(contact_id))
    if key == "" then
      return false
    end
    for _, member in ipairs(payload.members) do
      if lower(trim(member.contact_id)) == key then
        member.rank = normalize_rank(rank or member.rank)
        return true
      end
    end
    table.insert(payload.members, {
      contact_id = trim(contact_id),
      rank = normalize_rank(rank),
    })
    return true
  end

  function self:prompt_faction(existing)
    existing = existing or {}
    local payload = {
      id = existing.id,
      members = existing.members or {},
      companies = existing.companies or {},
      ranks = existing.ranks,
      created_at = existing.created_at,
      founded_at = trim(existing.founded_at or ""),
    }
    if payload.founded_at == "" then
      payload.founded_at = self:shadow_time()
    end
    for _, field in ipairs(edit_fields) do
      local initial
      if field.key == "tags" then
        initial = join_tags(existing.tags)
      elseif field.key == "founder" then
        initial = self:founder_label(existing)
        if initial == "-" then
          initial = ""
        end
      elseif field.key == "status" then
        initial = normalize_status(existing.status or "active")
      else
        initial = tostring(payload[field.key] or existing[field.key] or "")
      end
      local ok, value = api.openKeyboard(field.label, initial)
      if not ok then
        self.message = "Bearbeitung abgebrochen."
        return nil
      end
      value = trim(value or "")
      if field.required and value == "" then
        self.message = field.label .. " fehlt."
        return nil
      end
      if field.key == "tags" then
        payload.tags = split_tags(value)
      elseif field.key == "founder" then
        local contact = value ~= "" and self:resolve_contact(value) or nil
        if value ~= "" and not contact then
          self.message = "Gruender nicht in Kontakte gefunden."
          return nil
        end
        payload.founder = contact and contact.id or ""
      elseif field.key == "status" then
        payload.status = normalize_status(value)
      else
        payload[field.key] = value
      end
    end
    if payload.short_description == "" and payload.long_description ~= "" then
      payload.short_description = string.sub(payload.long_description, 1, 40)
    end
    if payload.founder ~= "" then
      self:add_member_to_payload(payload, payload.founder, "founder")
    end
    return payload
  end

  function self:create_faction()
    local payload = self:prompt_faction({})
    if not payload then
      return true
    end
    local faction, err = api.saveShadowNetFaction(payload)
    if faction then
      self.query = ""
      self.current_id = faction.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.selected_member = 1
      self.selected_company = 1
      self.message = "Fraktion erstellt."
      api.notify("Fraktion erstellt: " .. tostring(faction.name))
    else
      self.message = tostring(err or "Fraktion konnte nicht erstellt werden.")
    end
    return true
  end

  function self:edit_faction()
    local faction = self.mode == "detail" and self:current_faction() or self:selected_faction()
    if not faction then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    local payload = self:prompt_faction(faction)
    if not payload then
      return true
    end
    local saved, err = api.saveShadowNetFaction(payload)
    if saved then
      self.current_id = saved.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Fraktion gespeichert."
      api.notify("Fraktion gespeichert: " .. tostring(saved.name))
    else
      self.message = tostring(err or "Fraktion konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:open_selected()
    local faction = self:selected_faction()
    if not faction then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    self.current_id = faction.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.selected_member = 1
    self.selected_company = 1
    self.confirm_delete = nil
    self.message = "Details geoeffnet."
    return true
  end

  function self:delete_faction()
    local faction = self.mode == "detail" and self:current_faction() or self:selected_faction()
    if not faction then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= faction.id then
      self.confirm_delete = faction.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    for _, company_id in ipairs(faction.companies or {}) do
      local company = api.getShadowNetCompany and api.getShadowNetCompany(company_id) or nil
      if company and trim(company.faction_id) == trim(faction.id) then
        company.faction_id = ""
        api.saveShadowNetCompany(company)
      end
    end
    local ok, err = api.deleteShadowNetFaction(faction.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Fraktion geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Fraktion konnte nicht geloescht werden.")
    end
    return true
  end

  function self:begin_add_member()
    if not self:current_faction() then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    self.mode = "pick_member"
    self.contact_query = ""
    self.contact_selected = 1
    self.contact_scroll = 0
    self.message = "Kontakt als Mitglied waehlen."
    return true
  end

  function self:add_contact_member(contact, rank)
    local faction = self:current_faction()
    if not faction or not contact then
      self.message = "Kein Kontakt gewaehlt."
      return true
    end
    self:add_member_to_payload(faction, contact.id, rank or "member")
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      self.current_id = saved.id
      self.mode = "detail"
      self.selected_member = #(saved.members or {})
      self.detail_scroll = 0
      self.message = "Mitglied hinzugefuegt."
    else
      self.message = tostring(err or "Mitglied konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:select_member_contact()
    local contact = self:contacts()[self.contact_selected]
    if not contact then
      self.message = "Kein Kontakt vorhanden."
      self.mode = "detail"
      return true
    end
    local ok, rank = api.openKeyboard("Rang", "Mitglied")
    if not ok then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return self:add_contact_member(contact, normalize_rank(rank))
  end

  function self:change_member_rank()
    local faction = self:current_faction()
    if not faction or #(faction.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#faction.members, tonumber(self.selected_member) or 1))
    local member = faction.members[self.selected_member]
    local ok, rank = api.openKeyboard("Neuer Rang", rank_label(member.rank))
    if not ok then
      self.message = "Rangwechsel abgebrochen."
      return true
    end
    member.rank = normalize_rank(rank)
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      self.current_id = saved.id
      self.message = "Rang geaendert."
    else
      self.message = tostring(err or "Rang konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:remove_member()
    local faction = self:current_faction()
    if not faction or #(faction.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#faction.members, tonumber(self.selected_member) or 1))
    table.remove(faction.members, self.selected_member)
    self.selected_member = math.max(1, math.min(self.selected_member, #(faction.members or {})))
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      self.current_id = saved.id
      self.message = "Mitglied entfernt."
    else
      self.message = tostring(err or "Mitglied konnte nicht entfernt werden.")
    end
    return true
  end

  function self:begin_add_company()
    if not self:current_faction() then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    self.mode = "pick_company"
    self.company_query = ""
    self.company_selected = 1
    self.company_scroll = 0
    self.message = "Firma waehlen."
    return true
  end

  function self:remove_company_from_faction_payload(faction, company_id)
    local result = {}
    local removed = false
    for _, current_id in ipairs(faction.companies or {}) do
      if lower(trim(current_id)) == lower(trim(company_id)) then
        removed = true
      elseif trim(current_id) ~= "" then
        table.insert(result, trim(current_id))
      end
    end
    faction.companies = result
    return removed
  end

  function self:assign_company(company)
    local faction = self:current_faction()
    if not faction or not company then
      self.message = "Keine Firma gewaehlt."
      return true
    end
    local company_id = trim(company.id)
    for _, other in ipairs(api.listShadowNetFactions and api.listShadowNetFactions() or {}) do
      local changed = self:remove_company_from_faction_payload(other, company_id)
      if trim(other.id) == trim(faction.id) then
        local exists = false
        for _, current_id in ipairs(other.companies or {}) do
          if lower(trim(current_id)) == lower(company_id) then
            exists = true
          end
        end
        if not exists then
          table.insert(other.companies, company_id)
          changed = true
        end
      end
      if changed then
        api.saveShadowNetFaction(other)
      end
    end
    company.faction_id = faction.id
    api.saveShadowNetCompany(company)
    self.mode = "detail"
    self.current_id = faction.id
    local saved_faction = api.getShadowNetFaction and api.getShadowNetFaction(faction.id) or nil
    self.selected_company = #(saved_faction and saved_faction.companies or {})
    self.message = "Firma zugeordnet."
    return true
  end

  function self:select_company()
    local company = self:companies()[self.company_selected]
    if not company then
      self.message = "Keine Firma vorhanden."
      self.mode = "detail"
      return true
    end
    return self:assign_company(company)
  end

  function self:remove_company()
    local faction = self:current_faction()
    if not faction or #(faction.companies or {}) == 0 then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    self.selected_company = math.max(1, math.min(#faction.companies, tonumber(self.selected_company) or 1))
    local company_id = faction.companies[self.selected_company]
    self:remove_company_from_faction_payload(faction, company_id)
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      local company = api.getShadowNetCompany and api.getShadowNetCompany(company_id) or nil
      if company and trim(company.faction_id) == trim(faction.id) then
        company.faction_id = ""
        api.saveShadowNetCompany(company)
      end
      self.current_id = saved.id
      self.selected_company = math.max(1, math.min(self.selected_company, #(saved.companies or {})))
      self.message = "Firma entfernt."
    else
      self.message = tostring(err or "Firma konnte nicht entfernt werden.")
    end
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(self:current_faction(), rect)
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (tonumber(self.detail_scroll) or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:factions()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      return true
    elseif key == keys.pageUp then
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      return true
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      return self:create_faction()
    elseif key == keys.e then
      return self:edit_faction()
    elseif key == keys.d then
      return self:delete_faction()
    elseif key == keys.s then
      return self:prompt_search()
    elseif key == keys.backspace then
      self.query = string.sub(self.query, 1, -2)
      self.selected = 1
      self.scroll = 0
      return true
    end
    return false
  end

  function self:handle_detail_key(key, rect)
    if key == keys.up then
      return self:detail_scroll_by(-1, rect)
    elseif key == keys.down then
      return self:detail_scroll_by(1, rect)
    elseif key == keys.pageUp then
      return self:detail_scroll_by(-math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.pageDown then
      return self:detail_scroll_by(math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.b or key == keys.left then
      self.mode = "list"
      self.message = "Zurueck zur Fraktionsliste."
      return true
    elseif key == keys.e then
      return self:edit_faction()
    elseif key == keys.d then
      return self:delete_faction()
    elseif key == keys.a then
      return self:begin_add_member()
    elseif key == keys.r then
      return self:change_member_rank()
    elseif key == keys.x then
      return self:remove_member()
    elseif key == keys.c then
      return self:begin_add_company()
    elseif key == keys.v then
      return self:remove_company()
    end
    return false
  end

  function self:handle_pick_member_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.contact_selected = math.max(1, self.contact_selected - 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.down then
      self.contact_selected = math.min(math.max(1, count), self.contact_selected + 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:contact_scroll_by(-math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:contact_scroll_by(math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.enter then
      return self:select_member_contact()
    elseif key == keys.s then
      return self:prompt_contact_search()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return false
  end

  function self:handle_pick_company_key(key, rect)
    local count = #self:companies()
    if key == keys.up then
      self.company_selected = math.max(1, self.company_selected - 1)
      return self:company_scroll_by(0, rect)
    elseif key == keys.down then
      self.company_selected = math.min(math.max(1, count), self.company_selected + 1)
      return self:company_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:company_scroll_by(-math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:company_scroll_by(math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.enter then
      return self:select_company()
    elseif key == keys.s then
      return self:prompt_company_search()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "detail"
      self.message = "Firmen-Auswahl abgebrochen."
      return true
    end
    return false
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.mode == "detail" then
      if rel <= 10 then
        self.mode = "list"
        self.message = "Zurueck zur Fraktionsliste."
        return true
      elseif rel <= 18 then
        return self:edit_faction()
      elseif rel <= 31 then
        return self:begin_add_member()
      elseif rel <= 39 then
        return self:change_member_rank()
      elseif rel <= 45 then
        return self:remove_member()
      elseif rel <= 53 then
        return self:begin_add_company()
      elseif rel <= 59 then
        return self:remove_company()
      end
      return self:delete_faction()
    elseif self.mode == "pick_member" then
      if rel <= 16 then
        return self:select_member_contact()
      elseif rel <= 26 then
        return self:prompt_contact_search()
      end
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    elseif self.mode == "pick_company" then
      if rel <= 16 then
        return self:select_company()
      elseif rel <= 26 then
        return self:prompt_company_search()
      end
      self.mode = "detail"
      self.message = "Firmen-Auswahl abgebrochen."
      return true
    end

    if rel <= 8 then
      return self:create_faction()
    elseif rel <= 18 then
      return self:prompt_search()
    elseif rel <= 34 then
      return self:open_selected()
    elseif rel <= 43 then
      return self:edit_faction()
    end
    return self:delete_faction()
  end

  function self:handle_event(event, rect)
    if event[1] == "char" and self.mode == "list" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      self.confirm_delete = event[2] == keys.d and self.confirm_delete or nil
      if self.mode == "detail" then
        return self:handle_detail_key(event[2], rect)
      elseif self.mode == "pick_member" then
        return self:handle_pick_member_key(event[2], rect)
      elseif self.mode == "pick_company" then
        return self:handle_pick_company_key(event[2], rect)
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick_member" then
        return self:contact_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick_company" then
        return self:company_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if self.mode == "detail" then
        local row = y - rect.y + 1
        local item = self.detail_visible[row]
        if item and item.kind == "member" and item.index then
          self.selected_member = item.index
          self.message = "Mitglied gewaehlt: " .. tostring(item.index)
          return true
        elseif item and item.kind == "company" and item.index then
          self.selected_company = item.index
          self.message = "Firma gewaehlt: " .. tostring(item.index)
          return true
        end
        if x >= rect.x + rect.w - 2 or y >= rect.y + math.floor(rect.h / 2) then
          return self:detail_scroll_by(3, rect)
        end
        return self:detail_scroll_by(-3, rect)
      elseif self.mode == "pick_member" then
        if y == rect.y + 1 then
          return self:prompt_contact_search()
        end
        local row = y - rect.y - 1
        if row >= 1 and row <= self:list_visible_rows(rect) then
          local index = self.contact_scroll + row
          if self:contacts()[index] then
            self.contact_selected = index
            return self:select_member_contact()
          end
        end
        if x >= rect.x + rect.w - 2 then
          return self:contact_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        end
        return true
      elseif self.mode == "pick_company" then
        if y == rect.y + 1 then
          return self:prompt_company_search()
        end
        local row = y - rect.y - 1
        if row >= 1 and row <= self:list_visible_rows(rect) then
          local index = self.company_scroll + row
          if self:companies()[index] then
            self.company_selected = index
            return self:select_company()
          end
        end
        if x >= rect.x + rect.w - 2 then
          return self:company_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        end
        return true
      end

      if y == rect.y + 1 then
        return self:prompt_search()
      end
      if x >= rect.x + rect.w - 2 then
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      end
      local row = y - rect.y - 1
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:factions()[index] then
          self.selected = index
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return factions_app
]],
  },
  {
    path = "apps/package_manager.lua",
    content = [[
local package_manager_app = {}

function package_manager_app.create(api)
  local self = {
    mode = "store",
    selected = 1,
    message = "Paketmanager bereit.",
  }

  function self:items()
    if self.mode == "apps" then
      return api.listInstalledApps()
    elseif self.mode == "plugins" then
      return api.listPlugins()
    end
    return api.listStorePackages()
  end

  function self:render(rect)
    local theme = api.getTheme()
    local title = "Pakete"
    if self.mode == "apps" then
      title = "Apps"
    elseif self.mode == "plugins" then
      title = "Plugins"
    end

    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(title .. "  [S] Store  [A] Apps  [P] Plugins", 1, rect.w))

    local items = self:items()
    local max_rows = rect.h - 3
    for index = 1, math.min(#items, max_rows) do
      local item = items[index]
      local marker = index == self.selected and ">" or " "
      local state = ""
      if self.mode == "store" then
        state = item.installed and "installiert" or "verfuegbar"
      elseif self.mode == "apps" then
        state = item.active and "aktiv" or "inaktiv"
      else
        state = item.active and "aktiv" or "inaktiv"
      end
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. item.id .. " - " .. item.name .. " [" .. state .. "]", 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("Enter Aktion, hoch/runter Auswahl", 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:run_action()
    local item = self:items()[self.selected]
    if not item then
      return
    end
    if self.mode == "store" then
      if item.installed then
        local ok, err = api.removePackage(item.id)
        self.message = ok and ("Entfernt: " .. item.id) or tostring(err)
      else
        local ok, err = api.installPackage(item.id)
        self.message = ok and ("Installiert: " .. item.id) or tostring(err)
      end
    elseif self.mode == "apps" then
      local ok, err
      if item.active then
        ok, err = api.disableApp(item.id)
      else
        ok, err = api.enableApp(item.id)
      end
      self.message = ok and ("App geaendert: " .. item.id) or tostring(err)
    elseif self.mode == "plugins" then
      local ok, err
      if item.active then
        ok, err = api.disablePlugin(item.id)
      else
        ok, err = api.enablePlugin(item.id)
      end
      self.message = ok and ("Plugin geaendert: " .. item.id) or tostring(err)
    end
  end

  function self:set_mode(mode)
    self.mode = mode
    self.selected = 1
  end

  function self:handle_event(event)
    if event[1] == "key" then
      if event[2] == keys.s then
        self:set_mode("store")
        return true
      elseif event[2] == keys.a then
        self:set_mode("apps")
        return true
      elseif event[2] == keys.p then
        self:set_mode("plugins")
        return true
      elseif event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #self:items()), self.selected + 1)
        return true
      elseif event[2] == keys.enter then
        self:run_action()
        return true
      end
    elseif event[1] == "mouse_click" then
      local y = event[4]
      self.selected = math.max(1, y - 1)
      self:run_action()
      return true
    end
    return false
  end

  return self
end

return package_manager_app
]],
  },
  {
    path = "apps/notes.lua",
    content = [[
local notes = {}

local function sanitize_name(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  text = string.gsub(text, "[^%w%._%- ]", "_")
  text = string.gsub(text, "%s+", "_")
  if text == "" then
    text = "notiz"
  end
  return string.sub(text, 1, 24)
end

function notes.create(api)
  local self = {
    dir = api.path("data/notes"),
    mode = "list",
    selected = 1,
    current_path = nil,
    buffer = "",
    message = "N neue Notiz, Enter bearbeiten, D loeschen.",
  }

  function self:ensure()
    local data_dir = api.path("data")
    if not fs.exists(data_dir) then
      fs.makeDir(data_dir)
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:list_notes()
    self:ensure()
    local result = {}
    for _, name in ipairs(fs.list(self.dir)) do
      local path = fs.combine(self.dir, name)
      if not fs.isDir(path) and string.sub(name, -4) == ".txt" then
        table.insert(result, {
          name = name,
          path = path,
        })
      end
    end
    table.sort(result, function(a, b)
      return a.name < b.name
    end)
    return result
  end

  function self:read_file(path)
    local handle = fs.open(path, "r")
    if not handle then
      return ""
    end
    local content = handle.readAll() or ""
    handle.close()
    return content
  end

  function self:write_file(path, content)
    local handle = fs.open(path, "w")
    if not handle then
      return false
    end
    handle.write(content or "")
    handle.close()
    return true
  end

  function self:new_note()
    self:ensure()
    local index = #self:list_notes() + 1
    local path
    repeat
      path = fs.combine(self.dir, "notiz_" .. tostring(index) .. ".txt")
      index = index + 1
    until not fs.exists(path)
    self.current_path = path
    self.buffer = ""
    self.mode = "edit"
    self.message = "Neue Notiz. F1 speichert, F2 zurueck."
    return true
  end

  function self:open_selected()
    local item = self:list_notes()[self.selected]
    if not item then
      self.message = "Keine Notiz ausgewaehlt."
      return true
    end
    self.current_path = item.path
    self.buffer = self:read_file(item.path)
    self.mode = "edit"
    self.message = "Bearbeiten. F1 speichert, F2 zurueck."
    return true
  end

  function self:save_current()
    self:ensure()
    local path = self.current_path
    if not path then
      local first_line = string.match(self.buffer, "([^\n]+)") or "notiz"
      path = fs.combine(self.dir, sanitize_name(first_line) .. ".txt")
      local index = 1
      while fs.exists(path) do
        path = fs.combine(self.dir, sanitize_name(first_line) .. "_" .. tostring(index) .. ".txt")
        index = index + 1
      end
      self.current_path = path
    end
    local ok = self:write_file(path, self.buffer)
    self.message = ok and "Notiz gespeichert." or "Notiz konnte nicht gespeichert werden."
    if ok then
      api.notify("Notiz gespeichert.")
    end
    return true
  end

  function self:delete_selected()
    local item = self:list_notes()[self.selected]
    if not item then
      self.message = "Keine Notiz ausgewaehlt."
      return true
    end
    fs.delete(item.path)
    self.message = "Notiz geloescht: " .. item.name
    self.selected = math.max(1, math.min(self.selected, #self:list_notes()))
    return true
  end

  function self:render_list(rect, theme)
    local items = self:list_notes()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("notes.title", "Notizen"), 1, rect.w))
    for index = 1, math.min(#items, rect.h - 3) do
      local item = items[index]
      local marker = index == self.selected and ">" or " "
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. item.name, 1, rect.w))
    end
    if #items == 0 then
      term.setCursorPos(rect.x, rect.y + 1)
      term.setTextColor(theme.muted)
      term.write("(keine Notizen)")
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("N Neu  Enter Oeffnen  D Loeschen", 1, rect.w))
  end

  function self:render_edit(rect, theme)
    local title = self.current_path and fs.getName(self.current_path) or "Neue Notiz"
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(title, 1, rect.w))
    local lines = {}
    for line in string.gmatch((self.buffer or "") .. "\n", "([^\n]*)\n") do
      table.insert(lines, line)
    end
    for index = 1, math.min(#lines, rect.h - 3) do
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(theme.text)
      term.write(string.sub(lines[index], 1, rect.w))
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("F1 Speichern  F2 Liste  Enter neue Zeile", 1, rect.w))
  end

  function self:render(rect)
    local theme = api.getTheme()
    if self.mode == "edit" then
      self:render_edit(rect, theme)
    else
      self:render_list(rect, theme)
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if self.mode == "edit" then
      if event[1] == "char" then
        self.buffer = self.buffer .. event[2]
        return true
      elseif event[1] == "key" then
        if event[2] == keys.backspace then
          self.buffer = string.sub(self.buffer, 1, -2)
          return true
        elseif event[2] == keys.enter then
          self.buffer = self.buffer .. "\n"
          return true
        elseif event[2] == keys.f1 then
          return self:save_current()
        elseif event[2] == keys.f2 then
          self.mode = "list"
          self.current_path = nil
          self.buffer = ""
          self.message = "Zurueck zur Liste."
          return true
        end
      end
      if event[1] == "mouse_click" and rect and event[4] >= rect.y + 1 and event[4] <= rect.y + rect.h - 3 and api.openKeyboard then
        local ok, value = api.openKeyboard("Notiz", self.buffer)
        if ok then
          self.buffer = value or ""
          self.message = "Text uebernommen. F1 speichert."
        end
        return true
      end
      return false
    end

    if event[1] == "key" then
      local count = #self:list_notes()
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, count), self.selected + 1)
        return true
      elseif event[2] == keys.n then
        return self:new_note()
      elseif event[2] == keys.enter then
        return self:open_selected()
      elseif event[2] == keys.d then
        return self:delete_selected()
      end
      return false
    elseif event[1] == "mouse_click" then
      local row = event[4] - rect.y
      if row >= 1 and row <= #self:list_notes() then
        self.selected = row
        return self:open_selected()
      end
    end
    return false
  end

  return self
end

return notes
]],
  },
  {
    path = "apps/calculator.lua",
    content = [[
local calculator = {}

local function tokenize(input)
  local tokens = {}
  local index = 1
  while index <= #input do
    local char = string.sub(input, index, index)
    if string.match(char, "%s") then
      index = index + 1
    elseif string.match(char, "[%d%.]") then
      local start = index
      index = index + 1
      while index <= #input and string.match(string.sub(input, index, index), "[%d%.]") do
        index = index + 1
      end
      table.insert(tokens, {
        kind = "number",
        value = tonumber(string.sub(input, start, index - 1)),
      })
    elseif string.find("+-*/()", char, 1, true) then
      table.insert(tokens, {
        kind = char,
      })
      index = index + 1
    else
      return nil, "Ungueltiges Zeichen: " .. char
    end
  end
  return tokens
end

local function evaluate(input)
  local tokens, err = tokenize(input)
  if not tokens then
    return nil, err
  end
  local position = 1

  local parse_expr
  local parse_term
  local parse_factor

  local function current()
    return tokens[position]
  end

  local function consume(kind)
    if current() and current().kind == kind then
      position = position + 1
      return true
    end
    return false
  end

  function parse_factor()
    local token = current()
    if not token then
      return nil, "Zahl erwartet."
    end
    if consume("+") then
      return parse_factor()
    end
    if consume("-") then
      local value, factor_err = parse_factor()
      if value == nil then
        return nil, factor_err
      end
      return -value
    end
    if token.kind == "number" then
      position = position + 1
      if token.value == nil then
        return nil, "Ungueltige Zahl."
      end
      return token.value
    end
    if consume("(") then
      local value, expr_err = parse_expr()
      if value == nil then
        return nil, expr_err
      end
      if not consume(")") then
        return nil, "Schliessende Klammer fehlt."
      end
      return value
    end
    return nil, "Zahl oder Klammer erwartet."
  end

  function parse_term()
    local value, factor_err = parse_factor()
    if value == nil then
      return nil, factor_err
    end
    while current() and (current().kind == "*" or current().kind == "/") do
      local op = current().kind
      position = position + 1
      local rhs, rhs_err = parse_factor()
      if rhs == nil then
        return nil, rhs_err
      end
      if op == "*" then
        value = value * rhs
      else
        if rhs == 0 then
          return nil, "Division durch 0."
        end
        value = value / rhs
      end
    end
    return value
  end

  function parse_expr()
    local value, term_err = parse_term()
    if value == nil then
      return nil, term_err
    end
    while current() and (current().kind == "+" or current().kind == "-") do
      local op = current().kind
      position = position + 1
      local rhs, rhs_err = parse_term()
      if rhs == nil then
        return nil, rhs_err
      end
      if op == "+" then
        value = value + rhs
      else
        value = value - rhs
      end
    end
    return value
  end

  local value, parse_err = parse_expr()
  if value == nil then
    return nil, parse_err
  end
  if position <= #tokens then
    return nil, "Unerwarteter Ausdruck."
  end
  return value
end

function calculator.create(api)
  local self = {
    input = "",
    result = "",
    message = "Grundrechenarten: + - * / und Klammern.",
  }

  function self:calculate()
    local value, err = evaluate(self.input)
    if value == nil then
      self.result = "Fehler: " .. tostring(err)
    else
      self.result = tostring(value)
    end
    return true
  end

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Rechner", 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Eingabe: " .. self.input, 1, rect.w))
    term.setCursorPos(rect.x, rect.y + 4)
    term.write(string.sub("Ergebnis: " .. self.result, 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub("Enter berechnet, C loescht, Backspace korrigiert", 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "char" then
      local char = event[2]
      if string.find("0123456789.+-*/() ", char, 1, true) then
        self.input = self.input .. char
        return true
      end
      self.message = "Zeichen nicht erlaubt."
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        return self:calculate()
      elseif event[2] == keys.c then
        self.input = ""
        self.result = ""
        self.message = "Geloescht."
        return true
      end
    elseif event[1] == "mouse_click" and rect and event[4] == rect.y + 2 and api.openKeyboard then
      local ok, value = api.openKeyboard("Rechner", self.input)
      if ok then
        self.input = value or ""
        return self:calculate()
      end
      return true
    end
    return false
  end

  return self
end

return calculator
]],
  },
  {
    path = "apps/games.lua",
    content = [[
local games = {}

function games.create(api)
  local self = {
    selected = 1,
    message = api.t("games.help", "Enter startet das ausgewaehlte Spiel."),
  }

  local function game_list()
    return {
      { id = "snake", name = api.t("app.snake.name", "Snake"), description = "Tastaturspiel" },
    }
  end

  function self:render(rect)
    local theme = api.getTheme()
    local items = game_list()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("games.title", "Spiele"), 1, rect.w))
    for index, item in ipairs(items) do
      if index > rect.h - 3 then
        break
      end
      local marker = index == self.selected and ">" or " "
      term.setCursorPos(rect.x, rect.y + index + 1)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. item.name .. " - " .. item.description, 1, rect.w))
    end
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:launch_selected()
    local item = game_list()[self.selected]
    if item then
      api.launchApp(item.id)
      self.message = "Gestartet: " .. item.name
      return true
    end
    return false
  end

  function self:handle_event(event, rect)
    local items = game_list()
    if event[1] == "key" then
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(#items, self.selected + 1)
        return true
      elseif event[2] == keys.enter then
        return self:launch_selected()
      end
    elseif event[1] == "mouse_click" then
      local row = event[4] - rect.y - 1
      if row >= 1 and row <= #items then
        self.selected = row
        return self:launch_selected()
      end
    end
    return false
  end

  return self
end

return games
]],
  },
  {
    path = "apps/games/snake.lua",
    content = [[
local snake = {}

local dirs = {
  up = { x = 0, y = -1 },
  down = { x = 0, y = 1 },
  left = { x = -1, y = 0 },
  right = { x = 1, y = 0 },
}

local function same(a, b)
  return a.x == b.x and a.y == b.y
end

function snake.create(api)
  local self = {
    board_w = 20,
    board_h = 10,
    direction = "right",
    next_direction = "right",
    body = {},
    food = { x = 8, y = 5 },
    score = 0,
    game_over = false,
    timer = nil,
  }

  function self:on_snake(x, y)
    for _, segment in ipairs(self.body) do
      if segment.x == x and segment.y == y then
        return true
      end
    end
    return false
  end

  function self:place_food()
    for _ = 1, 200 do
      local x = math.random(1, self.board_w)
      local y = math.random(1, self.board_h)
      if not self:on_snake(x, y) then
        self.food = { x = x, y = y }
        return
      end
    end
    self.food = { x = 1, y = 1 }
  end

  function self:reset()
    self.direction = "right"
    self.next_direction = "right"
    self.body = {
      { x = 5, y = 5 },
      { x = 4, y = 5 },
      { x = 3, y = 5 },
    }
    self.score = 0
    self.game_over = false
    self:place_food()
    self.timer = os.startTimer(0.25)
  end

  function self:step()
    if self.game_over then
      return
    end
    local current = dirs[self.direction]
    local wanted = dirs[self.next_direction]
    if not same({ x = current.x + wanted.x, y = current.y + wanted.y }, { x = 0, y = 0 }) then
      self.direction = self.next_direction
    end

    local dir = dirs[self.direction]
    local head = self.body[1]
    local next_head = { x = head.x + dir.x, y = head.y + dir.y }
    if next_head.x < 1 or next_head.x > self.board_w or next_head.y < 1 or next_head.y > self.board_h or self:on_snake(next_head.x, next_head.y) then
      self.game_over = true
      return
    end
    table.insert(self.body, 1, next_head)
    if next_head.x == self.food.x and next_head.y == self.food.y then
      self.score = self.score + 1
      self:place_food()
    else
      table.remove(self.body)
    end
  end

  function self:draw_cell(x, y, color)
    term.setBackgroundColor(color)
    term.setCursorPos(x, y)
    term.write(" ")
  end

  function self:render(rect)
    local theme = api.getTheme()
    self.board_w = math.max(8, math.min(24, rect.w - 2))
    self.board_h = math.max(6, math.min(14, rect.h - 4))
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("snake.title", "Snake") .. " - " .. api.t("snake.score", "Punkte") .. ": " .. tostring(self.score), 1, rect.w))

    local ox = rect.x
    local oy = rect.y + 2
    for y = 1, self.board_h do
      for x = 1, self.board_w do
        self:draw_cell(ox + x - 1, oy + y - 1, colors.gray)
      end
    end
    self:draw_cell(ox + self.food.x - 1, oy + self.food.y - 1, colors.red)
    for index, segment in ipairs(self.body) do
      local color = index == 1 and colors.lime or colors.green
      if segment.x <= self.board_w and segment.y <= self.board_h then
        self:draw_cell(ox + segment.x - 1, oy + segment.y - 1, color)
      end
    end

    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(self.game_over and theme.error or theme.muted)
    local message = self.game_over and api.t("snake.game_over", "Game Over - R/Enter fuer Neustart") or "WASD/Pfeile steuern"
    term.write(string.sub(message, 1, rect.w))
  end

  function self:handle_event(event)
    if event[1] == "timer" and event[2] == self.timer then
      self:step()
      self.timer = os.startTimer(0.25)
      return true
    elseif event[1] == "key" then
      local key = event[2]
      if key == keys.up or key == keys.w then
        self.next_direction = "up"
        return true
      elseif key == keys.down or key == keys.s then
        self.next_direction = "down"
        return true
      elseif key == keys.left or key == keys.a then
        self.next_direction = "left"
        return true
      elseif key == keys.right or key == keys.d then
        self.next_direction = "right"
        return true
      elseif key == keys.r or key == keys.enter then
        self:reset()
        return true
      end
    end
    return false
  end

  self:reset()
  return self
end

return snake
]],
  },
  {
    path = "apps/app_manager.lua",
    content = [[
local app_manager_app = {}

local categories = { "all", "system", "network", "tools", "games", "media", "development" }

local function next_category(current)
  for index, category in ipairs(categories) do
    if category == current then
      local next_index = index + 1
      if next_index > #categories then
        next_index = 1
      end
      return categories[next_index]
    end
  end
  return "all"
end

function app_manager_app.create(api)
  local self = {
    query = "",
    category = "all",
    selected = 1,
    scroll = 0,
    message = api.t("app_manager.help", "Tippen sucht, Tab Filter, Enter startet, D Desktop, A aktiv."),
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  local function category_label(category)
    if category == "all" then
      return t("app_manager.all", "Alle")
    end
    return t("category." .. category, category)
  end

  function self:apps()
    return api.searchApps(self.query, self.category, true)
  end

  function self:clamp()
    local count = #self:apps()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
  end

  function self:visible_rows(rect_or_rows)
    if type(rect_or_rows) == "table" then
      return math.max(1, (tonumber(rect_or_rows.h) or 5) - 4)
    end
    return math.max(1, tonumber(rect_or_rows) or 1)
  end

  function self:max_scroll(max_rows)
    return math.max(0, #self:apps() - self:visible_rows(max_rows))
  end

  function self:clamp_scroll(max_rows)
    self.scroll = math.max(0, math.min(self:max_scroll(max_rows), tonumber(self.scroll) or 0))
  end

  function self:ensure_selected_visible(max_rows)
    max_rows = self:visible_rows(max_rows)
    self:clamp()
    self:clamp_scroll(max_rows)
    if self.selected < self.scroll + 1 then
      self.scroll = self.selected - 1
    elseif self.selected > self.scroll + max_rows then
      self.scroll = self.selected - max_rows
    end
    self:clamp_scroll(max_rows)
  end

  function self:selected_app()
    self:clamp()
    return self:apps()[self.selected]
  end

  function self:first_visible(max_rows)
    self:ensure_selected_visible(max_rows)
    return self.scroll + 1
  end

  function self:scroll_by(delta, max_rows)
    local visible = self:visible_rows(max_rows)
    self.scroll = math.max(0, math.min(self:max_scroll(visible), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local apps = self:apps()
    if #apps > 0 then
      local first = self.scroll + 1
      local last = math.min(#apps, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:clamp()
    local apps = self:apps()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(t("app_manager.title", "App-Manager"), 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + 1)
    local header = t("app_manager.category", "Kategorie") .. ": " .. category_label(self.category) .. " | " .. t("app_manager.search", "Suche") .. ": " .. self.query
    term.write(string.sub(header, 1, rect.w))

    local max_rows = self:visible_rows(rect)
    local first = self:first_visible(max_rows)
    local last = math.min(#apps, first + max_rows - 1)
    for app_index = first, last do
      local index = app_index - first + 1
      local app = apps[app_index]
      local marker = app_index == self.selected and ">" or " "
      local desktop = api.isAppOnDesktop(app.id) and "[D]" or "[ ]"
      local active = app.active and " " or " " .. t("app_manager.hidden", "inaktiv")
      local name = t("app." .. tostring(app.id) .. ".name", app.name)
      local row = marker .. desktop .. " " .. name .. " {" .. category_label(app.category or "tools") .. "}" .. active
      term.setCursorPos(rect.x, rect.y + index + 2)
      term.setTextColor(app_index == self.selected and theme.accent or (app.active and theme.text or theme.muted))
      term.write(string.sub(row, 1, rect.w))
    end

    if #apps == 0 then
      term.setCursorPos(rect.x, rect.y + 3)
      term.setTextColor(theme.muted)
      term.write("(keine Apps)")
    elseif first > 1 or last < #apps then
      term.setCursorPos(rect.x + rect.w - 10, rect.y)
      term.setTextColor(theme.muted)
      term.write(string.sub(first .. "-" .. last .. "/" .. #apps, 1, 10))
    end

    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:toggle_desktop()
    local app = self:selected_app()
    if not app then
      return true
    end
    if api.isAppOnDesktop(app.id) then
      api.hideAppFromDesktop(app.id)
      self.message = t("app_manager.desktop_off", "Desktop: aus") .. " - " .. app.id
    else
      api.showAppOnDesktop(app.id)
      self.message = t("app_manager.desktop_on", "Desktop: an") .. " - " .. app.id
    end
    return true
  end

  function self:toggle_active()
    local app = self:selected_app()
    if not app then
      return true
    end
    if app.active then
      api.disableApp(app.id)
      self.message = "App deaktiviert: " .. app.id
    else
      api.enableApp(app.id)
      self.message = "App aktiviert: " .. app.id
    end
    return true
  end

  function self:launch()
    local app = self:selected_app()
    if app and app.active then
      api.launchApp(app.id)
      self.message = "Gestartet: " .. app.id
    elseif app then
      self.message = "App ist deaktiviert."
    end
    return true
  end

  function self:row_at(y, rect)
    if not rect then
      return nil, nil
    end
    local index = y - rect.y - 2
    local apps = self:apps()
    local max_rows = self:visible_rows(rect)
    if index >= 1 and index <= max_rows then
      local app_index = self:first_visible(max_rows) + index - 1
      if app_index >= 1 and app_index <= #apps then
        return apps[app_index], app_index
      end
    end
    return nil, nil
  end

  function self:handle_event(event, rect)
    local apps = self:apps()
    if event[1] == "char" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.query = string.sub(self.query, 1, -2)
        self.selected = 1
        self.scroll = 0
        return true
      elseif event[2] == keys.tab then
        self.category = next_category(self.category)
        self.selected = 1
        self.scroll = 0
        return true
      elseif event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        self:ensure_selected_visible(rect)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #apps), self.selected + 1)
        self:ensure_selected_visible(rect)
        return true
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
      elseif event[2] == keys.home then
        self.scroll = 0
        self.selected = 1
        return true
      elseif event[2] == keys["end"] then
        self.scroll = self:max_scroll(rect)
        self.selected = #apps > 0 and #apps or 1
        return true
      elseif event[2] == keys.enter then
        return self:launch()
      elseif event[2] == keys.d then
        return self:toggle_desktop()
      elseif event[2] == keys.a then
        return self:toggle_active()
      elseif event[2] == keys.f1 then
        self.query = ""
        self.category = "all"
        self.selected = 1
        self.scroll = 0
        self.message = "Filter zurueckgesetzt."
        return true
      end
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" then
      local x = event[3]
      local y = event[4]
      if rect and y == rect.y + 1 and api.openKeyboard then
        local ok, value = api.openKeyboard(t("app_manager.search", "Suche"), self.query)
        if ok then
          self.query = value or ""
          self.selected = 1
          self.scroll = 0
        end
        return true
      end
      if rect and x >= rect.x + rect.w - 2 then
        if y >= rect.y + math.floor(rect.h / 2) then
          return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
        end
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      end
      if rect and y >= rect.y + rect.h - 1 then
        return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
      end
      local app, index = self:row_at(y, rect)
      if app then
        self.selected = index
        if rect and x >= rect.x + 1 and x <= rect.x + 3 then
          return self:toggle_desktop()
        end
        return self:launch()
      end
      return true
    end
    return false
  end

  return self
end

return app_manager_app
]],
  },
  {
    path = "apps/paint.lua",
    content = [[
local paint_app = {}

local blit_colors = {
  ["0"] = colors.white,
  ["1"] = colors.orange,
  ["2"] = colors.magenta,
  ["3"] = colors.lightBlue,
  ["4"] = colors.yellow,
  ["5"] = colors.lime,
  ["6"] = colors.pink,
  ["7"] = colors.gray,
  ["8"] = colors.lightGray,
  ["9"] = colors.cyan,
  a = colors.purple,
  b = colors.blue,
  c = colors.brown,
  d = colors.green,
  e = colors.red,
  f = colors.black,
}

local palette = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" }

local function repeat_char(char, count)
  return string.rep(char, math.max(0, count))
end

function paint_app.create(api)
  local self = {
    dir = api.path("data/paint"),
    width = 24,
    height = 10,
    color = "f",
    image = {},
    selected_file = nil,
    message = api.t("paint.help", "Maus zeichnet. S speichern, L laden, W Wallpaper, N neu."),
  }

  function self:ensure()
    local data_dir = api.path("data")
    if not fs.exists(data_dir) then
      fs.makeDir(data_dir)
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:new_image()
    self.image = {}
    for y = 1, self.height do
      self.image[y] = repeat_char("0", self.width)
    end
  end

  function self:resize_image(width, height)
    width = math.max(8, math.min(32, width))
    height = math.max(4, math.min(16, height))
    if width == self.width and height == self.height and self.image[1] then
      return
    end
    local old = self.image
    self.width = width
    self.height = height
    self.image = {}
    for y = 1, height do
      local row = old[y] or ""
      if #row < width then
        row = row .. repeat_char("0", width - #row)
      end
      self.image[y] = string.sub(row, 1, width)
    end
  end

  function self:set_pixel(x, y, color)
    if x < 1 or x > self.width or y < 1 or y > self.height then
      return false
    end
    local row = self.image[y] or repeat_char("0", self.width)
    self.image[y] = string.sub(row, 1, x - 1) .. color .. string.sub(row, x + 1)
    return true
  end

  function self:next_path()
    self:ensure()
    local index = 1
    local path
    repeat
      path = fs.combine(self.dir, "paint_" .. tostring(index) .. ".nfp")
      index = index + 1
    until not fs.exists(path)
    return path
  end

  function self:save()
    self:ensure()
    local path = self.selected_file or self:next_path()
    local handle = fs.open(path, "w")
    if not handle then
      self.message = "Speichern fehlgeschlagen."
      return true
    end
    for y = 1, self.height do
      handle.writeLine(self.image[y] or repeat_char("0", self.width))
    end
    handle.close()
    self.selected_file = path
    self.message = "Gespeichert: " .. fs.getName(path)
    return true
  end

  function self:load_first()
    self:ensure()
    local files = {}
    for _, name in ipairs(fs.list(self.dir)) do
      if string.sub(name, -4) == ".nfp" then
        table.insert(files, name)
      end
    end
    table.sort(files)
    if #files == 0 then
      self.message = "Keine Paint-Datei gefunden."
      return true
    end
    local path = fs.combine(self.dir, files[1])
    local handle = fs.open(path, "r")
    if not handle then
      self.message = "Laden fehlgeschlagen."
      return true
    end
    local image = {}
    while true do
      local line = handle.readLine()
      if line == nil then
        break
      end
      table.insert(image, line)
    end
    handle.close()
    if #image > 0 then
      self.image = image
      self.height = #image
      self.width = image[1] and #image[1] or self.width
      self.selected_file = path
      self.message = "Geladen: " .. files[1]
    else
      self.message = "Laden fehlgeschlagen."
    end
    return true
  end

  function self:set_wallpaper()
    if not self.selected_file then
      self:save()
    end
    if self.selected_file then
      local relative = self.selected_file
      local root = api.getRoot()
      if root ~= "" and string.sub(relative, 1, #root) == root then
        relative = string.sub(relative, #root + 2)
      end
      local ok, err = api.setWallpaper(relative)
      self.message = ok and "Als Wallpaper gesetzt." or tostring(err)
    end
    return true
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:resize_image(math.min(24, rect.w), math.min(10, rect.h - 4))
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("paint.title", "Paint"), 1, rect.w))

    local canvas_x = rect.x
    local canvas_y = rect.y + 2
    for y = 1, self.height do
      local row = self.image[y] or repeat_char("0", self.width)
      for x = 1, self.width do
        local char = string.sub(row, x, x)
        term.setBackgroundColor(blit_colors[char] or colors.black)
        term.setCursorPos(canvas_x + x - 1, canvas_y + y - 1)
        term.write(" ")
      end
    end

    local palette_y = canvas_y + self.height + 1
    for index, char in ipairs(palette) do
      if index <= rect.w then
        term.setBackgroundColor(blit_colors[char] or colors.black)
        term.setCursorPos(rect.x + index - 1, palette_y)
        term.write(self.color == char and "*" or " ")
      end
    end

    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    local canvas_x = rect.x
    local canvas_y = rect.y + 2
    if event[1] == "mouse_click" then
      local x = event[3]
      local y = event[4]
      local palette_y = canvas_y + self.height + 1
      if y == palette_y and x >= rect.x and x < rect.x + #palette then
        self.color = palette[x - rect.x + 1]
        self.message = "Farbe: " .. self.color
        return true
      end
      if self:set_pixel(x - canvas_x + 1, y - canvas_y + 1, self.color) then
        self.message = "Pixel gesetzt."
        return true
      end
    elseif event[1] == "mouse_drag" then
      local x = event[3]
      local y = event[4]
      return self:set_pixel(x - canvas_x + 1, y - canvas_y + 1, self.color)
    elseif event[1] == "key" then
      if event[2] == keys.s then
        return self:save()
      elseif event[2] == keys.l then
        return self:load_first()
      elseif event[2] == keys.w then
        return self:set_wallpaper()
      elseif event[2] == keys.n then
        self:new_image()
        self.selected_file = nil
        self.message = "Neue Leinwand."
        return true
      end
    end
    return false
  end

  self:ensure()
  self:new_image()
  return self
end

return paint_app
]],
  },
  {
    path = "apps/printer.lua",
    content = [[
local printer_app = {}

function printer_app.create(api)
  local self = {
    selected = 1,
    mode = "list",
    input = "",
    text = "ShadowOS Testdruck",
    message = api.t("printer.help", "R Scan, D Standard, T Text, F Datei, P Drucken."),
  }

  local function printers()
    return api.listPrinters()
  end

  function self:selected_printer()
    return printers()[self.selected]
  end

  function self:render_list(rect, theme)
    local items = printers()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("printer.title", "Drucker"), 1, rect.w))

    if #items == 0 then
      term.setTextColor(theme.muted)
      term.setCursorPos(rect.x, rect.y + 2)
      term.write(string.sub(api.t("printer.none", "Keine Drucker erkannt."), 1, rect.w))
    end

    for index, printer in ipairs(items) do
      if index > rect.h - 5 then
        break
      end
      local marker = index == self.selected and ">" or " "
      local default = printer.default and " *" or ""
      local paper = printer.paper ~= nil and (" Papier:" .. tostring(printer.paper)) or ""
      local ink = printer.ink ~= nil and (" Tinte:" .. tostring(printer.ink)) or ""
      term.setCursorPos(rect.x, rect.y + index + 1)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. printer.id .. default .. paper .. ink, 1, rect.w))
    end

    local status = api.getPrinterStatus()
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 3)
    term.write(string.sub("Status: " .. tostring(status.last_status or ""), 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub(api.t("printer.help", "R Scan, D Standard, T Text, F Datei, P Drucken."), 1, rect.w))
  end

  function self:render_input(rect, theme)
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    local title = self.mode == "file" and "Datei drucken" or "Text drucken"
    term.write(string.sub(title, 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    local label = self.mode == "file" and "Pfad: " or "Text: "
    term.write(string.sub(label .. self.input, 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub("Enter druckt, F2 bricht ab.", 1, rect.w))
  end

  function self:render(rect)
    local theme = api.getTheme()
    if self.mode == "list" then
      self:render_list(rect, theme)
    else
      self:render_input(rect, theme)
    end
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:print_text()
    local printer = self:selected_printer()
    local ok, err = api.printText(self.text, "ShadowOS", printer and printer.id or nil)
    self.message = ok and tostring(err) or tostring(err)
    return true
  end

  function self:handle_input(event)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.f2 then
        self.mode = "list"
        self.input = ""
        self.message = "Abgebrochen."
        return true
      elseif event[2] == keys.enter then
        local printer = self:selected_printer()
        if self.mode == "file" then
          local ok, err = api.printFile(self.input, printer and printer.id or nil)
          self.message = ok and tostring(err) or tostring(err)
        else
          self.text = self.input ~= "" and self.input or self.text
          self:print_text()
        end
        self.mode = "list"
        self.input = ""
        return true
      end
    end
    return false
  end

  function self:handle_event(event, rect)
    if self.mode ~= "list" then
      if event[1] == "mouse_click" and rect and event[4] == rect.y + 2 and api.openKeyboard then
        local ok, value = api.openKeyboard(self.mode == "file" and "Dateipfad" or "Drucktext", self.input)
        if ok then
          self.input = value or ""
          return self:handle_input({ "key", keys.enter })
        end
        return true
      end
      return self:handle_input(event)
    end

    local items = printers()
    if event[1] == "key" then
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #items), self.selected + 1)
        return true
      elseif event[2] == keys.r then
        api.refreshPrinters()
        self.message = "Drucker neu gescannt."
        return true
      elseif event[2] == keys.d then
        local printer = self:selected_printer()
        if printer then
          local ok, err = api.setDefaultPrinter(printer.id)
          self.message = ok and ("Standarddrucker: " .. printer.id) or tostring(err)
        end
        return true
      elseif event[2] == keys.t then
        self.mode = "text"
        self.input = self.text
        return true
      elseif event[2] == keys.f then
        self.mode = "file"
        self.input = ""
        return true
      elseif event[2] == keys.p then
        return self:print_text()
      end
    elseif event[1] == "mouse_click" then
      local row = event[4] - rect.y - 1
      if row >= 1 and row <= #items then
        self.selected = row
        return true
      end
    end
    return false
  end

  api.refreshPrinters()
  return self
end

return printer_app
]],
  },
  {
    path = "apps/browser.lua",
    content = [[
local browser = {}

function browser.create(api)
  local self = {
    message = api.t("placeholder.future", "Zukunftsprojekt vorbereitet."),
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("app.browser.name", "Browser"), 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("HTTP, Favoriten, Verlauf und Downloads sind geplant.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return browser
]],
  },
  {
    path = "apps/shadowpaint_pro.lua",
    content = [[
local shadowpaint_pro = {}

function shadowpaint_pro.create(api)
  local self = {
    message = api.t("placeholder.future", "Zukunftsprojekt vorbereitet."),
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("app.shadowpaint_pro.name", "ShadowPaint Pro"), 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Geplant: Auswahl, Ebenen, Fuellung, Filter.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return shadowpaint_pro
]],
  },
  {
    path = "apps/wallpaper_platform.lua",
    content = [[
local wallpaper_platform = {}

function wallpaper_platform.create(api)
  local self = {
    message = api.t("placeholder.future", "Zukunftsprojekt vorbereitet."),
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("app.wallpaper_platform.name", "Wallpaper-Plattform"), 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Upload, Download und Community-Wallpaper sind geplant.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return wallpaper_platform
]],
  },
  {
    path = "apps/dev_tools.lua",
    content = [[
local dev_tools = {}

local tabs = {
  { id = "overview", label = "System" },
  { id = "logs", label = "Logs" },
  { id = "crashes", label = "Crashes" },
  { id = "performance", label = "Performance" },
  { id = "shadownet", label = "ShadowNet" },
  { id = "database", label = "Pruefung" },
}

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
end

local function format_bytes(value)
  value = tonumber(value)
  if not value then
    return "unbekannt"
  end
  local units = { "B", "KB", "MB", "GB" }
  local index = 1
  while value >= 1024 and index < #units do
    value = value / 1024
    index = index + 1
  end
  if index == 1 then
    return tostring(math.floor(value)) .. " " .. units[index]
  end
  return string.format("%.1f %s", value, units[index])
end

local function format_seconds(value)
  value = tonumber(value) or 0
  local hours = math.floor(value / 3600)
  local minutes = math.floor((value % 3600) / 60)
  local seconds = math.floor(value % 60)
  if hours > 0 then
    return string.format("%dh %02dm %02ds", hours, minutes, seconds)
  elseif minutes > 0 then
    return string.format("%dm %02ds", minutes, seconds)
  end
  return tostring(seconds) .. "s"
end

local function line(text, kind, data)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    data = data,
  }
end

local function split_lines(text)
  local rows = {}
  for value in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    table.insert(rows, line(value))
    if #rows >= 240 then
      table.insert(rows, line("... gekuerzt ...", "muted"))
      break
    end
  end
  if #rows == 0 then
    table.insert(rows, line("(leer)", "muted"))
  end
  return rows
end

function dev_tools.create(api)
  local self = {
    tab = "overview",
    scroll = 0,
    selected = 1,
    query = "",
    detail_title = nil,
    detail_rows = nil,
    detail_path = nil,
    detail_kind = nil,
    confirm_delete = nil,
    refresh_timer = nil,
    message = "Tab wechselt Ansicht. Pfeile/Touch scrollen.",
    skip_window_clear = true,
  }

  local function theme()
    return api.getTheme()
  end

  local function dev_enabled()
    return api.isDeveloperMode and api.isDeveloperMode() == true
  end

  function self:set_tab(tab)
    self.tab = tab
    self.scroll = 0
    self.selected = 1
    self.detail_title = nil
    self.detail_rows = nil
    self.detail_path = nil
    self.detail_kind = nil
    self.confirm_delete = nil
    self.message = "Ansicht: " .. tab
    return true
  end

  function self:next_tab()
    for index, tab in ipairs(tabs) do
      if tab.id == self.tab then
        local next_tab = tabs[(index % #tabs) + 1]
        return self:set_tab(next_tab.id)
      end
    end
    return self:set_tab("overview")
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:overview_rows()
    local overview = api.getDeveloperOverview and api.getDeveloperOverview() or {}
    local storage = overview.storage or {}
    local rows = {
      line("Systemuebersicht", "title"),
      line("Version: " .. tostring(overview.version or "?")),
      line("Build: " .. tostring(overview.build_version or "?")),
      line("Uptime: " .. tostring(overview.uptime_text or format_seconds(overview.uptime))),
      line("Speicher: " .. tostring(storage.used_text or "?") .. " / " .. tostring(storage.total_text or "?") .. " (" .. tostring(storage.percent_text or "?") .. ")"),
      line("Apps: " .. tostring(overview.app_count or 0)),
      line("Kontakte: " .. tostring(overview.contact_count or 0)),
      line("Firmen: " .. tostring(overview.company_count or 0)),
      line("Fraktionen: " .. tostring(overview.faction_count or 0)),
      line("ShadowNet-Nachrichten: " .. tostring(overview.message_count or 0)),
      line("Offene Fenster: " .. tostring(#(overview.windows or {}))),
      line("Registrierte Apps: " .. tostring(overview.registered_apps or 0)),
    }
    local settings = api.getSettings and api.getSettings() or {}
    table.insert(rows, line(""))
    table.insert(rows, line("Entwicklermodus", "section"))
    table.insert(rows, line("Debug-Informationen: " .. tostring(settings.developer_show_debug == true)))
    table.insert(rows, line("Performance-Monitor: " .. tostring(settings.developer_performance_monitor ~= false)))
    table.insert(rows, line("Developer-Tools sichtbar: " .. tostring(settings.developer_tools_visible ~= false)))
    return rows
  end

  function self:logs_rows()
    local rows = { line("Log Viewer", "title"), line("Suche: " .. (self.query ~= "" and self.query or "-"), "muted") }
    local logs = api.listDeveloperLogs and api.listDeveloperLogs(self.query) or {}
    for index, log in ipairs(logs) do
      local marker = index == self.selected and ">" or " "
      table.insert(rows, line(marker .. " " .. tostring(log.name) .. "  " .. format_bytes(log.size), "log", log))
    end
    if #logs == 0 then
      table.insert(rows, line("(keine Logs)", "muted"))
    end
    return rows
  end

  function self:crash_rows()
    local rows = { line("Crash Report Viewer", "title") }
    local crashes = api.listDeveloperCrashReports and api.listDeveloperCrashReports() or {}
    for index, crash in ipairs(crashes) do
      local marker = index == self.selected and ">" or " "
      table.insert(rows, line(marker .. " " .. tostring(crash.name) .. "  " .. tostring(crash.summary or ""), "crash", crash))
    end
    if #crashes == 0 then
      table.insert(rows, line("(keine Crash Reports)", "muted"))
    end
    return rows
  end

  function self:performance_rows()
    local perf = api.getDeveloperPerformance and api.getDeveloperPerformance() or {}
    local storage = perf.storage or {}
    return {
      line("Performance Monitor", "title"),
      line("Speicher: " .. tostring(storage.used_text or "?") .. " / " .. tostring(storage.total_text or "?") .. " (" .. tostring(storage.percent_text or "?") .. ")"),
      line("Uptime: " .. tostring(perf.uptime_text or format_seconds(perf.uptime))),
      line("Redraw-Intervall: " .. tostring(perf.redraw_interval or "?") .. "s"),
      line("Auto-Timer: " .. tostring(perf.auto_timer or "?") .. "s"),
      line("Draws: " .. tostring(perf.draw_count or 0)),
      line("Events: " .. tostring(perf.event_count or 0)),
      line("Letzter Draw: " .. string.format("%.4f", tonumber(perf.last_draw_duration) or 0)),
      line("Durchschnitt Draw: " .. string.format("%.4f", tonumber(perf.average_draw_duration) or 0)),
      line("Max Draw: " .. string.format("%.4f", tonumber(perf.max_draw_duration) or 0)),
      line("Draw-Grund: " .. tostring(perf.last_draw_reason or "")),
      line("Redraw dirty: " .. tostring(perf.redraw_dirty == true)),
      line("Redraw-Grund: " .. tostring(perf.redraw_reason or "")),
      line("Laufende Fenster: " .. tostring(perf.windows or 0)),
      line("Registrierte Apps: " .. tostring(perf.registered_apps or 0)),
    }
  end

  function self:shadownet_rows()
    local diag = api.getDeveloperShadowNetDiagnostics and api.getDeveloperShadowNetDiagnostics() or {}
    local summary = diag.summary or {}
    local rows = {
      line("ShadowNet Diagnose", "title"),
      line("Status: " .. (diag.ok and "OK" or "Warnungen"), diag.ok and "text" or "warning"),
      line("Profile: " .. tostring(summary.profile_count or 0)),
      line("Nachrichten: " .. tostring(summary.message_count or 0)),
      line("Firmen: " .. tostring(summary.company_count or 0)),
      line("Fraktionen: " .. tostring(summary.faction_count or 0)),
      line("Kontakt-Links: " .. tostring(summary.contact_link_count or 0)),
      line(""),
      line("Inkonsistenzen", "section"),
    }
    for _, issue in ipairs(diag.issues or {}) do
      table.insert(rows, line("- " .. tostring(issue.text or issue.kind), "warning"))
    end
    if #(diag.issues or {}) == 0 then
      table.insert(rows, line("(keine Inkonsistenzen gefunden)", "muted"))
    end
    return rows
  end

  function self:database_rows()
    local check = api.getDeveloperDatabaseCheck and api.getDeveloperDatabaseCheck() or {}
    local rows = {
      line("Datenbank-/Dateipruefung", "title"),
      line("Status: " .. (check.ok and "OK" or "Warnungen"), check.ok and "text" or "warning"),
      line("ShadowNet-Probleme: " .. tostring(check.issue_count or 0)),
      line(""),
    }
    for _, item in ipairs(check.checks or {}) do
      local status = item.valid and "OK" or tostring(item.message or "Fehler")
      table.insert(rows, line(tostring(item.path) .. ": " .. status, item.valid and "text" or "warning"))
    end
    return rows
  end

  function self:event_rows()
    local rows = { line("Debug Events", "title") }
    for _, event in ipairs(api.listRecentEvents and api.listRecentEvents() or {}) do
      table.insert(rows, line(tostring(event.name) .. " @" .. string.format("%.2f", tonumber(event.at) or 0)))
    end
    return rows
  end

  function self:rows()
    if not dev_enabled() then
      return {
        line("Developer Tools", "title"),
        line("Entwicklermodus ist deaktiviert.", "warning"),
        line("Aktiviere ihn in den Einstellungen."),
      }
    end
    if self.detail_rows then
      local rows = { line(self.detail_title or "Details", "title") }
      for _, row in ipairs(self.detail_rows) do
        table.insert(rows, row)
      end
      return rows
    elseif self.tab == "logs" then
      return self:logs_rows()
    elseif self.tab == "crashes" then
      return self:crash_rows()
    elseif self.tab == "performance" then
      return self:performance_rows()
    elseif self.tab == "shadownet" then
      return self:shadownet_rows()
    elseif self.tab == "database" then
      return self:database_rows()
    end
    local settings = api.getSettings and api.getSettings() or {}
    if settings.developer_show_debug == true and self.tab == "overview" then
      local rows = self:overview_rows()
      table.insert(rows, line(""))
      for _, row in ipairs(self:event_rows()) do
        table.insert(rows, row)
      end
      return rows
    end
    return self:overview_rows()
  end

  function self:clamp(rect)
    local rows = self:rows()
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(math.max(0, #rows - visible), tonumber(self.scroll) or 0))
    local selectable = self:selectable_items()
    if #selectable == 0 then
      self.selected = 1
    elseif self.selected < 1 then
      self.selected = 1
    elseif self.selected > #selectable then
      self.selected = #selectable
    end
  end

  function self:selectable_items()
    if self.tab == "logs" and not self.detail_rows then
      return api.listDeveloperLogs and api.listDeveloperLogs(self.query) or {}
    elseif self.tab == "crashes" and not self.detail_rows then
      return api.listDeveloperCrashReports and api.listDeveloperCrashReports() or {}
    end
    return {}
  end

  function self:scroll_by(delta, rect)
    local rows = self:rows()
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(math.max(0, #rows - visible), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:paint_line(rect, y, text, color, bg)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(bg or theme().window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:clear_rect(rect, colorset)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", colorset.text, colorset.window)
    end
  end

  function self:tab_bar()
    local labels = {}
    for _, tab in ipairs(tabs) do
      local label = tab.id == self.tab and ("[" .. tab.label .. "]") or tab.label
      table.insert(labels, label)
    end
    return table.concat(labels, " ")
  end

  function self:footer()
    if self.detail_rows then
      return "B Zurueck  D Loeschen"
    elseif self.tab == "logs" then
      return "Enter Oeffnen  S Suche  D Loeschen  Tab Ansicht"
    elseif self.tab == "crashes" then
      return "Enter Oeffnen  D Loeschen  Tab Ansicht"
    end
    return "Tab Ansicht  Pfeile/Touch scrollen"
  end

  function self:render(rect)
    local colorset = theme()
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local rows = self:rows()
    self:paint_line(rect, rect.y, "Developer Tools", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, self:tab_bar(), colorset.muted, colorset.window)

    local visible = self:visible_rows(rect)
    for index = 1, visible do
      local row = rows[self.scroll + index]
      local color = colorset.text
      if row and (row.kind == "title" or row.kind == "section") then
        color = colorset.accent
      elseif row and row.kind == "muted" then
        color = colorset.muted
      elseif row and row.kind == "warning" then
        color = colors.yellow
      elseif row and (row.kind == "log" or row.kind == "crash") then
        color = colorset.text
      end
      self:paint_line(rect, rect.y + 1 + index, row and row.text or "", color, colorset.window)
    end

    self:paint_line(rect, rect.y + rect.h - 2, self:footer(), colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
    self:start_refresh_timer()
  end

  function self:start_refresh_timer()
    local settings = api.getSettings and api.getSettings() or {}
    if not self.refresh_timer and settings.developer_performance_monitor ~= false and os.startTimer then
      self.refresh_timer = os.startTimer(2)
    end
  end

  function self:open_selected()
    if self.tab == "logs" then
      local log = self:selectable_items()[self.selected]
      if not log then
        self.message = "Kein Log ausgewaehlt."
        return true
      end
      local content, err = api.readDeveloperLog(log.path)
      if content then
        self.detail_title = "Log: " .. tostring(log.name)
        self.detail_rows = split_lines(content)
        self.detail_path = log.path
        self.detail_kind = "log"
        self.scroll = 0
        self.message = "Log geoeffnet."
      else
        self.message = tostring(err or "Log konnte nicht geoeffnet werden.")
      end
      return true
    elseif self.tab == "crashes" then
      local crash = self:selectable_items()[self.selected]
      if not crash then
        self.message = "Kein Crash Report ausgewaehlt."
        return true
      end
      local content, err = api.readDeveloperCrashReport(crash.path)
      if content then
        self.detail_title = "Crash: " .. tostring(crash.name)
        self.detail_rows = split_lines(content)
        self.detail_path = crash.path
        self.detail_kind = "crash"
        self.scroll = 0
        self.message = "Crash Report geoeffnet."
      else
        self.message = tostring(err or "Crash Report konnte nicht geoeffnet werden.")
      end
      return true
    end
    return false
  end

  function self:delete_selected()
    if self.detail_path and self.detail_kind == "log" then
      if self.confirm_delete ~= self.detail_path then
        self.confirm_delete = self.detail_path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteDeveloperLog(self.detail_path)
      self.detail_path = nil
      self.detail_rows = nil
      self.detail_title = nil
      self.detail_kind = nil
      self.confirm_delete = nil
      self.scroll = 0
      self.message = ok and "Log geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    elseif self.detail_path and self.detail_kind == "crash" then
      if self.confirm_delete ~= self.detail_path then
        self.confirm_delete = self.detail_path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteCrashReport(self.detail_path)
      self.detail_path = nil
      self.detail_rows = nil
      self.detail_title = nil
      self.detail_kind = nil
      self.confirm_delete = nil
      self.scroll = 0
      self.message = ok and "Crash Report geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    elseif self.tab == "logs" then
      local log = self:selectable_items()[self.selected]
      if not log then
        self.message = "Kein Log ausgewaehlt."
        return true
      end
      if self.confirm_delete ~= log.path then
        self.confirm_delete = log.path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteDeveloperLog(log.path)
      self.confirm_delete = nil
      self.message = ok and "Log geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    elseif self.tab == "crashes" then
      local crash = self:selectable_items()[self.selected]
      if not crash then
        self.message = "Kein Crash Report ausgewaehlt."
        return true
      end
      if self.confirm_delete ~= crash.path then
        self.confirm_delete = crash.path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteCrashReport(crash.path)
      self.confirm_delete = nil
      self.message = ok and "Crash Report geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    end
    return false
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Logs suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:click_tab(x, rect)
    local rel = x - rect.x + 1
    local width = math.max(1, math.floor(rect.w / #tabs))
    local index = math.max(1, math.min(#tabs, math.floor((rel - 1) / width) + 1))
    return self:set_tab(tabs[index].id)
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.detail_rows then
      if rel <= 12 then
        self.detail_title = nil
        self.detail_rows = nil
        self.detail_path = nil
        self.detail_kind = nil
        self.confirm_delete = nil
        self.scroll = 0
        self.message = "Zurueck."
        return true
      end
      return self:delete_selected()
    elseif self.tab == "logs" then
      if rel <= 16 then
        return self:open_selected()
      elseif rel <= 26 then
        return self:prompt_search()
      elseif rel <= 38 then
        return self:delete_selected()
      end
      return self:next_tab()
    elseif self.tab == "crashes" then
      if rel <= 16 then
        return self:open_selected()
      elseif rel <= 28 then
        return self:delete_selected()
      end
      return self:next_tab()
    end
    return self:next_tab()
  end

  function self:handle_event(event, rect)
    if event[1] == "timer" and self.refresh_timer and event[2] == self.refresh_timer then
      self.refresh_timer = nil
      if self.tab == "overview" or self.tab == "performance" then
        return true
      end
      return false
    elseif event[1] == "char" and self.tab == "logs" and not self.detail_rows then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      self.confirm_delete = event[2] == keys.d and self.confirm_delete or nil
      if event[2] == keys.tab then
        return self:next_tab()
      elseif event[2] == keys.up then
        return self:scroll_by(-1, rect)
      elseif event[2] == keys.down then
        return self:scroll_by(1, rect)
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
      elseif event[2] == keys.home then
        self.scroll = 0
        return true
      elseif event[2] == keys["end"] then
        self.scroll = math.max(0, #self:rows() - self:visible_rows(rect))
        return true
      elseif event[2] == keys.enter then
        return self:open_selected()
      elseif event[2] == keys.s and self.tab == "logs" and not self.detail_rows then
        return self:prompt_search()
      elseif event[2] == keys.d then
        return self:delete_selected()
      elseif event[2] == keys.b or event[2] == keys.left or event[2] == keys.escape then
        if self.detail_rows then
          self.detail_title = nil
          self.detail_rows = nil
          self.detail_path = nil
          self.detail_kind = nil
          self.scroll = 0
          self.message = "Zurueck."
          return true
        end
      elseif event[2] == keys.backspace and self.tab == "logs" and not self.detail_rows then
        self.query = string.sub(self.query, 1, -2)
        self.selected = 1
        self.scroll = 0
        return true
      end
      return false
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y == rect.y + 1 then
        return self:click_tab(x, rect)
      elseif y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      elseif x >= rect.x + rect.w - 2 then
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 4 or -4, rect)
      end
      if (self.tab == "logs" or self.tab == "crashes") and not self.detail_rows then
        local row = y - rect.y - 3
        if row >= 1 then
          local index = self.scroll + row - 1
          local offset = self.tab == "logs" and 2 or 1
          local item_index = index - offset
          if item_index >= 1 and self:selectable_items()[item_index] then
            self.selected = item_index
            return self:open_selected()
          end
        end
        return true
      end
      return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 4 or -4, rect)
    end
    return false
  end

  return self
end

return dev_tools
]],
  },
  {
    path = "apps/statistics.lua",
    content = [[
local statistics_app = {}

local function format_seconds(value)
  value = tonumber(value) or 0
  local hours = math.floor(value / 3600)
  local minutes = math.floor((value % 3600) / 60)
  local seconds = math.floor(value % 60)
  if hours > 0 then
    return string.format("%dh %02dm %02ds", hours, minutes, seconds)
  elseif minutes > 0 then
    return string.format("%dm %02ds", minutes, seconds)
  end
  return tostring(seconds) .. "s"
end

local function line(text, kind, id)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    id = id,
  }
end

function statistics_app.create(api)
  local self = {
    scroll = 0,
    message = "Pfeile oder Touch oben/unten zum Scrollen.",
    skip_window_clear = true,
    last_rect_key = "",
    last_lines = {},
    last_rect = nil,
    uptime_timer = nil,
    uptime_updates = 0,
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  local function warning_text(warning)
    if warning == "red" then
      return "Speicherwarnung: kritisch (>90%)"
    elseif warning == "yellow" then
      return "Speicherwarnung: hoch (>80%)"
    end
    return "Speicherwarnung: keine"
  end

  function self:rows()
    local stats = api.getStatistics()
    local storage = stats.storage or {}
    local rows = {
      line(t("app.statistics.name", "ShadowOS Statistics"), "title"),
      line(""),
      line("Allgemein", "section"),
      line("Version: " .. tostring(stats.version or "?")),
      line("Installiert: " .. tostring(stats.installed_at or "unbekannt")),
      line("Letztes Update: " .. tostring(stats.last_update or "unbekannt")),
      line("Apps: " .. tostring(stats.app_count or 0)),
      line("Dateien: " .. tostring(stats.file_count or 0)),
      line("Themes: " .. tostring(stats.theme_count or 0)),
      line("Wallpaper: " .. tostring(stats.wallpaper_count or 0)),
      line("Spiele: " .. tostring(stats.game_count or 0)),
      line("Sprachen: " .. tostring(stats.language_count or 0)),
      line("Kontakte: " .. tostring(stats.contact_count or 0)),
      line("ShadowNet-Profile: " .. tostring(stats.shadownet_profile_count or 0)),
      line("ShadowNet-Nachrichten: " .. tostring(stats.shadownet_message_count or 0)),
      line("ShadowNet-Entwuerfe: " .. tostring(stats.shadownet_draft_count or 0)),
      line("ShadowNet-Archiv: " .. tostring(stats.shadownet_archived_message_count or 0)),
      line("Firmen: " .. tostring(stats.shadownet_company_count or 0)),
      line("Firmenmitglieder: " .. tostring(stats.shadownet_company_member_count or 0)),
      line("Mitglieder/Firma: " .. string.format("%.1f", tonumber(stats.shadownet_company_average_members) or 0)),
      line("Fraktionen: " .. tostring(stats.shadownet_faction_count or 0)),
      line("Fraktionsmitglieder: " .. tostring(stats.shadownet_faction_member_count or 0)),
      line("Fraktionsfirmen: " .. tostring(stats.shadownet_faction_company_count or 0)),
      line("Mitglieder/Fraktion: " .. string.format("%.1f", tonumber(stats.shadownet_faction_average_members) or 0)),
      line(""),
      line("System", "section"),
      line("Uptime: " .. format_seconds(stats.uptime), "text", "uptime"),
      line("Starts: " .. tostring(stats.boot_count or 0)),
      line("Neustarts: " .. tostring(stats.reboot_count or 0)),
      line("Letzter Start: " .. tostring(stats.last_boot or "unbekannt")),
      line("Letzter Shutdown: " .. tostring(stats.last_shutdown or "unbekannt")),
      line("Crash Reports: " .. tostring(stats.crash_count or 0)),
      line("Log-Dateien: " .. tostring(stats.log_count or 0)),
      line("Backups: " .. tostring(stats.backup_count or 0)),
      line("Snapshots: " .. tostring(stats.snapshot_count or 0)),
      line(""),
      line("Speicher", "section"),
      line("Gesamt: " .. tostring(storage.total_text or "unbekannt")),
      line("Belegt: " .. tostring(storage.used_text or "unbekannt")),
      line("Frei: " .. tostring(storage.free_text or "unbekannt")),
      line("Auslastung: " .. tostring(storage.percent_text or "unbekannt")),
      line(warning_text(storage.warning), storage.warning == "red" and "danger" or (storage.warning == "yellow" and "warning" or "text")),
      line("Taskleiste: " .. tostring(stats.taskbar_storage_enabled == true)),
      line(""),
      line("Groesste Bereiche", "section"),
    }

    local folders = stats.folders or {}
    for index = 1, math.min(6, #folders) do
      local folder = folders[index]
      table.insert(rows, line(tostring(folder.label) .. ": " .. tostring(folder.size_text) .. " (" .. tostring(folder.files or 0) .. " Dateien)"))
    end

    local developer = stats.developer or {}
    table.insert(rows, line(""))
    table.insert(rows, line("Entwicklermodus", "section"))
    table.insert(rows, line("Aktiv: " .. tostring(developer.enabled == true)))
    table.insert(rows, line("Werkzeuge verfuegbar: " .. tostring(developer.available == true)))
    table.insert(rows, line("Aufgezeichnete Events: " .. tostring(developer.events or 0)))
    return rows
  end

  function self:scroll_by(delta)
    local rows = self:rows()
    self.scroll = math.max(0, math.min(math.max(0, #rows - 1), self.scroll + delta))
    return true
  end

  function self:paint_line(rect, index, y, text, fg, theme)
    local padded = string.sub(tostring(text or ""), 1, rect.w)
    padded = padded .. string.rep(" ", math.max(0, rect.w - #padded))
    local key = tostring(fg) .. "|" .. padded
    term.setBackgroundColor(theme.window)
    term.setTextColor(fg)
    term.setCursorPos(rect.x, y)
    term.write(padded)
    self.last_lines[index] = key
  end

  function self:find_visible_row(id)
    local rows = self:rows()
    local visible = self.last_rect and math.max(1, self.last_rect.h - 1) or 0
    for index, row in ipairs(rows) do
      if row.id == id then
        local visible_index = index - self.scroll
        if visible_index >= 1 and visible_index <= visible then
          return row, visible_index
        end
        return nil, nil
      end
    end
    return nil, nil
  end

  function self:update_uptime_line()
    if not self.last_rect then
      return false
    end
    local visible = math.max(1, self.last_rect.h - 1)
    local _, visible_index = self:find_visible_row("uptime")
    if not visible_index or visible_index < 1 or visible_index > visible then
      return false
    end
    local theme = api.getTheme()
    local y = self.last_rect.y + visible_index - 1
    self:paint_line(self.last_rect, visible_index, y, "Uptime: " .. format_seconds(os.clock()), theme.text, theme)
    self.uptime_updates = self.uptime_updates + 1
    return true
  end

  function self:restart_uptime_timer()
    if os.startTimer then
      self.uptime_timer = os.startTimer(1)
    end
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()
    local visible = math.max(1, rect.h - 1)
    local rect_key = table.concat({ rect.x, rect.y, rect.w, rect.h }, ":")
    if rect_key ~= self.last_rect_key then
      self.last_lines = {}
    end
    self.last_rect_key = rect_key
    self.last_rect = {
      x = rect.x,
      y = rect.y,
      w = rect.w,
      h = rect.h,
    }

    for index = 1, visible do
      local row = rows[self.scroll + index]
      if row then
        local y = rect.y + index - 1
        local fg = theme.text
        if row.kind == "title" or row.kind == "section" then
          fg = theme.accent
        elseif row.kind == "danger" then
          fg = colors.red
        elseif row.kind == "warning" then
          fg = colors.yellow
        end
        self:paint_line(rect, index, y, row.text, fg, theme)
      else
        self:paint_line(rect, index, rect.y + index - 1, "", theme.text, theme)
      end
    end
    self:paint_line(rect, rect.h, rect.y + rect.h - 1, self.message, theme.muted, theme)
    self:restart_uptime_timer()
  end

  function self:handle_event(event, rect)
    if event[1] == "timer" and self.uptime_timer and event[2] == self.uptime_timer then
      self:update_uptime_line()
      self:restart_uptime_timer()
      return false
    end
    if event[1] == "key" then
      if event[2] == keys.down then
        return self:scroll_by(1)
      elseif event[2] == keys.up then
        return self:scroll_by(-1)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(6)
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-6)
      elseif event[2] == keys.home then
        self.scroll = 0
        return true
      elseif event[2] == keys["end"] then
        self.scroll = math.max(0, #self:rows() - (rect and rect.h or 10))
        return true
      end
      return false
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0)
    elseif event[1] == "mouse_click" then
      local y = event[4] or rect.y
      if y >= rect.y + math.floor(rect.h / 2) then
        return self:scroll_by(3)
      end
      return self:scroll_by(-3)
    end
    return false
  end

  return self
end

return statistics_app
]],
  },
  {
    path = "apps/changelog.lua",
    content = [[
local changelog_app = {}

local function line(text, kind)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
  }
end

local function bool_text(value)
  return value and "ja" or "nein"
end

local function section_rows(title, values)
  local rows = { line(title, "section") }
  if type(values) ~= "table" or #values == 0 then
    table.insert(rows, line("  -"))
    return rows
  end
  for _, value in ipairs(values) do
    table.insert(rows, line("  * " .. tostring(value)))
  end
  return rows
end

function changelog_app.create(api)
  local self = {
    scroll = 0,
    message = "Pfeile, Mausrad oder Touch zum Scrollen.",
    skip_window_clear = true,
    last_lines = {},
    last_rect_key = "",
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  function self:rows()
    local summary = api.getChangelogSummary()
    local releases = api.listChangelogReleases()
    local updates = api.listUpdateHistory()
    local rows = {
      line(t("app.changelog.name", "Changelog"), "title"),
      line(""),
      line("Aktuelle Version", "section"),
      line("ShadowOS: " .. tostring(summary.display_version or "unbekannt")),
      line("Build: " .. tostring(summary.build_version or "unbekannt")),
      line("Installiert: " .. tostring(summary.installed_at or "unbekannt")),
      line("Letztes Update: " .. tostring(summary.last_update or "unbekannt")),
      line("Was ist neu offen: " .. bool_text(summary.pending_whats_new == true)),
      line(""),
      line("Versionshistorie", "section"),
    }

    for _, release in ipairs(releases) do
      table.insert(rows, line(tostring(release.display or release.version) .. " (" .. tostring(release.version or "?") .. ")", "release"))
      table.insert(rows, line("Datum: " .. tostring(release.date or "unbekannt")))
      for _, item in ipairs(section_rows("Neu", release.new)) do
        table.insert(rows, item)
      end
      for _, item in ipairs(section_rows("Verbessert", release.improved)) do
        table.insert(rows, item)
      end
      for _, item in ipairs(section_rows("Behoben", release.fixed)) do
        table.insert(rows, item)
      end
      table.insert(rows, line(""))
    end

    table.insert(rows, line("Update-Historie", "section"))
    if #updates == 0 then
      table.insert(rows, line("Noch keine lokalen Updates aufgezeichnet."))
    else
      for index = #updates, 1, -1 do
        local entry = updates[index]
        local title = tostring(entry.installed_at or "unbekannt")
          .. "  "
          .. tostring(entry.from_version or "?")
          .. " -> "
          .. tostring(entry.to_version or "?")
        table.insert(rows, line(title, "release"))
        table.insert(rows, line("Quelle: " .. tostring(entry.source or "local")))
        table.insert(rows, line("Dateien: +" .. tostring(entry.added_count or 0)
          .. " ~" .. tostring(entry.changed_count or 0)
          .. " -" .. tostring(entry.removed_count or 0)))
        if entry.note and entry.note ~= "" then
          table.insert(rows, line("Notiz: " .. tostring(entry.note)))
        end
      end
    end
    return rows
  end

  function self:max_scroll(rect)
    return math.max(0, #self:rows() - math.max(1, (rect and rect.h or 10) - 1))
  end

  function self:scroll_by(delta, rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), self.scroll + (tonumber(delta) or 0)))
    return true
  end

  function self:paint_line(rect, index, y, text, fg, theme)
    local padded = string.sub(tostring(text or ""), 1, rect.w)
    padded = padded .. string.rep(" ", math.max(0, rect.w - #padded))
    term.setBackgroundColor(theme.window)
    term.setTextColor(fg)
    term.setCursorPos(rect.x, y)
    term.write(padded)
    self.last_lines[index] = tostring(fg) .. "|" .. padded
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()
    local visible = math.max(1, rect.h - 1)
    local rect_key = table.concat({ rect.x, rect.y, rect.w, rect.h }, ":")
    if rect_key ~= self.last_rect_key then
      self.last_lines = {}
    end
    self.last_rect_key = rect_key
    self.scroll = math.max(0, math.min(math.max(0, #rows - visible), self.scroll))

    for index = 1, visible do
      local row = rows[self.scroll + index]
      local fg = theme.text
      local text = ""
      if row then
        text = row.text
        if row.kind == "title" or row.kind == "section" then
          fg = theme.accent
        elseif row.kind == "release" then
          fg = colors.cyan
        end
      end
      self:paint_line(rect, index, rect.y + index - 1, text, fg, theme)
    end

    local footer = self.message
    if #rows > visible then
      footer = tostring(self.scroll + 1) .. "-" .. tostring(math.min(#rows, self.scroll + visible)) .. "/" .. tostring(#rows)
        .. "  " .. self.message
    end
    self:paint_line(rect, rect.h, rect.y + rect.h - 1, footer, theme.muted, theme)
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      if event[2] == keys.down then
        return self:scroll_by(1, rect)
      elseif event[2] == keys.up then
        return self:scroll_by(-1, rect)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(math.max(1, (rect and rect.h or 10) - 2), rect)
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-math.max(1, (rect and rect.h or 10) - 2), rect)
      elseif event[2] == keys.home then
        self.scroll = 0
        return true
      elseif event[2] == keys["end"] then
        self.scroll = self:max_scroll(rect)
        return true
      elseif event[2] == keys.enter then
        api.acknowledgeWhatsNew()
        self.message = "Was-ist-neu-Status bestaetigt."
        return true
      end
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" then
      local y = event[4] or rect.y
      if y >= rect.y + math.floor(rect.h / 2) then
        return self:scroll_by(3, rect)
      end
      return self:scroll_by(-3, rect)
    end
    return false
  end

  return self
end

return changelog_app
]],
  },
  {
    path = "apps/terminal.app",
    content = [[
{
  id = "terminal",
  name = "Terminal",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Eigene Shell innerhalb von ShadowOS.",
  icon = ">",
  entry = "apps/terminal.lua",
  category = "system",
  permissions = {
    "filesystem",
    "settings",
    "shell",
    "system",
  },
}
]],
  },
  {
    path = "apps/files.app",
    content = [[
{
  id = "files",
  name = "Dateien",
  version = "0.1.2",
  author = "ShadowOS",
  description = "Dateimanager mit Metadaten, Scrollen, Touch und Dateioperationen.",
  icon = "#",
  entry = "apps/file_manager.lua",
  category = "system",
  permissions = {
    "filesystem",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/settings.app",
    content = [[
{
  id = "settings",
  name = "Einstellungen",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Anzeige-, Netzwerk- und Systemeinstellungen.",
  icon = "*",
  entry = "apps/settings.lua",
  category = "system",
  permissions = {
    "settings",
    "notifications",
    "network",
  },
}
]],
  },
  {
    path = "apps/chat.app",
    content = [[
{
  id = "chat",
  name = "Chat",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Direktnachrichten und Gruppenchat.",
  icon = "@",
  entry = "apps/chat.lua",
  category = "network",
  permissions = {
    "network",
    "notifications",
    "settings",
  },
}
]],
  },
  {
    path = "apps/contacts.app",
    content = [[
{
  id = "contacts",
  name = "Kontakte",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Lokale Kontaktverwaltung mit Suche, Tags und ShadowNet-Vorbereitung.",
  icon = "&",
  entry = "apps/contacts.lua",
  category = "network",
  width = 58,
  height = 18,
  permissions = {
    "network",
    "settings",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/shadownet_messages.app",
    content = [[
{
  id = "shadownet_messages",
  name = "ShadowNet Messages",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Lokale ShadowNet-Nachrichten mit Posteingang, Gesendet, Entwuerfen und Archiv.",
  icon = "M",
  entry = "apps/shadownet_messages.lua",
  category = "network",
  width = 60,
  height = 18,
  permissions = {
    "network",
    "settings",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/companies.app",
    content = [[
{
  id = "companies",
  name = "Firmen",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Lokale Firmenverwaltung mit Kontakten, Rollen, Suche und ShadowNet-Verknuepfungen.",
  icon = "F",
  entry = "apps/companies.lua",
  category = "network",
  width = 62,
  height = 18,
  permissions = {
    "network",
    "settings",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/factions.app",
    content = [[
{
  id = "factions",
  name = "Fraktionen",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Lokale Fraktionsverwaltung mit Kontakten, Firmen, Raengen und ShadowNet-Verknuepfungen.",
  icon = "R",
  entry = "apps/factions.lua",
  category = "network",
  width = 64,
  height = 18,
  permissions = {
    "network",
    "settings",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/packages.app",
    content = [[
{
  id = "packages",
  name = "Pakete",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Lokaler Package Manager und App Store.",
  icon = "+",
  entry = "apps/package_manager.lua",
  category = "system",
  permissions = {
    "filesystem",
    "settings",
    "system",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/notes.app",
    content = [[
{
  id = "notes",
  name = "Notizen",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Einfache lokale Notizen.",
  icon = "N",
  entry = "apps/notes.lua",
  category = "tools",
  permissions = {
    "filesystem",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/calculator.app",
    content = [[
{
  id = "calculator",
  name = "Rechner",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Sicherer Taschenrechner fuer Grundrechenarten.",
  icon = "=",
  entry = "apps/calculator.lua",
  category = "tools",
  permissions = {
  },
}
]],
  },
  {
    path = "apps/games.app",
    content = [[
{
  id = "games",
  name = "Spiele",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Vorbereiteter Bereich fuer Mini-Games.",
  icon = "G",
  entry = "apps/games.lua",
  category = "games",
  width = 42,
  height = 12,
  permissions = {
  },
}
]],
  },
  {
    path = "apps/snake.app",
    content = [[
{
  id = "snake",
  name = "Snake",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Klassisches Snake-Spiel mit Tastatursteuerung.",
  icon = "S",
  entry = "apps/games/snake.lua",
  category = "games",
  width = 34,
  height = 17,
  permissions = {
  },
}
]],
  },
  {
    path = "apps/appmanager.app",
    content = [[
{
  id = "appmanager",
  name = "App-Manager",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Suche, Kategorien, App-Start und Desktop-Icon-Verwaltung.",
  icon = "A",
  entry = "apps/app_manager.lua",
  category = "system",
  width = 54,
  height = 16,
  permissions = {
    "settings",
    "system",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/paint.app",
    content = [[
{
  id = "paint",
  name = "Paint",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Pixelbilder zeichnen, speichern und als Wallpaper setzen.",
  icon = "P",
  entry = "apps/paint.lua",
  category = "media",
  width = 40,
  height = 17,
  permissions = {
    "filesystem",
    "settings",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/printer.app",
    content = [[
{
  id = "printer",
  name = "Drucker",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Drucker erkennen, Standarddrucker setzen und Text oder Dateien drucken.",
  icon = "R",
  entry = "apps/printer.lua",
  category = "system",
  width = 48,
  height = 15,
  permissions = {
    "filesystem",
    "system",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/browser.app",
    content = [[
{
  id = "browser",
  name = "Browser",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Platzhalter fuer den spaeteren ShadowOS-Browser.",
  icon = "B",
  entry = "apps/browser.lua",
  category = "network",
  width = 42,
  height = 12,
  permissions = {
  },
}
]],
  },
  {
    path = "apps/shadowpaint_pro.app",
    content = [[
{
  id = "shadowpaint_pro",
  name = "ShadowPaint Pro",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Platzhalter fuer die spaetere Pro-Paint-App.",
  icon = "O",
  entry = "apps/shadowpaint_pro.lua",
  category = "media",
  width = 44,
  height = 12,
  permissions = {
  },
}
]],
  },
  {
    path = "apps/wallpaper_platform.app",
    content = [[
{
  id = "wallpaper_platform",
  name = "Wallpaper-Plattform",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Platzhalter fuer Community-Wallpaper.",
  icon = "W",
  entry = "apps/wallpaper_platform.lua",
  category = "media",
  width = 46,
  height = 12,
  permissions = {
  },
}
]],
  },
  {
    path = "apps/devtools.app",
    content = [[
{
  id = "devtools",
  name = "Developer Tools",
  version = "0.1.2",
  author = "ShadowOS",
  description = "Entwicklerwerkzeuge fuer Logs, Crash Reports, Performance und ShadowNet-Diagnose.",
  icon = "D",
  entry = "apps/dev_tools.lua",
  category = "development",
  requires_developer = true,
  permissions = {
    "system",
    "settings",
    "notifications",
  },
}
]],
  },
  {
    path = "apps/statistics.app",
    content = [[
{
  id = "statistics",
  name = "ShadowOS Statistics",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Statistik, Speicherstatus und Systeminformationen.",
  icon = "%",
  entry = "apps/statistics.lua",
  category = "system",
  width = 58,
  height = 18,
  permissions = {
    "system",
    "settings",
  },
}
]],
  },
  {
    path = "apps/changelog.app",
    content = [[
{
  id = "changelog",
  name = "Changelog",
  version = "0.1.1",
  author = "ShadowOS",
  description = "Versionshistorie, Update-Historie und Was-ist-neu-Vorbereitung.",
  icon = "C",
  entry = "apps/changelog.lua",
  category = "system",
  width = 58,
  height = 18,
  permissions = {
    "system",
    "settings",
  },
}
]],
  },
  {
    path = "apps/games/.keep",
    content = [[

]],
  },
  {
    path = "docs/future_projects.md",
    content = [[
# ShadowOS Zukunftsprojekte

Diese Datei dokumentiert vorbereitete, aber noch nicht aktiv entwickelte Bereiche.

## Browser

- Platzhalter-App: `apps/browser.lua`
- Geplante Module: HTTP-Client, Verlauf, Favoriten, Downloads, interne ShadowOS-Seiten
- Keine Online-Funktion in dieser Runde

## ShadowPaint Pro

- Platzhalter-App: `apps/shadowpaint_pro.lua`
- Geplante Module: Auswahlwerkzeuge, Ebenen, Farbfuellung, Filter, Bildbearbeitung
- Die einfache Paint-App bleibt die aktive Paint-Implementierung dieser Runde

## Wallpaper-Plattform

- Platzhalter-App: `apps/wallpaper_platform.lua`
- Geplante Datenstruktur:
  - `data/wallpaper_platform/catalog.cfg`
  - `data/wallpaper_platform/cache/`
  - `data/wallpaper_platform/published/`
- Keine Upload-, Download- oder Community-Funktion in dieser Runde
]],
  },
  {
    path = "docs/desktop_editor.md",
    content = [[
# ShadowOS Desktop-Editor

Der Desktop-Editor ist ueber die Einstellungen erreichbar:

- Einstellungen
- Desktop-Einstellungen

## Funktionen

- Icons frei verschieben
- Desktop-Layout speichern
- Desktop-Layout laden
- Desktop zuruecksetzen
- Automatische Sortierung aktivieren/deaktivieren
- Icon-Abstand einstellen

## Icons Verschieben

In den Desktop-Einstellungen `Icons frei verschieben` aktivieren.

Computer:

- Icon anklicken und ziehen.

Monitor:

- Icon antippen.
- Zielposition antippen.

Beim Verschieben wird die automatische Sortierung deaktiviert, damit Benutzerpositionen erhalten bleiben.

## Layout Speichern und Laden

Die laufenden Desktop-Positionen werden in `data/desktop_icons.cfg` gespeichert und beim Start automatisch geladen.

`Layout speichern` legt zusaetzlich einen eigenen Wiederherstellungspunkt in `data/desktop_layout.cfg` an. `Layout laden` stellt diesen gespeicherten Stand wieder her und schreibt ihn danach in die laufende Desktop-Konfiguration.

In den Desktop-Einstellungen:

- `Layout speichern`
- `Layout laden`

## Desktop Zuruecksetzen

`Desktop zuruecksetzen` nutzt eine Sicherheitsabfrage.

Erst beim zweiten Klick wird das Standardlayout wiederhergestellt.

## Automatische Sortierung

Wenn aktiv:

- Icons werden automatisch ohne Luecken angeordnet.
- Bildschirmgroesse wird beruecksichtigt.
- Monitor- und Computer-Ausgabe nutzen die aktuelle Terminal-/Monitor-Groesse.

Wenn aus:

- gespeicherte Benutzerpositionen werden verwendet.

## Icon-Abstand

Verfuegbare Stufen:

- Klein
- Normal
- Gross

Die Abstandsstufe beeinflusst bei automatischer Sortierung sowohl den vertikalen Reihenabstand als auch den horizontalen Spaltenabstand.
]],
  },
  {
    path = "docs/lock_screensaver.md",
    content = [[
# ShadowOS Sperrbildschirm und Bildschirmschoner

## Sperren

Der Startmenue-Eintrag `PC sperren` setzt ShadowOS in den gesperrten Zustand.

- Offene Fenster bleiben erhalten.
- Desktop und Fenster werden nicht gezeichnet.
- ShadowOS bleibt aktiv.
- Eingaben werden vom Sperrbildschirm verarbeitet.

## Entsperren

Wenn `login_enabled` aktiv ist und ein Passwort gespeichert wurde, muss das Passwort eingegeben und mit Enter bestaetigt werden.

Wenn kein Passwort aktiv ist, reicht nach dem Sperrbildschirm ein Klick oder Tastendruck.

## Bildschirmschoner

Verfuegbare Modi:

- Matrix-Rain
- Starfield
- ShadowOS Logo

Wenn der Bildschirmschoner beim Sperren aktiv ist, beendet die erste Eingabe nur den Bildschirmschoner. Danach bleibt der Sperrbildschirm sichtbar. Die naechste gueltige Eingabe entsperrt den PC oder nimmt das Passwort entgegen.

## Timeout

Die Einstellung `screensaver_timeout` nutzt Sekundenwerte:

- `0` = Nie
- `60` = 1 Minute
- `300` = 5 Minuten
- `600` = 10 Minuten
- `1800` = 30 Minuten

Nach Ablauf startet der Bildschirmschoner ohne den PC zu sperren. Eine Eingabe beendet ihn und kehrt zum Desktop zurueck.

## Sound-Vorbereitung

Der Sound-Manager besitzt vorbereitete Hooks fuer:

- `lock`
- `unlock`

Die Hooks sind ueber `lock_sound` und `unlock_sound` konfigurierbar und koennen spaeter mit eigenen Sound-Einstellungen erweitert werden.
]],
  },
  {
    path = "docs/update_system.md",
    content = [[
# ShadowOS Update-System

Das Update-System ist eine separate Infrastruktur-Komponente des Installers.

Zusaetzlich gibt es ein eigenstaendiges Update-Paket:

- `dist/shadowos_update.lua`
- `outputs/shadowos_update.lua`

Dieses Paket ist fuer bestehende Installationen gedacht und fuehrt kein Ersteinrichtungs-Setup aus. Details stehen in `docs/update_package.md`.

## Modi

Wenn ShadowOS noch nicht installiert ist, startet der Installer eine normale Neuinstallation.

Wenn ShadowOS bereits installiert ist, bietet der Installer drei Optionen:

- ShadowOS aktualisieren
- ShadowOS reparieren
- ShadowOS neu installieren

## Update

Der Update-Modus aktualisiert Systemdateien, Apps, Bibliotheken, Sprachdateien, Themes und weitere verwaltete Laufzeitdateien.

Benutzerdaten bleiben erhalten:

- Sprache
- Theme
- Wallpaper
- Hostname
- Benutzername
- Passwort
- Desktop-Layout
- App-Sichtbarkeit
- Kontakte
- Notizen
- Logs
- Changelog-Daten
- Statistik-Daten
- zukuenftige ShadowNet-Daten

## Reparatur

Der Reparaturmodus schreibt verwaltete Systemdateien erneut.

Damit koennen fehlende Dateien wiederhergestellt und beschaedigte Dateien ersetzt werden. Einstellungen und Benutzerdaten bleiben erhalten.

## Backup und Snapshot

Vor Update, Reparatur oder Neuinstallation einer bestehenden Installation werden erstellt:

- ein Snapshot unter `data/snapshots`
- ein Backup unter `data/backups`

Bei Fehlern nennt der Installer den Backup-Pfad, damit eine Wiederherstellung moeglich bleibt.

## Migration

Beim Update werden vorhandene Einstellungen migriert:

- bekannte Werte werden uebernommen
- fehlende Werte werden mit Defaults ergaenzt
- die Versionsnummer wird auf die neue ShadowOS-Version gesetzt
- entfernte Konfigurationswerte werden bereinigt

## Manifest

Der Installer schreibt `data/update_manifest.cfg`.

Dieses Manifest dient dazu, bei spaeteren Updates geaenderte, neue und entfernte verwaltete Dateien zu erkennen.
]],
  },
  {
    path = "docs/changelog_system.md",
    content = [[
# ShadowOS Changelog-System

Status: Phase 5

## Zweck

Das Changelog-System speichert lokal, welche Version installiert ist, welche Updates durchgefuehrt wurden und ob fuer eine neue Version spaeter ein "Was ist neu?"-Fenster angezeigt werden soll.

## Zentrale Versionsquelle

Zur Laufzeit gelten:

- `kernel.version` als technische Build-Version
- `kernel.display_version` als sichtbare ShadowOS-Version

Changelog und Statistics lesen diese Werte ueber den Kernel. Die lokale Update-Historie liegt separat in `data/changelog.cfg`.

## Lokales Datenformat

`data/changelog.cfg` ist eine serialisierte Lua-Tabelle:

- `schema_version`
- `current_version`
- `display_version`
- `build_version`
- `installed_at`
- `last_update`
- `last_seen_version`
- `pending_whats_new`
- `pending_version`
- `updates`
- `developer_notes`

`updates` enthaelt Eintraege mit:

- `from_version`
- `to_version`
- `display_version`
- `installed_at`
- `source`
- `changed_count`
- `added_count`
- `removed_count`
- `note`

## Update-Integration

Installer und eigenstaendiges Update-Paket migrieren `data/changelog.cfg`, erhalten bestehende Daten und erzeugen bei Update/Reparatur lokale Eintraege.

## Was-ist-neu-Infrastruktur

Der Manager kann erkennen, ob `pending_whats_new` aktiv ist. Das automatische Popup ist vorbereitet, wird in Phase 5 aber noch nicht automatisch angezeigt.
]],
  },
  {
    path = "docs/contacts_system.md",
    content = [[
# ShadowOS Kontakte-System

Phase 6 fuehrt eine lokale Kontaktverwaltung ein.

## Daten

Kontakte werden in `data/contacts.cfg` gespeichert und durch das Update-System geschuetzt.

Unterstuetzte Felder:

- ID
- Name
- Spitzname
- Beschreibung
- Notizen
- Standort
- Fraktion
- Firma
- Telefonnummer
- E-Mail
- Hostname
- ShadowNet-ID
- ShadowNet-Name
- Status
- Tags

## Bedienung

Die Kontakte-App unterstuetzt:

- Kontakt erstellen
- Kontakt bearbeiten
- Kontakt loeschen mit Bestaetigung
- Suche nach Name, Spitzname, Firma und Fraktion
- Scrollbare Liste
- Detailansicht
- Touch-Bedienung auf Monitoren

## ShadowNet-Vorbereitung

ShadowNet-ID und ShadowNet-Name sind bereits als optionale Felder vorhanden.
Es gibt in Phase 6 noch keine Netzwerkfunktion fuer Kontakte.
]],
  },
  {
    path = "docs/shadownet_architecture.md",
    content = [[
# ShadowNet Architektur und Infrastruktur

Stand: Phase 8.4

## Ziel

ShadowNet wird als lokales Daten- und Kommunikationskonzept vorbereitet.
In Phase 7 gibt es keine echte Netzwerkkommunikation.
Auch in Phase 8.4 bleibt ShadowNet lokal. Firmen- und Fraktions-Apps nutzen nur lokale Daten.

Nicht umgesetzt:

- kein Rednet
- kein Server
- keine externen Verbindungen
- keine Internet-Simulation
- keine Remote-Funktionen

Umgesetzt ist die lokale Infrastruktur fuer Datenmodelle, Migration und spaetere Erweiterungen.
Seit Phase 8.2 ist lokale Nachrichtenverwaltung sichtbar nutzbar.
Seit Phase 8.3 ist lokale Firmenverwaltung sichtbar nutzbar.
Seit Phase 8.4 ist lokale Fraktionsverwaltung sichtbar nutzbar.

## Dateien

ShadowNet-Daten liegen unter `data/shadownet/`.

Geplante und vorbereitete Dateien:

- `metadata.cfg`
- `profiles.cfg`
- `messages.cfg`
- `companies.cfg`
- `factions.cfg`
- `permissions.cfg`

Das Update-System erhaelt den kompletten Ordner `data/shadownet/`.

## ID-System

Empfohlenes ShadowNet-ID-Format:

```text
SN-1001
SN-1002
SN-1003
```

Das Format ist in `metadata.cfg` als `SN-%04d` dokumentiert.
Phase 7 vergibt IDs noch nicht automatisch.

## Profile

Ein Profil beschreibt eine ShadowNet-Identitaet.

Felder:

- `shadownet_id`
- `shadownet_name`
- `display_name`
- `username`
- `description`
- `company`
- `faction`
- `location`
- `contact`
- `status`
- `role`
- `tags`
- `created_at`
- `updated_at`

Statuswerte:

- `active`
- `inactive`
- `hidden`
- `blocked`

## Nachrichten

Nachrichten sind nur als Datenmodell vorbereitet.

Felder:

- `id`
- `sender`
- `recipient`
- `timestamp`
- `subject`
- `text`
- `status`

Statuswerte:

- `draft`
- `unread`
- `read`
- `archived`

Seit Phase 8.2 gibt es eine lokale App `ShadowNet Messages`.
Sie nutzt weiterhin keine Netzwerkkommunikation.
Nachrichten werden lokal in `data/shadownet/messages.cfg` gespeichert.

Lokale Bereiche:

- `Posteingang`
- `Gesendet`
- `Entwuerfe`
- `Archiv`

Zusaetzliche lokale Verwaltungsfelder:

- `folder`
- `local_sender`
- `shadow_time`

## Firmen

Felder:

- `id`
- `name`
- `short_description`
- `long_description`
- `description`
- `members`
- `owner`
- `faction_id`
- `founded_at`
- `status`
- `tags`
- `created_at`
- `updated_at`

Seit Phase 8.3 gibt es die lokale App `Firmen`.
Sie nutzt weiterhin keine Netzwerkkommunikation.
Firmen werden lokal in `data/shadownet/companies.cfg` gespeichert.

Lokale Firmenfelder:

- Firmenname
- Kurzbeschreibung
- ausfuehrliche Beschreibung
- Eigentuemer
- Gruendungsdatum aus der ShadowOS-Zeitbasis
- optionale Fraktion
- Status `active` oder `inactive`
- Tags

Mitglieder werden nicht als Kontaktkopien gespeichert.
Eine Firma speichert pro Mitglied nur eine Kontakt-Verknuepfung:

```lua
{
  contact_id = "ada",
  role = "manager",
}
```

Name, ShadowNet-ID und ShadowNet-Name werden bei der Anzeige aus `data/contacts.cfg` gelesen.
Dadurch kann ein Kontakt mehreren Firmen angehoeren, ohne doppelt gepflegt zu werden.

Vorbereitete Standardrollen:

- `owner` = Eigentuemer
- `director` = Geschaeftsfuehrer
- `manager` = Manager
- `employee` = Mitarbeiter
- `guest` = Gast

Weitere Rollen koennen spaeter ergaenzt werden, ohne das Datenformat umzubauen.

Eine Firma kann optional genau einer Fraktion zugeordnet werden.
Die Firma speichert dafuer `faction_id`.
Die Fraktion speichert dieselbe Verknuepfung in ihrer `companies`-Liste.
Die Apps synchronisieren beide Richtungen.

## Fraktionen

Felder:

- `id`
- `name`
- `short_description`
- `long_description`
- `description`
- `founder`
- `founded_at`
- `status`
- `members`
- `ranks`
- `companies`
- `tags`
- `created_at`
- `updated_at`

Seit Phase 8.4 gibt es die lokale App `Fraktionen`.
Sie nutzt weiterhin keine Netzwerkkommunikation.
Fraktionen werden lokal in `data/shadownet/factions.cfg` gespeichert.

Lokale Fraktionsfelder:

- Fraktionsname
- Kurzbeschreibung
- ausfuehrliche Beschreibung
- Gruender
- Gruendungsdatum aus der ShadowOS-Zeitbasis
- Status `active` oder `inactive`
- Tags

Mitglieder werden nicht als Kontaktkopien gespeichert.
Eine Fraktion speichert pro Mitglied nur eine Kontakt-Verknuepfung:

```lua
{
  contact_id = "ada",
  rank = "officer",
}
```

Name, ShadowNet-ID und ShadowNet-Name werden bei der Anzeige aus `data/contacts.cfg` gelesen.
Dadurch kann ein Kontakt mehreren Fraktionen angehoeren, ohne doppelt gepflegt zu werden.

Vorbereitete Standardraenge:

- `founder` = Gruender
- `deputy` = Stellvertreter
- `administrator` = Administrator
- `officer` = Offizier
- `member` = Mitglied
- `recruit` = Rekrut

Firmenzuordnung:

```lua
{
  companies = {
    "ada-engines",
  },
}
```

Eine Firma gehoert maximal einer Fraktion.
Beim Zuordnen wird dieselbe Firma aus anderen Fraktionen entfernt.

## Berechtigungsmodell

Phase 7 bereitet ein einfaches Rollenmodell vor:

- `user`
- `moderator`
- `administrator`

Dieses Modell ist noch nicht OS-weit aktiv.
Es dient spaeter fuer ShadowNet-Apps, Moderation, Gruppen und Administrationswerkzeuge.

## Kontakte-Integration

Kontakte besitzen bereits:

- `shadownet_id`
- `shadownet_name`

ShadowNet wertet diese Felder als Kontakt-Verknuepfungen aus.
Kontakte werden dadurch nicht automatisch in Profile umgewandelt.

Grund:

- Kontakte sind lokale Personen-/Adressbuchdaten.
- Profile sind spaeter echte ShadowNet-Identitaeten.
- Die Trennung verhindert versehentliche Datenmigration oder falsche Netzidentitaeten.

## Migration

Der Manager normalisiert beim Laden:

- listenbasierte Tabellen
- tabellenbasierte Datensaetze
- fehlende Schema-Metadaten
- alte Feldnamen wie `from`, `to`, `body`
- Tags als String oder Liste

Wenn Migration notwendig ist, wird die jeweilige Datei lokal neu gespeichert.

## Entwicklermodus

ShadowNet kann spaeter sinnvoll im Entwicklermodus sichtbar gemacht werden.

Empfohlene spaetere Diagnosepunkte:

- Anzahl Profile
- Anzahl Firmen
- Anzahl Fraktionen
- Anzahl vorbereiteter Nachrichten
- Schema-Version
- Datenpfade
- Kontakt-Verknuepfungen
- Migrationseintraege

In Phase 7 wird dies nur dokumentiert und noch nicht als UI umgesetzt.

## Erweiterungsreihenfolge

Empfohlene spaetere Reihenfolge:

1. ShadowNet Status-/Diagnoseansicht
2. Profilverwaltung
3. Firmen- und Fraktionsverwaltung
4. lokaler Nachrichtenverlauf
5. Device Scanner
6. Discovery-Protokoll
7. Messenger
8. Dateitransfer
9. Remote Desktop und Remote Shell nur mit Zustimmung

## Risiken

- Wenn Kontakte und Profile zu frueh vermischt werden, koennen falsche Identitaeten entstehen.
- Netzwerkfunktionen duerfen erst nach klarer Zustimmung und Sicherheitsmodell folgen.
- Remote-Funktionen brauchen spaeter ausdrueckliche Freigabe und Sitzungszustimmung.
- Grosse Datenbanken muessen spaeter mit Speicherlimits und Rotation geplant werden.

## Empfehlung

ShadowNet sollte zuerst lokal stabil bleiben.
Erst danach sollten Discovery, Messaging und Netzwerkdienste folgen.
]],
  },
  {
    path = "docs/developer_tools.md",
    content = [[
# ShadowOS Developer Tools

Stand: Phase 8.5

## Vorhandener Entwicklermodus vor Phase 8.5

Der Entwicklermodus war bereits als Setting `developer_mode` vorhanden.

Bereits vorhanden waren:

- `system/developer_tools.lua`
- `apps/dev_tools.lua`
- `apps/devtools.app`
- API-Funktionen `getDeveloperStatus()` und `listRecentEvents()`
- Event-Aufzeichnung im Kernel
- Zugriff auf Performance-, Redraw-, Prozess-, Backup- und Crash-Daten

Die bisherige App war eine kleine Statusansicht mit Tastaturkuerzeln. Sie war noch nicht vollstaendig als Admin-/Entwicklerwerkzeug ausgebaut.

## Neue Funktionen in Phase 8.5

- Developer Tools sind nur bei aktivem Entwicklermodus sichtbar und startbar.
- Neue DevMode-Einstellungen:
  - `developer_show_debug`
  - `developer_performance_monitor`
  - `developer_tools_visible`
- Systemuebersicht mit Version, Build, Uptime, Speicher, Apps, Kontakte, Firmen, Fraktionen und ShadowNet-Nachrichten.
- Log Viewer fuer Dateien aus `data/logs`.
- Crash Report Viewer fuer Dateien aus `data/crashes`.
- Performance Monitor mit Speicher, Uptime, Redraw-Intervall, Auto-Timer, Draw-Werten, Fensteranzahl und registrierten Apps.
- ShadowNet Diagnose fuer Profile, Nachrichten, Firmen, Fraktionen und Verknuepfungsfehler.
- Datenbank-/Dateipruefung fuer Kontakte, Firmen, Fraktionen, Nachrichten, Statistics, Einstellungen, App-State und Desktop-Icons.

## Sicherheitsmodell

Alle Entwicklerfunktionen bleiben lokal.

Im normalen Modus:

- Developer Tools werden nicht im App-Manager angezeigt.
- Developer Tools werden nicht auf dem Desktop gezeichnet.
- Developer Tools koennen nicht gestartet werden.
- Diagnose-API gibt keine Daten aus.

Im Entwicklermodus:

- Developer Tools werden sichtbar, falls `developer_tools_visible` aktiv ist.
- Logs koennen angesehen und nach Sicherheitsabfrage geloescht werden.
- Crash Reports koennen angesehen und nach Sicherheitsabfrage geloescht werden.
- Diagnosen melden Probleme nur, sie reparieren nichts automatisch.

## Zukuenftige sinnvolle Erweiterungen

- Exportierbarer Diagnosebericht
- Update-Diagnose mit Manifestvergleich
- Plugin-Diagnose ab Phase 8.6
- ShadowNet-Netzwerkdiagnose in spaeteren Netzwerkphasen
- Performance-Historie statt nur Live-Werte
- Rechtebasierte Admin-Rollen
]],
  },
  {
    path = "plugins/example_tools.cfg",
    content = [[
{
  id = "example_tools",
  name = "Beispiel-Werkzeuge",
  version = "0.1.0",
  author = "ShadowOS",
  description = "Sicheres Beispielplugin fuer Phase 4.",
  active = false,
  commands = {
    {
      name = "hello-plugin",
      description = "Beispielkommando ohne Codeausfuehrung.",
    },
  },
  widgets = {
    {
      name = "status-mini",
      description = "Beispielwidget als Metadatenplatzhalter.",
    },
  },
}
]],
  },
  {
    path = "data/app_state.cfg",
    content = [[
{
  factions = {
    installed = true,
    active = true,
  },
  printer = {
    installed = true,
    active = true,
  },
  devtools = {
    installed = true,
    active = true,
  },
  paint = {
    installed = true,
    active = true,
  },
  companies = {
    installed = true,
    active = true,
  },
  wallpaper_platform = {
    installed = true,
    active = true,
  },
  changelog = {
    installed = true,
    active = true,
  },
  files = {
    installed = true,
    active = true,
  },
  calculator = {
    installed = true,
    active = true,
  },
  settings = {
    installed = true,
    active = true,
  },
  appmanager = {
    installed = true,
    active = true,
  },
  terminal = {
    installed = true,
    active = true,
  },
  packages = {
    installed = true,
    active = true,
  },
  shadownet_messages = {
    installed = true,
    active = true,
  },
  shadowpaint_pro = {
    installed = true,
    active = true,
  },
  browser = {
    installed = true,
    active = true,
  },
  chat = {
    installed = true,
    active = true,
  },
  notes = {
    installed = true,
    active = true,
  },
  snake = {
    installed = true,
    active = true,
  },
  contacts = {
    installed = true,
    active = true,
  },
  games = {
    installed = true,
    active = true,
  },
  statistics = {
    installed = true,
    active = true,
  },
}]],
  },
  {
    path = "data/app_store.cfg",
    content = [[
{
  {
    name = "Notizen Demo",
    app = {
      permissions = {
        "filesystem",
        "notifications",
      },
      name = "Notizen Demo",
      entry = "apps/notes.lua",
      author = "ShadowOS",
      icon = "N",
      description = "Demo-App auf Basis der Notizen-App.",
      version = "0.1.1",
      category = "tools",
      id = "notes_demo",
    },
    author = "ShadowOS",
    type = "app",
    description = "Demo-Paket fuer die lokale Notizen-App.",
    version = "0.1.1",
    id = "notes_demo",
  },
}
]],
  },
  {
    path = "data/desktop_icons.cfg",
    content = [[
{
  {
    id = "terminal",
    y = 5,
    label = "Terminal",
    symbol = ">",
    x = 2,
    app_id = "terminal",
  },
  {
    id = "files",
    y = 8,
    label = "Dateien",
    symbol = "#",
    x = 2,
    app_id = "files",
  },
  {
    id = "settings",
    y = 11,
    label = "Setup",
    symbol = "*",
    x = 2,
    app_id = "settings",
  },
  {
    id = "chat",
    y = 14,
    label = "Chat",
    symbol = "@",
    x = 2,
    app_id = "chat",
  },
  {
    id = "packages",
    y = 5,
    label = "Pakete",
    symbol = "+",
    x = 16,
    app_id = "packages",
  },
  {
    id = "devtools",
    y = 8,
    label = "Dev",
    symbol = "D",
    x = 16,
    app_id = "devtools",
  },
  {
    id = "notes",
    y = 11,
    label = "Notizen",
    symbol = "N",
    x = 16,
    app_id = "notes",
  },
  {
    id = "calculator",
    y = 14,
    label = "Rechner",
    symbol = "=",
    x = 16,
    app_id = "calculator",
  },
  {
    id = "games",
    y = 5,
    label = "Spiele",
    symbol = "G",
    x = 30,
    app_id = "games",
  },
  {
    id = "appmanager",
    y = 8,
    label = "Apps",
    symbol = "A",
    x = 30,
    app_id = "appmanager",
  },
  {
    id = "changelog",
    y = 11,
    label = "Change",
    symbol = "C",
    x = 30,
    app_id = "changelog",
  },
  {
    id = "contacts",
    y = 14,
    label = "Kontakte",
    symbol = "&",
    x = 30,
    app_id = "contacts",
  },
  {
    id = "companies",
    y = 5,
    label = "Firmen",
    symbol = "F",
    x = 2,
    app_id = "companies",
  },
  {
    id = "factions",
    y = 8,
    label = "Fraktion",
    symbol = "R",
    x = 2,
    app_id = "factions",
  },
}]],
  },
  {
    path = "data/installed_packages.cfg",
    content = [[
{}
]],
  },
  {
    path = "data/plugin_state.cfg",
    content = [[
{
  example_tools = {
    active = false,
  },
}
]],
  },
  {
    path = "data/recovery_state.cfg",
    content = [[
{
  last_action = "normal",
  safe_mode = false,
}
]],
  },
  {
    path = "data/monitor_layout.cfg",
    content = [[
{
  roles = {},
}
]],
  },
  {
    path = "data/settings.cfg",
    content = [[
{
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
]],
  },
  {
    path = "data/contacts.cfg",
    content = [[
{}
]],
  },
  {
    path = "data/chat_history.cfg",
    content = [[
{}
]],
  },
  {
    path = "data/lang/de.lua",
    content = [[
return {
  ["desktop.subtitle"] = "Alpha 1.1",
  ["desktop.ready"] = "Bereit",
  ["taskbar.start"] = "[Start]",
  ["start.title"] = "ShadowOS Start",
  ["start.settings"] = "Einstellungen",
  ["start.app_manager"] = "App-Manager",
  ["start.lock"] = "PC sperren",
  ["start.exit"] = "ShadowOS verlassen",
  ["start.reboot"] = "Neu starten",
  ["start.shutdown"] = "Herunterfahren",
  ["lock.wrong_password"] = "Passwort falsch",
  ["clock.title"] = "ShadowOS Info",
  ["clock.time"] = "Uhrzeit",
  ["clock.date"] = "Datum",
  ["clock.mc_day"] = "MC-Tag",
  ["clock.uptime"] = "Uptime",
  ["clock.computer"] = "Computer-ID",
  ["clock.hostname"] = "Hostname",
  ["clock.network"] = "Netzwerk",
  ["status.online"] = "online",
  ["status.offline"] = "offline",

  ["settings.help"] = "Klick auf Eintrag, Pfeile zum Scrollen.",
  ["settings.back"] = "R: zurueck",
  ["settings.language"] = "Sprache",
  ["settings.ui_scale"] = "UI-Skalierung",
  ["settings.minecraft_day"] = "Minecraft-Tag",
  ["settings.minecraft_date"] = "Minecraft-Datum",
  ["settings.wallpaper_select"] = "Wallpaper-Auswahl",
  ["settings.devices"] = "Geraete",
  ["settings.printers"] = "Drucker",
  ["settings.speakers"] = "Speaker",
  ["settings.peripherals"] = "Peripherie",
  ["settings.displays"] = "Displays",
  ["settings.scale.small"] = "Klein",
  ["settings.scale.normal"] = "Normal",
  ["settings.scale.large"] = "Gross",
  ["settings.language_changed"] = "Sprache gespeichert.",
  ["settings.scale_changed"] = "UI-Skalierung gespeichert.",
  ["settings.mc_day_changed"] = "Minecraft-Tag gespeichert.",
  ["settings.wallpaper_hint"] = "Wallpaper per Klick auswaehlen.",
  ["settings.wallpaper_restore"] = "Standard-Wallpaper wiederhergestellt.",
  ["settings.wallpaper_current"] = "Aktuell",
  ["settings.wallpaper_preview"] = "Vorschau",
  ["settings.default"] = "Standard",

  ["app_manager.title"] = "App-Manager",
  ["app_manager.search"] = "Suche",
  ["app_manager.category"] = "Kategorie",
  ["app_manager.all"] = "Alle",
  ["app_manager.desktop_on"] = "Desktop: an",
  ["app_manager.desktop_off"] = "Desktop: aus",
  ["app_manager.hidden"] = "inaktiv",
  ["app_manager.help"] = "Tippen sucht, Tab Filter, Enter startet, D Desktop, A aktiv.",
  ["category.system"] = "System",
  ["category.network"] = "Netzwerk",
  ["category.tools"] = "Tools",
  ["category.games"] = "Spiele",
  ["category.media"] = "Medien",
  ["category.development"] = "Entwicklung",

  ["games.title"] = "Spiele",
  ["games.help"] = "Enter startet das ausgewaehlte Spiel.",
  ["snake.title"] = "Snake",
  ["snake.score"] = "Punkte",
  ["snake.game_over"] = "Game Over - R/Enter fuer Neustart",
  ["paint.title"] = "Paint",
  ["paint.help"] = "Maus zeichnet. S speichern, L laden, W Wallpaper, N neu.",
  ["printer.title"] = "Drucker",
  ["printer.none"] = "Keine Drucker erkannt.",
  ["printer.help"] = "R Scan, D Standard, T Text, F Datei, P Drucken.",
  ["files.trash"] = "Papierkorb",
  ["files.path"] = "Pfad",
  ["chat.room"] = "Raum",
  ["chat.contacts"] = "Kontakte",
  ["notes.title"] = "Notizen",
  ["placeholder.future"] = "Zukunftsprojekt vorbereitet.",

  ["app.terminal.name"] = "Terminal",
  ["app.files.name"] = "Dateien",
  ["app.settings.name"] = "Einstellungen",
  ["app.chat.name"] = "Chat",
  ["app.packages.name"] = "Pakete",
  ["app.notes.name"] = "Notizen",
  ["app.calculator.name"] = "Rechner",
  ["app.games.name"] = "Spiele",
  ["app.devtools.name"] = "Developer Tools",
  ["app.appmanager.name"] = "App-Manager",
  ["app.snake.name"] = "Snake",
  ["app.paint.name"] = "Paint",
  ["app.printer.name"] = "Drucker",
  ["app.browser.name"] = "Browser",
  ["app.shadowpaint_pro.name"] = "ShadowPaint Pro",
  ["app.wallpaper_platform.name"] = "Wallpaper-Plattform",
  ["app.statistics.name"] = "ShadowOS Statistics",
  ["app.changelog.name"] = "Changelog",
  ["app.contacts.name"] = "Kontakte",
}
]],
  },
  {
    path = "data/lang/en.lua",
    content = [[
return {
  ["desktop.subtitle"] = "Alpha 1.1",
  ["desktop.ready"] = "Ready",
  ["taskbar.start"] = "[Start]",
  ["start.title"] = "ShadowOS Start",
  ["start.settings"] = "Settings",
  ["start.app_manager"] = "App Manager",
  ["start.lock"] = "Lock PC",
  ["start.exit"] = "Leave ShadowOS",
  ["start.reboot"] = "Restart",
  ["start.shutdown"] = "Shutdown",
  ["lock.wrong_password"] = "Wrong password",
  ["clock.title"] = "ShadowOS Info",
  ["clock.time"] = "Time",
  ["clock.date"] = "Date",
  ["clock.mc_day"] = "MC day",
  ["clock.uptime"] = "Uptime",
  ["clock.computer"] = "Computer ID",
  ["clock.hostname"] = "Hostname",
  ["clock.network"] = "Network",
  ["status.online"] = "online",
  ["status.offline"] = "offline",

  ["settings.help"] = "Click an entry, use arrows to scroll.",
  ["settings.back"] = "R: back",
  ["settings.language"] = "Language",
  ["settings.ui_scale"] = "UI scale",
  ["settings.minecraft_day"] = "Minecraft day",
  ["settings.minecraft_date"] = "Minecraft date",
  ["settings.wallpaper_select"] = "Wallpaper selection",
  ["settings.devices"] = "Devices",
  ["settings.printers"] = "Printers",
  ["settings.speakers"] = "Speakers",
  ["settings.peripherals"] = "Peripherals",
  ["settings.displays"] = "Displays",
  ["settings.scale.small"] = "Small",
  ["settings.scale.normal"] = "Normal",
  ["settings.scale.large"] = "Large",
  ["settings.language_changed"] = "Language saved.",
  ["settings.scale_changed"] = "UI scale saved.",
  ["settings.mc_day_changed"] = "Minecraft day saved.",
  ["settings.wallpaper_hint"] = "Click a wallpaper to apply it.",
  ["settings.wallpaper_restore"] = "Default wallpaper restored.",
  ["settings.wallpaper_current"] = "Current",
  ["settings.wallpaper_preview"] = "Preview",
  ["settings.default"] = "Default",

  ["app_manager.title"] = "App Manager",
  ["app_manager.search"] = "Search",
  ["app_manager.category"] = "Category",
  ["app_manager.all"] = "All",
  ["app_manager.desktop_on"] = "Desktop: on",
  ["app_manager.desktop_off"] = "Desktop: off",
  ["app_manager.hidden"] = "disabled",
  ["app_manager.help"] = "Type to search, Tab filter, Enter launch, D desktop, A active.",
  ["category.system"] = "System",
  ["category.network"] = "Network",
  ["category.tools"] = "Tools",
  ["category.games"] = "Games",
  ["category.media"] = "Media",
  ["category.development"] = "Development",

  ["games.title"] = "Games",
  ["games.help"] = "Press Enter to launch the selected game.",
  ["snake.title"] = "Snake",
  ["snake.score"] = "Score",
  ["snake.game_over"] = "Game over - R/Enter to restart",
  ["paint.title"] = "Paint",
  ["paint.help"] = "Mouse draws. S save, L load, W wallpaper, N new.",
  ["printer.title"] = "Printer",
  ["printer.none"] = "No printers found.",
  ["printer.help"] = "R scan, D default, T text, F file, P print.",
  ["files.trash"] = "Trash",
  ["files.path"] = "Path",
  ["chat.room"] = "Room",
  ["chat.contacts"] = "Contacts",
  ["notes.title"] = "Notes",
  ["placeholder.future"] = "Future project prepared.",

  ["app.terminal.name"] = "Terminal",
  ["app.files.name"] = "Files",
  ["app.settings.name"] = "Settings",
  ["app.chat.name"] = "Chat",
  ["app.packages.name"] = "Packages",
  ["app.notes.name"] = "Notes",
  ["app.calculator.name"] = "Calculator",
  ["app.games.name"] = "Games",
  ["app.devtools.name"] = "Developer Tools",
  ["app.appmanager.name"] = "App Manager",
  ["app.snake.name"] = "Snake",
  ["app.paint.name"] = "Paint",
  ["app.printer.name"] = "Printer",
  ["app.browser.name"] = "Browser",
  ["app.shadowpaint_pro.name"] = "ShadowPaint Pro",
  ["app.wallpaper_platform.name"] = "Wallpaper Platform",
  ["app.statistics.name"] = "ShadowOS Statistics",
  ["app.changelog.name"] = "Changelog",
  ["app.contacts.name"] = "Contacts",
}
]],
  },
  {
    path = "data/themes/shadow_dark.cfg",
    content = [[
{
  border_inactive = 128,
  success = 32,
  border = 512,
  taskbar = 128,
  notification = 2048,
  taskbar_active = 2048,
  error = 16384,
  muted = 128,
  menu = 128,
  desktop_text = 256,
  accent = 512,
  background = 32768,
  title_inactive = 128,
  window_inactive = 128,
  id = "shadow_dark",
  text = 256,
  warning = 16,
  name = "ShadowOS Dark",
  title = 2048,
  window = 32768,
}
]],
  },
  {
    path = "data/themes/kali_inspired.cfg",
    content = [[
{
  border_inactive = 128,
  success = 32,
  border = 8,
  taskbar = 2048,
  notification = 512,
  taskbar_active = 512,
  error = 16384,
  muted = 256,
  menu = 2048,
  desktop_text = 8,
  accent = 512,
  background = 32768,
  title_inactive = 2048,
  window_inactive = 128,
  id = "kali_inspired",
  text = 1,
  warning = 16,
  name = "Kali Inspired",
  title = 512,
  window = 32768,
}
]],
  },
  {
    path = "data/themes/matrix.cfg",
    content = [[
{
  border_inactive = 8192,
  success = 32,
  border = 32,
  taskbar = 8192,
  notification = 8192,
  taskbar_active = 32,
  error = 16384,
  muted = 8192,
  menu = 8192,
  desktop_text = 32,
  accent = 32,
  background = 32768,
  title_inactive = 128,
  window_inactive = 128,
  id = "matrix",
  text = 32,
  warning = 16,
  name = "Matrix",
  title = 8192,
  window = 32768,
}
]],
  },
  {
    path = "data/themes/retro.cfg",
    content = [[
{
  border_inactive = 128,
  success = 32,
  border = 2,
  taskbar = 4096,
  notification = 2,
  taskbar_active = 2,
  error = 16384,
  muted = 256,
  menu = 4096,
  desktop_text = 1,
  accent = 2,
  background = 2048,
  title_inactive = 128,
  window_inactive = 128,
  id = "retro",
  text = 1,
  warning = 16,
  name = "Retro",
  title = 4096,
  window = 32768,
}
]],
  },
  {
    path = "data/wallpapers/shadowos.nfp",
    content = [[
111111111111111111111111111111111111
111111111111111111111111111111111111
111188888881111111111111188888881111
111888888888111111111111888888888111
118888111888811111111118888111888811
118881111188811111111118881111188811
118888111888811111111118888111888811
111888888888111111111111888888888111
111188888881111111111111188888881111
111111111111111111111111111111111111
111111111111111111111111111111111111
]],
  },
  {
    path = "data/notes/.keep",
    content = [[

]],
  },
  {
    path = "data/trash/.keep",
    content = [[

]],
  },
  {
    path = "data/games/.keep",
    content = [[

]],
  },
  {
    path = "data/paint/.keep",
    content = [[
keep
]],
  },
  {
    path = "data/changelog/.keep",
    content = [[

]],
  },
  {
    path = "data/shadownet/.keep",
    content = [[

]],
  },
}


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
