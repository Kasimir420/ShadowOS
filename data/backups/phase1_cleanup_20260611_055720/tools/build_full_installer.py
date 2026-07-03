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
    "apps/terminal.app",
    "apps/files.app",
    "apps/settings.app",
    "apps/chat.app",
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
    "apps/games/.keep",
    "docs/future_projects.md",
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
    "data/themes",
    "data/wallpapers",
]

CLEAN_OVERRIDES = {
    "data/settings.cfg": """{
  language = "de",
  ui_scale = "normal",
  font_style = "standard",
  username = "user",
  version = "0.1.1",
  developer_mode = false,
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
  system_sound_volume = 1,
  auto_redraw_interval = 1,
  update_channel = "stable",
  minecraft_day = 0,
  default_printer = "",
  auto_login = true,
  screensaver_enabled = true,
  screensaver = "matrix",
  password = "",
  desktop_auto_arrange = true,
  desktop_icon_spacing = 12,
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

local function unique_backup_dir()
  local stamp = "install_" .. tostring(os.epoch and os.epoch("utc") or math.floor(os.clock() * 100000))
  local base = fs.combine("data/backups", stamp)
  local candidate = base
  local index = 1
  while fs.exists(candidate) do
    candidate = base .. "_" .. tostring(index)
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
    "data/installed_packages.cfg",
    "data/plugin_state.cfg",
    "data/recovery_state.cfg",
    "data/monitor_layout.cfg",
    "data/contacts.cfg",
    "data/chat_history.cfg",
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

local function settings_content(setup)
  local sound_enabled = setup.sound_enabled ~= false
  local boot_sound = sound_enabled and setup.boot_sound ~= false
  local shutdown_sound = sound_enabled and setup.shutdown_sound ~= false
  local values = {
    language = setup.language or "de",
    ui_scale = setup.ui_scale or "normal",
    font_style = setup.font_style or "standard",
    username = setup.username or "user",
    version = VERSION,
    developer_mode = false,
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
    system_sound_volume = sound_enabled and 1 or 0,
    auto_redraw_interval = 1,
    update_channel = "stable",
    minecraft_day = 0,
    default_printer = "",
    auto_login = setup.login_enabled ~= true,
    screensaver_enabled = setup.screensaver ~= "off",
    screensaver = setup.screensaver == "off" and "logo" or (setup.screensaver or "matrix"),
    desktop_auto_arrange = true,
    desktop_icon_spacing = 12,
  }
  local order = {
    "language", "ui_scale", "font_style", "username", "version", "developer_mode", "wallpaper",
    "network_autostart", "nickname", "network_status", "login_enabled", "password", "hostname",
    "theme", "modem_side", "boot_animation", "boot_animation_duration", "shutdown_animation",
    "boot_sound", "shutdown_sound", "system_sound_volume", "auto_redraw_interval", "update_channel",
    "minecraft_day", "default_printer", "auto_login", "screensaver_enabled", "screensaver",
    "desktop_auto_arrange", "desktop_icon_spacing",
  }
  local lines = { "{" }
  for _, key in ipairs(order) do
    table.insert(lines, "  " .. key .. " = " .. serialize_value(values[key]) .. ",")
  end
  table.insert(lines, "}")
  table.insert(lines, "")
  return table.concat(lines, "\\n")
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
    font_style = "standard",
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
    { key = "font_style", kind = "option", title = "Schriftstil", options = { { label = "Standard", value = "standard" }, { label = "Modern", value = "modern" }, { label = "Retro", value = "retro" }, { label = "Terminal", value = "terminal" } } },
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
"""


INSTALLER_FOOTER = """
local function install()
  local selected_monitors = choose_monitors()
  local installer_on_monitor = apply_installer_display(selected_monitors)

  term.setTextColor(colors.cyan)
  println("ShadowOS Vollinstallation startet.")
  term.setTextColor(colors.white)
  println("Version: " .. VERSION)
  if installer_on_monitor then
    println("Setup-Ausgabe auf Monitor: " .. table.concat(selected_monitors, ","))
  end

  ensure_dir("data/logs")
  local backup_dir = backup_existing()
  if backup_dir then
    println("Backup erstellt: /" .. backup_dir)
  end

  clean_runtime_paths()
  for _, dir in ipairs(DIRS) do
    ensure_dir(dir)
  end

  for index, file in ipairs(FILES) do
    write_file(file.path, file.content)
    if index % 10 == 0 then
      println("Dateien geschrieben: " .. tostring(index) .. "/" .. tostring(#FILES))
    end
  end

  write_file("data/monitor_layout.cfg", monitor_layout_content(selected_monitors))

  local setup = run_setup_wizard()
  write_file("data/settings.cfg", settings_content(setup))
  write_file("data/desktop_icons.cfg", desktop_icons_content(setup.desktop_icons))
  append_log("Setup abgeschlossen: " .. tostring(setup.language) .. " " .. tostring(setup.theme))

  local startup_content = final_startup()
  write_file("startup", startup_content)
  write_file("startup.lua", startup_content)
  append_log("ShadowOS installiert. Dateien: " .. tostring(#FILES))

  local missing = {}
  for _, path in ipairs(REQUIRED) do
    if not fs.exists(path) then
      table.insert(missing, path)
    end
  end
  if #missing > 0 then
    term.setTextColor(colors.red)
    println("Installation unvollstaendig.")
    for _, path in ipairs(missing) do
      println("Fehlt: " .. path)
    end
    term.setTextColor(colors.white)
    return false
  end

  term.setTextColor(colors.lime)
  println("Installation erfolgreich.")
  term.setTextColor(colors.white)
  println("ShadowOS ist jetzt lokal installiert.")
  return true
end

local ok, err = xpcall(install, debug.traceback)
if not ok then
  term.setTextColor(colors.red)
  println("FEHLER:")
  print(err)
  term.setTextColor(colors.white)
  pcall(append_log, "Installationsfehler: " .. tostring(err))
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
    lines.append("local DIRS = {")
    for directory in RUNTIME_DIRS:
        lines.append(f"  {lua_string(directory)},")
    lines.append("}\n")

    lines.append("local REQUIRED = {")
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

    lines.append("local FILES = {")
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
