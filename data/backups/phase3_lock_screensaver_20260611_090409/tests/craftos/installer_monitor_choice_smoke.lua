local original_peripheral = peripheral
local original_global_peripheral = _G.peripheral
local original_read = read
local original_shutdown = os.shutdown
local original_reboot = os.reboot
local original_pull_event = os.pullEvent
local original_shell_get_running = shell and shell.getRunningProgram
local native = term.current()
local original_test_setup = _G.SHADOWOS_TEST_SETUP
local original_installer_mode = _G.SHADOWOS_INSTALLER_MODE

local fake_monitor = {
  width = 30,
  height = 12,
  x = 1,
  y = 1,
  text_color = colors.white,
  background_color = colors.black,
}

function fake_monitor.getSize()
  return fake_monitor.width, fake_monitor.height
end

function fake_monitor.write(_text)
end

function fake_monitor.blit(_text, _fg, _bg)
end

function fake_monitor.clear()
end

function fake_monitor.clearLine()
end

function fake_monitor.setCursorPos(x, y)
  fake_monitor.x = x
  fake_monitor.y = y
end

function fake_monitor.getCursorPos()
  return fake_monitor.x, fake_monitor.y
end

function fake_monitor.setCursorBlink(_blink)
end

function fake_monitor.getCursorBlink()
  return false
end

function fake_monitor.isColor()
  return true
end

fake_monitor.isColour = fake_monitor.isColor

function fake_monitor.setTextColor(color)
  fake_monitor.text_color = color
end

fake_monitor.setTextColour = fake_monitor.setTextColor

function fake_monitor.getTextColor()
  return fake_monitor.text_color
end

fake_monitor.getTextColour = fake_monitor.getTextColor

function fake_monitor.setBackgroundColor(color)
  fake_monitor.background_color = color
end

fake_monitor.setBackgroundColour = fake_monitor.setBackgroundColor

function fake_monitor.getBackgroundColor()
  return fake_monitor.background_color
end

fake_monitor.getBackgroundColour = fake_monitor.getBackgroundColor

function fake_monitor.scroll(_lines)
end

function fake_monitor.setTextScale(_scale)
end

function fake_monitor.getPaletteColor(_color)
  return 0, 0, 0
end

fake_monitor.getPaletteColour = fake_monitor.getPaletteColor

function fake_monitor.setPaletteColor(_color, _r, _g, _b)
end

fake_monitor.setPaletteColour = fake_monitor.setPaletteColor

local fake_peripheral = {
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
      return fake_monitor
    end
    return nil
  end,
}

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

local function find_installer()
  local candidates = {
    "dist/shadowos_startup_installer.lua",
    "shadowos/dist/shadowos_startup_installer.lua",
  }
  for _, path in ipairs(candidates) do
    if fs.exists(path) then
      return path
    end
  end
  return nil
end

local function restore()
  peripheral = original_peripheral
  _G.peripheral = original_global_peripheral
  read = original_read
  _G.read = original_read
  os.shutdown = original_shutdown
  os.reboot = original_reboot
  os.pullEvent = original_pull_event
  if shell and original_shell_get_running then
    shell.getRunningProgram = original_shell_get_running
  end
  _G.SHADOWOS_TEST_SETUP = original_test_setup
  _G.SHADOWOS_INSTALLER_MODE = original_installer_mode
  term.redirect(native)
end

local function check(name, condition)
  if not condition then
    restore()
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function run()
  local installer_path = find_installer()
  check("Installer vorhanden", installer_path ~= nil)

  peripheral = fake_peripheral
  _G.peripheral = fake_peripheral
  read = function()
    return "a"
  end
  _G.read = read
  os.shutdown = function()
    error("INSTALLER_SHUTDOWN", 0)
  end
  os.reboot = function()
    error("INSTALLER_REBOOT", 0)
  end
  _G.SHADOWOS_TEST_SETUP = {
    language = "en",
    theme = "matrix",
    wallpaper = "data/wallpapers/shadowos.nfp",
    ui_scale = "large",
    hostname = "base-alpha",
    username = "Kasi",
    nickname = "Kasi-PC",
    login_enabled = true,
    password = "1234",
    boot_animation = false,
    shutdown_animation = true,
    sound_enabled = true,
    boot_sound = false,
    shutdown_sound = true,
    screensaver = "starfield",
    desktop_icons = { "terminal", "settings", "appmanager" },
  }
  _G.SHADOWOS_INSTALLER_MODE = "install"

  local ok, err = pcall(dofile, installer_path)
  term.redirect(native)

  check("Installer beendet ueber Shutdown", ok == false and tostring(err) == "INSTALLER_SHUTDOWN")
  check("Kernel installiert", fs.exists("system/kernel.lua"))
  check("Display Manager installiert", fs.exists("system/display_manager.lua"))
  check("Animation Manager installiert", fs.exists("system/animation_manager.lua"))

  local layout = read_file("data/monitor_layout.cfg") or ""
  check("Terminal als Desktop deaktiviert", string.find(layout, 'terminal = "unassigned"', 1, true) ~= nil)
  check("Monitor als Desktop gespeichert", string.find(layout, 'left = "desktop"', 1, true) ~= nil)

  local settings = read_file("data/settings.cfg") or ""
  check("Setup Sprache gespeichert", string.find(settings, 'language = "en"', 1, true) ~= nil)
  check("Setup Theme gespeichert", string.find(settings, 'theme = "matrix"', 1, true) ~= nil)
  check("Setup Hostname gespeichert", string.find(settings, 'hostname = "base-alpha"', 1, true) ~= nil)
  check("Setup Passwort gespeichert", string.find(settings, 'login_enabled = true', 1, true) ~= nil)
  check("Setup Screensaver gespeichert", string.find(settings, 'screensaver = "starfield"', 1, true) ~= nil)
  check("Boot-Animation gespeichert", string.find(settings, "boot_animation", 1, true) ~= nil)
  check("Shutdown-Animation gespeichert", string.find(settings, "shutdown_animation", 1, true) ~= nil)
  check("Auto-Redraw Standard gespeichert", string.find(settings, "auto_redraw_interval", 1, true) ~= nil)
  local icons = read_file("data/desktop_icons.cfg") or ""
  check("Setup Desktop-Icons gespeichert", string.find(icons, 'appmanager', 1, true) ~= nil and string.find(icons, 'chat', 1, true) == nil)

  restore()
  print("INSTALLER_MONITOR_CHOICE_OK")
  original_shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("INSTALLER_MONITOR_CHOICE_FAIL")
  print(tostring(err))
  original_shutdown()
end
