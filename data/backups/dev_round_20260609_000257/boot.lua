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
