-- Test prelude for generated /startup files. The installer source is appended
-- after this file so shell.getRunningProgram() still sees /startup.
local shadowos_test_original_reboot = os.reboot
local shadowos_test_original_pull_event = os.pullEvent

local function shadowos_test_write_marker(path, text)
  local handle = fs.open(path, "w")
  if handle then
    handle.write(text)
    handle.close()
  end
end

os.pullEvent = function()
  return "key", keys.enter
end

os.reboot = function()
  shadowos_test_write_marker("data/reboot_button_marker.cfg", "REBOOT_BUTTON_OK")
  os.pullEvent = shadowos_test_original_pull_event
  os.reboot = shadowos_test_original_reboot
  if os.shutdown then
    os.shutdown()
  end
end
