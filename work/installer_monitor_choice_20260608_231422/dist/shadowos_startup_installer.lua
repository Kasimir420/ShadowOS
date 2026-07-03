-- ShadowOS Vollinstaller
-- Pastebin-Nutzung: pastebin get <code> startup ; reboot
-- Erzeugt ein vollstaendiges lokales ShadowOS und ersetzt sich danach durch den normalen Autostart.

local VERSION = "0.1.0"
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

local DIRS = {
  "system",
  "lib",
  "apps",
  "plugins",
  "data",
  "data/logs",
  "data/crashes",
  "data/backups",
  "data/snapshots",
  "data/themes",
  "data/wallpapers",
}

local REQUIRED = {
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

local FILES = {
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

## Installation

Kopiere den Projektinhalt auf einen Advanced Computer oder mounte den Projektordner in CraftOS-PC.

Pastebin-Installation fuer Minecraft / CC:Tweaked:

```text
pastebin get <code> startup
reboot
```

Der Pastebin-Code muss auf den Inhalt von `/dist/shadowos_startup_installer.lua` zeigen. Der Installer erstellt ShadowOS vollstaendig lokal und ersetzt sich danach durch den normalen Autostart.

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

## Bekannte Einschraenkungen

Recovery und Backups arbeiten lokal mit definierten Dateien und App-Zustand, aber noch nicht als vollstaendiges Systemabbild. Safe Mode reduziert Apps, Autostarts und Plugins, ersetzt aber keine harte Sandbox. Multi-Monitor ist vorbereitet und erkennt Monitor-Peripherals, rendert aber noch keinen vollstaendigen Mehrmonitor-Desktop. Drucker werden erkannt und angezeigt, aber noch nicht als Druckdienst genutzt. Netzwerkkommunikation benoetigt in echter Nutzung ein verfuegbares Modem. Das Rechte-System validiert Metadaten, setzt Rechte aber noch nicht hart zur Laufzeit durch.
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

function kernel_module.boot(options)
  options = options or {}

  local self = {
    name = "ShadowOS",
    version = "0.1.0",
    root = options.root or "",
    modules = {},
    running = false,
    test_mode = options.test_mode or false,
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

  local logger_factory = self:load("system/logger.lua")
  self.logger = logger_factory.init(self.root)
  self.logger:boot("ShadowOS Boot startet.")

  local crash_factory = self:load("system/crash_reporter.lua")
  self.crashes = crash_factory.init(self.root, self.logger)

  local backup_factory = self:load("system/backup_manager.lua")
  self.backups = backup_factory.init(self.root, self.logger)

  local permission_factory = self:load("system/permission_manager.lua")
  self.permissions = permission_factory.init(self.logger)

  local settings_factory = self:load("system/settings.lua")
  self.settings = settings_factory.init(self.root, self.logger)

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

  local chat_history_factory = self:load("system/chat_history.lua")
  self.chat_history = chat_history_factory.init(self.root, self.logger)

  local notification_factory = self:load("system/notification_center.lua")
  self.notifications = notification_factory.init(self.logger)

  local performance_factory = self:load("system/performance_manager.lua")
  self.performance = performance_factory.init(self.logger)

  local peripheral_factory = self:load("system/peripheral_manager.lua")
  self.peripherals = peripheral_factory.init(self.logger)

  local monitor_factory = self:load("system/monitor_manager.lua")
  self.monitors = monitor_factory.init(self.root, self.settings, self.logger)

  local display_factory = self:load("system/display_manager.lua")
  self.display = display_factory.init(self.logger)
  self.display:apply(self.monitors:desktop_targets())

  local redraw_factory = self:load("system/redraw_manager.lua")
  self.redraw = redraw_factory.init(self.logger)

  local animation_factory = self:load("system/animation_manager.lua")
  self.animations = animation_factory.init(self.logger)

  local network_factory = self:load("system/network_manager.lua")
  self.network = network_factory.init(self.settings, self.contacts, self.chat_history, self.bus, self.logger)

  local app_manager_factory = self:load("system/app_manager.lua")
  self.app_manager = app_manager_factory.init(self.root, self.permissions, self.logger)

  local store_factory = self:load("system/app_store.lua")
  self.app_store = store_factory.init(self.root, self.logger)

  local package_factory = self:load("system/package_manager.lua")
  self.package_manager = package_factory.init(self.root, self.app_store, self.app_manager, self.logger)

  local plugin_factory = self:load("system/plugin_manager.lua")
  self.plugins = plugin_factory.init(self.root, self.app_manager, self.logger, self.safe_mode)

  local process_factory = self:load("system/process_manager.lua")
  self.process_manager = process_factory.init(self.logger)

  local api_factory = self:load("lib/shadow_api.lua")
  self.api = api_factory.create(self)
  _G.shadow = self.api

  local window_factory = self:load("system/window_manager.lua")
  self.window_manager = window_factory.init(self)

  local desktop_factory = self:load("system/desktop.lua")
  self.desktop = desktop_factory.init(self)

  local developer_factory = self:load("system/developer_tools.lua")
  self.developer = developer_factory.init(self)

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

  function self:list_apps()
    local result = {}
    for _, app in ipairs(self.app_manager:list(false)) do
      if not self.safe_mode or app.id == "terminal" or app.id == "files" then
        table.insert(result, {
          id = app.id,
          name = app.name,
          icon = app.icon,
          active = app.active,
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
    if self.safe_mode and app.id ~= "terminal" and app.id ~= "files" then
      self.logger:info("App im Safe Mode blockiert: " .. tostring(app_id))
      self.api.notify("Safe Mode: App blockiert.")
      return nil
    end

    local ok, instance_or_err = xpcall(function()
      local module = self:load_app(app)
      return module.create(self.api, {
        app_id = app.id,
        name = app.name,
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
      title = app.name,
      app = instance_or_err,
      width = app.width or 48,
      height = app.height or 16,
    })
    self.redraw:mark("app_open")
    return win
  end

  function self:draw()
    local draw_started = self.performance:begin_draw(self.redraw.reason)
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
    self.display:apply(self.monitors:desktop_targets())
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
    self.redraw:mark("auto_tick")
    return true
  end

  function self:handle_event(event)
    self.performance:record_event(event)
    self.developer:record_event(event)
    if event[1] == "monitor_touch" and self.display:accepts_touch(event[2]) then
      event = { "mouse_click", 1, event[3], event[4], event[2] }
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
      self.redraw:mark(event[1])
      return true
    end
    local handled = self.window_manager:handle_event(event)
    if handled then
      self.redraw:mark(event[1])
    end
    return handled
  end

  function self:request_shutdown()
    self.logger:boot("Herunterfahren angefordert.")
    self.running = false
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("System wird beendet")
    end
    if not self.test_mode then
      os.shutdown()
    end
  end

  function self:request_reboot()
    self.logger:boot("Neustart angefordert.")
    self.running = false
    if self.settings:get("shutdown_animation") ~= false and not self.test_mode then
      self.animations:shutdown("Neustart wird vorbereitet")
    end
    if not self.test_mode then
      os.reboot()
    end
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
    self.animations:boot(self.name)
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

function logger.init(root)
  local self = {
    root = root or "",
    log_dir = combine(root or "", "data/logs"),
  }

  function self:ensure()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.log_dir) then
      fs.makeDir(self.log_dir)
    end
  end

  function self:write(kind, message)
    kind = file_by_kind[kind] and kind or "system"
    self:ensure()
    local path = fs.combine(self.log_dir, file_by_kind[kind])
    local handle = fs.open(path, "a")
    if handle then
      handle.writeLine("[" .. timestamp() .. "] " .. tostring(message))
      handle.close()
    end
  end

  function self:boot(message)
    self:write("boot", message)
  end

  function self:info(message)
    self:write("system", message)
  end

  function self:app(message)
    self:write("apps", message)
  end

  function self:error(message)
    self:write("errors", message)
  end

  self:ensure()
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
  return content or ""
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and not fs.exists(dir) then
    fs.makeDir(dir)
  end
  local handle = fs.open(path, "w")
  if not handle then
    return false
  end
  handle.write(content or "")
  handle.close()
  return true
end

function backup_manager.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    dir = combine(root or "", "data/backups"),
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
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

  function self:create(kind, reason, paths)
    self:ensure_dir()
    kind = kind or "backup"
    reason = reason or "manuell"
    local base_name = kind .. "_" .. timestamp()
    local file_name = base_name .. ".cfg"
    local path = fs.combine(self.dir, file_name)
    local index = 1
    while fs.exists(path) do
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
    local handle = fs.open(path, "w")
    if not handle then
      return nil, "Backup konnte nicht geschrieben werden."
    end
    handle.write(textutils.serialize(payload))
    handle.close()
    if self.logger then
      self.logger:info(kind .. " erstellt: " .. file_name .. " (" .. reason .. ")")
    end
    return path
  end

  function self:snapshot(reason, paths)
    return self:create("snapshot", reason, paths)
  end

  function self:read(path)
    local full_path = path
    if not fs.exists(full_path) then
      full_path = fs.combine(self.dir, path)
    end
    local handle = fs.open(full_path, "r")
    if not handle then
      return nil, "Backup nicht gefunden."
    end
    local content = handle.readAll()
    handle.close()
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
      write_file(combine(self.root, rel_path), content)
    end
    if self.logger then
      self.logger:info("Backup wiederhergestellt: " .. tostring(path))
    end
    return true
  end

  function self:list()
    self:ensure_dir()
    local result = {}
    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".cfg" then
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

function developer_tools.init(kernel)
  local self = {
    kernel = kernel,
    events = {},
    max_events = 40,
  }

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

  function self:status()
    return {
      enabled = self.kernel.settings:get("developer_mode") == true,
      redraw = self.kernel.redraw:stats(),
      performance = self.kernel.performance:stats(),
      monitors = self.kernel.monitors:list(),
      peripherals = self.kernel.peripherals:list(),
      processes = self.kernel.process_manager:list(),
      network = self.kernel.network:status(),
      crashes = self.kernel.crashes:list(),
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

local function progress(y, label, steps, color)
  local width = term.getSize()
  local bar_width = math.min(28, math.max(10, width - 14))
  for step = 1, steps do
    term.setCursorPos(math.max(1, math.floor((width - bar_width) / 2) + 1), y)
    term.setTextColor(color or colors.cyan)
    local filled = math.floor((step / steps) * bar_width)
    term.write(string.rep("#", filled) .. string.rep("-", bar_width - filled))
    term.setCursorPos(math.max(1, math.floor((width - #label) / 2) + 1), y + 1)
    term.write(label)
    sleep(0.06)
  end
end

function animation_manager.init(logger)
  local self = {
    logger = logger,
  }

  function self:boot(name)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), tostring(name or "ShadowOS"), colors.cyan)
    progress(math.max(4, math.floor(height / 2)), "System wird gestartet", 12, colors.cyan)
    sleep(0.15)
  end

  function self:shutdown(label)
    term.setCursorBlink(false)
    term.setBackgroundColor(colors.black)
    term.clear()
    local _, height = term.getSize()
    center_text(math.max(2, math.floor(height / 2) - 2), "ShadowOS", colors.cyan)
    progress(math.max(4, math.floor(height / 2)), label or "System wird beendet", 10, colors.red)
    sleep(0.15)
  end

  return self
end

return animation_manager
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
  version = "0.1.0",
  language = "de",
  theme = "shadow_dark",
  wallpaper = "data/wallpapers/shadowos.nfp",
  username = "user",
  hostname = "shadowos",
  nickname = "Shadow",
  modem_side = "",
  network_autostart = false,
  network_status = "offline",
  login_enabled = false,
  auto_login = true,
  developer_mode = false,
  boot_animation = true,
  shutdown_animation = true,
  auto_redraw_interval = 1,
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
        self.values[key] = value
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
        self.ui.clear_rect(rect.x, rect.y, rect.w, rect.h, theme.window or colors.black)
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

function app_manager.init(root, permissions, logger)
  local self = {
    root = root or "",
    permissions = permissions,
    logger = logger,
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

  function self:list(include_disabled)
    local result = {}
    for _, app in pairs(self.apps) do
      if include_disabled or app.active then
        table.insert(result, app)
      end
    end
    table.sort(result, function(a, b)
      return tostring(a.name) < tostring(b.name)
    end)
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
    id = "notes",
    name = "Notizen",
    version = "0.1.0",
    author = "ShadowOS",
    description = "Einfache lokale Notizen-App als Store-Beispiel.",
    type = "app",
    app = {
      id = "notes",
      name = "Notizen",
      version = "0.1.0",
      author = "ShadowOS",
      description = "Einfache lokale Notizen-App.",
      icon = "N",
      entry = "apps/notes.lua",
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
      self.contacts = loaded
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

  function self:update(profile)
    if type(profile) ~= "table" or not profile.id then
      return false
    end
    local id = tostring(profile.id)
    local contact = self.contacts[id] or {}
    contact.id = profile.id
    contact.hostname = profile.hostname or contact.hostname or ("computer-" .. id)
    contact.nickname = profile.nickname or profile.name or contact.nickname or contact.hostname
    contact.status = profile.status or "online"
    contact.last_seen = now()
    self.contacts[id] = contact
    self:save()
    return contact
  end

  function self:set_status(id, status)
    local key = tostring(id)
    local contact = self.contacts[key]
    if contact then
      contact.status = status
      contact.last_seen = now()
      self:save()
    end
  end

  function self:get(id)
    return self.contacts[tostring(id)]
  end

  function self:list()
    local result = {}
    for _, contact in pairs(self.contacts) do
      table.insert(result, contact)
    end
    table.sort(result, function(a, b)
      return tostring(a.nickname) < tostring(b.nickname)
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
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_icons()
  local result = {}
  for _, icon in ipairs(default_icons) do
    local item = {}
    for key, value in pairs(icon) do
      item[key] = value
    end
    table.insert(result, item)
  end
  return result
end

function desktop_icons.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/desktop_icons.cfg"),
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
      self.icons = loaded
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

  function self:list()
    return self.icons
  end

  function self:add(icon)
    table.insert(self.icons, icon)
    self:save()
  end

  function self:remove(id)
    for index = #self.icons, 1, -1 do
      if self.icons[index].id == id then
        table.remove(self.icons, index)
      end
    end
    self:save()
  end

  function self:move(id, x, y)
    for _, icon in ipairs(self.icons) do
      if icon.id == id then
        icon.x = math.max(1, x)
        icon.y = math.max(1, y)
        self:save()
        return true
      end
    end
    return false
  end

  function self:at(x, y)
    for _, icon in ipairs(self.icons) do
      local width = math.max(8, #icon.label)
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
  }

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
    self.ui.write_at(2, 3, "Phase 6 Polish", 20, theme.muted, theme.background)
    self.ui.write_at(2, height - 2, "Bereit", 20, theme.muted, theme.background)
    self:draw_icons(theme)
  end

  function self:draw_icons(theme)
    for _, icon in ipairs(self.kernel.desktop_icons:list()) do
      local label = icon.label or icon.id
      local symbol = icon.symbol or "*"
      self.ui.write_at(icon.x, icon.y, "[" .. symbol .. "]", 3, theme.accent, theme.background)
      self.ui.write_at(icon.x, icon.y + 1, label, math.max(8, #label), theme.desktop_text, theme.background)
    end
  end

  function self:draw_taskbar()
    local width, height = term.getSize()
    local theme = self.kernel.theme:current()
    self.ui.write_at(1, height, string.rep(" ", width), width, theme.text, theme.taskbar)
    self.ui.write_at(1, height, "[Start]", 7, theme.text, theme.taskbar_active)

    local x = 9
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
    local time_text = textutils.formatTime(os.time(), true)
    local day_text = "Tag " .. tostring(os.day and os.day() or "?")
    local status_text = net_text .. " " .. day_text .. " " .. time_text
    self.ui.write_at(width - #status_text, height, status_text, #status_text + 1, theme.text, theme.taskbar)
  end

  function self:draw_start_menu()
    if not self.start_open then
      return
    end
    local _, height = term.getSize()
    local theme = self.kernel.theme:current()
    local apps = self.kernel:list_apps()
    local menu_h = #apps + 4
    local y = math.max(1, height - menu_h)
    local width = 24
    self.ui.clear_rect(1, y, width, menu_h, theme.menu)
    self.ui.write_at(1, y, " ShadowOS Start", width, theme.text, theme.taskbar_active)
    for index, app in ipairs(apps) do
      self.ui.write_at(2, y + index, tostring(index) .. ". " .. app.name, width - 2, theme.text, theme.menu)
    end
    self.ui.write_at(2, y + #apps + 2, "R. Neustart", width - 2, theme.text, theme.menu)
    self.ui.write_at(2, y + #apps + 3, "S. Herunterfahren", width - 2, theme.text, theme.menu)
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
      local text = self.ui.pad(note.text, 30)
      self.ui.write_at(width - 31, y, " " .. text, 31, fg, bg)
      y = y + 1
    end
  end

  function self:draw_panels()
    self:draw_taskbar()
    self:draw_start_menu()
    self:draw_notifications()
  end

  function self:handle_event(event)
    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    local _, height = term.getSize()

    if y == height and x <= 7 then
      self.start_open = not self.start_open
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
      local icon = self.kernel.desktop_icons:at(x, y)
      if icon then
        self.kernel:launch_app(icon.app_id)
        return true
      end
      return false
    end

    local apps = self.kernel:list_apps()
    local menu_h = #apps + 4
    local menu_y = math.max(1, height - menu_h)
    if x > 24 or y < menu_y or y >= menu_y + menu_h then
      self.start_open = false
      return true
    end

    local app_index = y - menu_y
    if app_index >= 1 and app_index <= #apps then
      self.kernel:launch_app(apps[app_index].id)
      self.start_open = false
      return true
    end

    if app_index == #apps + 2 then
      self.kernel:request_reboot()
      return true
    end

    if app_index == #apps + 3 then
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
    kernel.backups:snapshot("theme_change")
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
    kernel.backups:snapshot("wallpaper_change")
    local ok, err = kernel.wallpaper:set(path)
    if ok then
      kernel.redraw:mark("wallpaper")
    end
    return ok, err
  end

  function api.listDesktopIcons()
    return kernel.desktop_icons:list()
  end

  function api.moveDesktopIcon(id, x, y)
    local ok = kernel.desktop_icons:move(id, x, y)
    if ok then
      kernel.redraw:mark("desktop_icon")
    end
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
    return kernel.peripherals:list("printer")
  end

  function api.refreshPeripherals()
    kernel.peripherals:refresh()
    kernel.monitors:refresh()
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

  function api.getContact(contact_id)
    return kernel.contacts:get(contact_id)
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

  function api.getAppMetadata(app_id)
    return kernel.app_manager:get(app_id)
  end

  function api.enableApp(app_id)
    local ok, err = kernel.app_manager:enable(app_id)
    kernel.redraw:mark("app_state")
    return ok, err
  end

  function api.disableApp(app_id)
    local ok, err = kernel.app_manager:disable(app_id)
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
    kernel.backups:snapshot("package_install_" .. tostring(package_id))
    local ok, err = kernel.package_manager:install(package_id)
    kernel.redraw:mark("package_install")
    if ok then
      api.notify("Package installiert: " .. tostring(package_id))
    end
    return ok, err
  end

  function api.removePackage(package_id)
    kernel.backups:snapshot("package_remove_" .. tostring(package_id))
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
    kernel.backups:snapshot("plugin_enable_" .. tostring(plugin_id))
    local ok, err = kernel.plugins:enable(plugin_id)
    kernel.redraw:mark("plugin_enable")
    return ok, err
  end

  function api.disablePlugin(plugin_id)
    kernel.backups:snapshot("plugin_disable_" .. tostring(plugin_id))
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
    return kernel.backups:snapshot(reason or "manuell")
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

  function api.openFile(path)
    kernel.bus:broadcast("file:open", {
      path = path,
    })
    api.notify("Datei angefordert: " .. tostring(path))
  end

  function api.launchApp(app_id)
    return kernel:launch_app(app_id)
  end

  function api.listApps()
    return kernel:list_apps()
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
      self:add("whoami hostname theme log reboot shutdown")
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
    elseif command == "log" then
      local msg = string.sub(line, 5)
      api.log(msg)
      self:add("Log geschrieben.")
    elseif command == "reboot" then
      api.reboot()
    elseif command == "shutdown" then
      api.shutdown()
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

  function self:handle_event(event)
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

local function display_path(path)
  if not path or path == "" then
    return "/"
  end
  return "/" .. path
end

local function parent(path)
  if not path or path == "" then
    return ""
  end
  local dir = fs.getDir(path)
  if dir == "." then
    return ""
  end
  return dir
end

function file_manager.create(api)
  local self = {
    path = "",
    message = "Klick auf Ordner zum Oeffnen.",
  }

  function self:list_items()
    local items = {}
    if self.path ~= "" then
      table.insert(items, {
        name = "..",
        path = parent(self.path),
        dir = true,
      })
    end

    if fs.exists(self.path) and fs.isDir(self.path) then
      local names = fs.list(self.path)
      table.sort(names)
      for _, name in ipairs(names) do
        local path = fs.combine(self.path, name)
        table.insert(items, {
          name = name,
          path = path,
          dir = fs.isDir(path),
        })
      end
    end
    return items
  end

  function self:render(rect)
    local theme = api.getTheme()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Pfad: " .. display_path(self.path), 1, rect.w))

    local items = self:list_items()
    local max_items = rect.h - 3
    for index = 1, math.min(#items, max_items) do
      local item = items[index]
      local marker = item.dir and "[D] " or "[F] "
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(item.dir and theme.warning or theme.text)
      term.write(string.sub(marker .. item.name, 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] ~= "mouse_click" then
      return false
    end
    local x = event[3]
    local y = event[4]
    if x < rect.x or x >= rect.x + rect.w or y <= rect.y or y >= rect.y + rect.h - 1 then
      return false
    end
    local index = y - rect.y
    local item = self:list_items()[index]
    if not item then
      return false
    end

    if item.dir then
      self.path = item.path
      self.message = "Ordner geoeffnet: " .. display_path(self.path)
    else
      self.message = "Datei angefordert: " .. item.name
      api.openFile(item.path)
    end
    return true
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

function settings_app.create(api)
  local self = {
    view = "main",
    message = "Klick auf Theme, Wallpaper oder Entwickler-Modus.",
  }

  function self:main_rows()
    local values = api.getSettings()
    local theme = api.getTheme()
    local current_theme = theme and theme.name or tostring(values.theme)
    local peripherals = api.getPeripheralSummary()
    return {
      "Benutzer: " .. tostring(values.username),
      "Hostname: " .. tostring(values.hostname),
      "Nickname: " .. tostring(values.nickname),
      "Theme: " .. current_theme,
      "Wallpaper: " .. tostring(values.wallpaper or "(kein)"),
      "Sprache: " .. tostring(values.language),
      "Netzwerk-Autostart: " .. tostring(values.network_autostart),
      "Modem: " .. tostring(values.modem_side or ""),
      "Entwickler-Modus: " .. tostring(values.developer_mode),
      "Boot-Animation: " .. tostring(values.boot_animation),
      "Shutdown-Animation: " .. tostring(values.shutdown_animation),
      "Auto-Redraw: " .. tostring(values.auto_redraw_interval or 1) .. "s",
      "Safe Mode: " .. tostring(api.isSafeMode()),
      "Displays: " .. tostring(#api.listMonitors()),
      "Peripherie: " .. tostring(peripherals.total) .. " erkannt",
    }
  end

  function self:device_rows()
    local rows = {
      "Geraete (R: zurueck, Klick Monitor: Rolle)",
    }

    local monitors = api.listMonitors()
    table.insert(rows, "Monitore:")
    for _, monitor in ipairs(monitors) do
      local size = ""
      if monitor.width and monitor.height then
        size = " " .. tostring(monitor.width) .. "x" .. tostring(monitor.height)
      end
      table.insert(rows, "M " .. monitor.id .. " -> " .. tostring(monitor.role) .. size)
    end

    local printers = api.listPrinters()
    table.insert(rows, "Drucker:")
    if #printers == 0 then
      table.insert(rows, "(keine Drucker erkannt)")
    else
      for _, printer in ipairs(printers) do
        table.insert(rows, "P " .. printer.id)
      end
    end

    local others = api.listPeripherals()
    table.insert(rows, "Alle Peripherals: " .. tostring(#others))
    for _, device in ipairs(others) do
      local label = tostring(device.id) .. " [" .. tostring(device.type) .. "]"
      table.insert(rows, label)
    end
    return rows
  end

  function self:rows()
    if self.view == "devices" then
      return self:device_rows()
    end
    return self:main_rows()
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()

    for index = 1, math.min(#rows, rect.h - 1) do
      local row = rows[index]
      term.setCursorPos(rect.x, rect.y + index - 1)
      local highlighted = index == 4 or index == 5 or index == 7 or index == 10 or index == 11 or index == 14 or index == 15
      if self.view == "devices" then
        highlighted = index == 1 or string.sub(row, 1, 2) == "M "
      end
      term.setTextColor(highlighted and theme.accent or theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(row, 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "key" and self.view == "devices" and event[2] == keys.r then
      self.view = "main"
      self.message = "Zurueck zu Einstellungen."
      return true
    end

    if event[1] ~= "mouse_click" then
      return false
    end
    local y = event[4]
    local row = y - rect.y + 1

    if self.view == "devices" then
      local rows = self:device_rows()
      local text = rows[row]
      if not text then
        return false
      end
      if string.sub(text, 1, 2) == "M " then
        local id = string.match(text, "^M%s+(%S+)")
        local ok, role_or_err = api.nextMonitorRole(id)
        self.message = ok and ("Monitor " .. id .. ": " .. tostring(role_or_err)) or tostring(role_or_err)
        api.notify("Monitorrolle gespeichert.")
        return true
      end
      return true
    end

    if row == 4 then
      local ok, err = api.nextTheme()
      local theme = api.getTheme()
      self.message = ok and ("Theme gespeichert: " .. theme.name) or tostring(err)
      api.notify("Theme geaendert.")
      return true
    elseif row == 5 then
      local wallpapers = api.listWallpapers()
      if wallpapers[1] then
        local path = "data/wallpapers/" .. wallpapers[1]
        local ok, err = api.setWallpaper(path)
        self.message = ok and ("Wallpaper gesetzt: " .. wallpapers[1]) or tostring(err)
      else
        self.message = "Keine .nfp-Wallpaper gefunden."
      end
      return true
    elseif row == 7 then
      local value = not api.getSetting("network_autostart")
      api.setSetting("network_autostart", value)
      self.message = "Netzwerk-Autostart: " .. tostring(value)
      return true
    elseif row == 9 then
      local value = not api.getSetting("developer_mode")
      api.setSetting("developer_mode", value)
      self.message = "Entwickler-Modus: " .. tostring(value)
      return true
    elseif row == 10 then
      local value = not api.getSetting("boot_animation")
      api.setSetting("boot_animation", value)
      self.message = "Boot-Animation: " .. tostring(value)
      return true
    elseif row == 11 then
      local value = not api.getSetting("shutdown_animation")
      api.setSetting("shutdown_animation", value)
      self.message = "Shutdown-Animation: " .. tostring(value)
      return true
    elseif row == 13 then
      if api.isSafeMode() then
        api.exitSafeMode()
        self.message = "Safe Mode deaktiviert."
      else
        api.enterSafeMode("settings")
        self.message = "Safe Mode fuer naechsten Start aktiviert."
      end
      return true
    elseif row == 14 or row == 15 then
      api.refreshPeripherals()
      self.view = "devices"
      self.message = "Monitore per Klick Rollen zuweisen."
      return true
    end
    return false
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
    table.insert(rows, "Raum #" .. self.room .. " | " .. (status.active and "online" or "offline"))
    table.insert(rows, "Kontakte: " .. tostring(#contacts))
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

  function self:handle_event(event)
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
    end
    return false
  end

  return self
end

return chat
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

function notes.create(api)
  local self = {
    path = api.path("data/notes.txt"),
    input = "",
    message = "Notizen-App aus lokalem Store.",
  }

  function self:ensure()
    local dir = api.path("data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
    if not fs.exists(self.path) then
      local handle = fs.open(self.path, "w")
      if handle then
        handle.write("")
        handle.close()
      end
    end
  end

  function self:read_lines()
    self:ensure()
    local handle = fs.open(self.path, "r")
    if not handle then
      return {}
    end
    local content = handle.readAll() or ""
    handle.close()
    local lines = {}
    for line in string.gmatch(content .. "\n", "([^\n]*)\n") do
      table.insert(lines, line)
    end
    return lines
  end

  function self:add_note(text)
    self:ensure()
    local handle = fs.open(self.path, "a")
    if handle then
      handle.writeLine(text)
      handle.close()
      self.message = "Notiz gespeichert."
      api.notify("Notiz gespeichert.")
    end
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:read_lines()
    local visible = math.max(1, rect.h - 3)
    local start = math.max(1, #rows - visible + 1)
    local y = rect.y
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, y)
    term.write(string.sub("Notizen", 1, rect.w))
    y = y + 1
    for index = start, #rows do
      term.setTextColor(theme.text)
      term.setCursorPos(rect.x, y)
      term.write(string.sub(rows[index], 1, rect.w))
      y = y + 1
      if y >= rect.y + rect.h - 1 then
        break
      end
    end
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub(self.message, 1, rect.w))
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub("Neu> " .. self.input, 1, rect.w))
  end

  function self:handle_event(event)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        if self.input ~= "" then
          self:add_note(self.input)
          self.input = ""
        end
        return true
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
    path = "apps/dev_tools.lua",
    content = [[
local dev_tools = {}

function dev_tools.create(api)
  local self = {
    tab = "status",
    message = "D: Status  E: Events  P: Prozesse  B: Backups  C: Crashes  M: Monitore",
  }

  function self:status_rows()
    local status = api.getDeveloperStatus()
    return {
      "Dev Mode: " .. tostring(status.enabled),
      "Safe Mode: " .. tostring(status.safe_mode),
      "Redraws: " .. tostring(status.redraw.draw_count),
      "Draw-Zeit: " .. string.format("%.4f", status.performance.last_draw_duration),
      "Events: " .. tostring(status.performance.event_count),
      "Displays: " .. tostring(#status.monitors),
      "Netzwerk: " .. (status.network.active and "online" or "offline"),
      "Prozesse: " .. tostring(#status.processes),
      "Backups: " .. tostring(#status.backups),
      "Crashes: " .. tostring(#status.crashes),
    }
  end

  function self:event_rows()
    local rows = { "Events" }
    for _, event in ipairs(api.listRecentEvents()) do
      table.insert(rows, tostring(event.name) .. " @" .. string.format("%.2f", event.at))
    end
    return rows
  end

  function self:process_rows()
    local rows = { "Prozesse" }
    for _, process in ipairs(api.listProcesses()) do
      table.insert(rows, tostring(process.pid) .. " " .. process.name .. " " .. process.status)
    end
    return rows
  end

  function self:backup_rows()
    local rows = { "Backups" }
    for _, backup in ipairs(api.listBackups()) do
      table.insert(rows, backup.name)
    end
    return rows
  end

  function self:crash_rows()
    local rows = { "Crash Reports" }
    for _, crash in ipairs(api.listCrashReports()) do
      table.insert(rows, crash.name)
    end
    return rows
  end

  function self:monitor_rows()
    local rows = { "Displays" }
    for _, display in ipairs(api.listMonitors()) do
      local size = ""
      if display.width and display.height then
        size = " " .. tostring(display.width) .. "x" .. tostring(display.height)
      end
      table.insert(rows, display.id .. " " .. display.kind .. " " .. display.role .. size)
    end
    return rows
  end

  function self:rows()
    if self.tab == "events" then
      return self:event_rows()
    elseif self.tab == "processes" then
      return self:process_rows()
    elseif self.tab == "backups" then
      return self:backup_rows()
    elseif self.tab == "crashes" then
      return self:crash_rows()
    elseif self.tab == "monitors" then
      return self:monitor_rows()
    end
    return self:status_rows()
  end

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Dev Tools [" .. self.tab .. "]", 1, rect.w))
    local rows = self:rows()
    for index = 1, math.min(#rows, rect.h - 2) do
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == 1 and theme.accent or theme.text)
      term.write(string.sub(rows[index], 1, rect.w))
    end
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.muted)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event)
    if event[1] ~= "key" then
      return false
    end
    if event[2] == keys.d then
      self.tab = "status"
    elseif event[2] == keys.e then
      self.tab = "events"
    elseif event[2] == keys.p then
      self.tab = "processes"
    elseif event[2] == keys.b then
      self.tab = "backups"
    elseif event[2] == keys.c then
      self.tab = "crashes"
    elseif event[2] == keys.m then
      self.tab = "monitors"
    else
      return false
    end
    return true
  end

  return self
end

return dev_tools
]],
  },
  {
    path = "apps/terminal.app",
    content = [[
{
  id = "terminal",
  name = "Terminal",
  version = "0.1.0",
  author = "ShadowOS",
  description = "Eigene Shell innerhalb von ShadowOS.",
  icon = ">",
  entry = "apps/terminal.lua",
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
  version = "0.1.0",
  author = "ShadowOS",
  description = "Basis-Dateimanager.",
  icon = "#",
  entry = "apps/file_manager.lua",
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
  version = "0.1.0",
  author = "ShadowOS",
  description = "Anzeige-, Netzwerk- und Systemeinstellungen.",
  icon = "*",
  entry = "apps/settings.lua",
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
  version = "0.1.0",
  author = "ShadowOS",
  description = "Direktnachrichten und Gruppenchat.",
  icon = "@",
  entry = "apps/chat.lua",
  permissions = {
    "network",
    "notifications",
    "settings",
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
  version = "0.1.0",
  author = "ShadowOS",
  description = "Lokaler Package Manager und App Store.",
  icon = "+",
  entry = "apps/package_manager.lua",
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
    path = "apps/devtools.app",
    content = [[
{
  id = "devtools",
  name = "Dev Tools",
  version = "0.1.0",
  author = "ShadowOS",
  description = "Entwicklerwerkzeuge fuer Diagnose, Events, Prozesse und Stabilitaet.",
  icon = "D",
  entry = "apps/dev_tools.lua",
  permissions = {
    "system",
    "settings",
    "notifications",
  },
}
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
  chat = {
    installed = true,
    active = true,
  },
  devtools = {
    installed = true,
    active = true,
  },
  files = {
    installed = true,
    active = true,
  },
  settings = {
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
}]],
  },
  {
    path = "data/app_store.cfg",
    content = [[
{
  {
    name = "Notizen",
    app = {
      permissions = {
        "filesystem",
        "notifications",
      },
      name = "Notizen",
      entry = "apps/notes.lua",
      author = "ShadowOS",
      icon = "N",
      description = "Einfache lokale Notizen-App.",
      version = "0.1.0",
      id = "notes",
    },
    author = "ShadowOS",
    type = "app",
    description = "Einfache lokale Notizen-App als Store-Beispiel.",
    version = "0.1.0",
    id = "notes",
  },
}]],
  },
  {
    path = "data/desktop_icons.cfg",
    content = [[
{
  {
    id = "terminal",
    app_id = "terminal",
    y = 5,
    symbol = ">",
    label = "Terminal",
    x = 2,
  },
  {
    id = "files",
    app_id = "files",
    y = 8,
    symbol = "#",
    label = "Dateien",
    x = 2,
  },
  {
    id = "settings",
    app_id = "settings",
    y = 11,
    symbol = "*",
    label = "Setup",
    x = 2,
  },
  {
    id = "chat",
    app_id = "chat",
    y = 5,
    symbol = "@",
    label = "Chat",
    x = 14,
  },
  {
    id = "packages",
    app_id = "packages",
    y = 8,
    symbol = "+",
    label = "Pakete",
    x = 14,
  },
  {
    id = "devtools",
    app_id = "devtools",
    y = 11,
    symbol = "D",
    label = "Dev",
    x = 14,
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
  roles = {
    terminal = "desktop",
  },
}]],
  },
  {
    path = "data/settings.cfg",
    content = [[
{
  language = "de",
  username = "user",
  version = "0.1.0",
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
  shutdown_animation = true,
  auto_redraw_interval = 1,
  auto_login = true,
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
}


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

  if selected_monitors and #selected_monitors > 0 then
    write_file("data/monitor_layout.cfg", monitor_layout_content(selected_monitors))
  end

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
