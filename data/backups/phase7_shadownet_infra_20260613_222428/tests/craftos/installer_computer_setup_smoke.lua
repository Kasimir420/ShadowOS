local original_peripheral = peripheral
local original_global_peripheral = _G.peripheral
local original_read = read
local original_shutdown = os.shutdown
local original_reboot = os.reboot
local original_test_setup = _G.SHADOWOS_TEST_SETUP
local original_installer_mode = _G.SHADOWOS_INSTALLER_MODE
local native = term.current()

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

local fake_peripheral = {
  getNames = function()
    return { "left" }
  end,
  getType = function(name)
    return name == "left" and "monitor" or nil
  end,
  wrap = function(name)
    return name == "left" and fake_monitor or nil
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
    return "0"
  end
  _G.read = read
  os.shutdown = function()
    error("INSTALLER_SHUTDOWN", 0)
  end
  os.reboot = function()
    error("INSTALLER_REBOOT", 0)
  end
  _G.SHADOWOS_TEST_SETUP = {
    language = "de",
    theme = "retro",
    wallpaper = "data/wallpapers/shadowos.nfp",
    ui_scale = "normal",
    hostname = "computer-setup",
    username = "Tester",
    nickname = "Tester-PC",
    login_enabled = false,
    password = "",
    boot_animation = true,
    shutdown_animation = false,
    sound_enabled = false,
    boot_sound = false,
    shutdown_sound = false,
    screensaver = "logo",
    desktop_icons = { "terminal", "settings" },
  }
  _G.SHADOWOS_INSTALLER_MODE = "install"

  local ok, err = pcall(dofile, installer_path)
  term.redirect(native)

  check("Installer beendet ueber Shutdown", ok == false and tostring(err) == "INSTALLER_SHUTDOWN")
  local layout = read_file("data/monitor_layout.cfg") or ""
  check("Computer als Desktop gespeichert", string.find(layout, 'terminal = "desktop"', 1, true) ~= nil)
  check("Monitor nicht als Desktop gespeichert", string.find(layout, 'left = "desktop"', 1, true) == nil)

  local settings = read_file("data/settings.cfg") or ""
  check("Setup Sprache Deutsch gespeichert", string.find(settings, 'language = "de"', 1, true) ~= nil)
  check("Setup Theme Retro gespeichert", string.find(settings, 'theme = "retro"', 1, true) ~= nil)
  check("Setup Hostname gespeichert", string.find(settings, 'hostname = "computer-setup"', 1, true) ~= nil)
  check("Setup Passwort deaktiviert", string.find(settings, 'login_enabled = false', 1, true) ~= nil)
  check("Setup Screensaver Logo gespeichert", string.find(settings, 'screensaver = "logo"', 1, true) ~= nil)

  local icons = read_file("data/desktop_icons.cfg") or ""
  check("Setup Desktop-Icons gefiltert", string.find(icons, 'terminal', 1, true) ~= nil and string.find(icons, 'appmanager', 1, true) == nil)

  local changelog = read_file("data/changelog.cfg") or ""
  check("Setup Changelog angelegt", string.find(changelog, 'current_version = "0.1.1"', 1, true) ~= nil)
  check("Setup Changelog Install-Eintrag", string.find(changelog, 'source = "install"', 1, true) ~= nil)

  restore()
  print("INSTALLER_COMPUTER_SETUP_OK")
  original_shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("INSTALLER_COMPUTER_SETUP_FAIL")
  print(tostring(err))
  original_shutdown()
end
