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

local function ensure_dir(path)
  if fs.exists(path) then
    return
  end
  local parent = fs.getDir(path)
  if parent and parent ~= "" and parent ~= "." then
    ensure_dir(parent)
  end
  fs.makeDir(path)
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." then
    ensure_dir(dir)
  end
  local handle = fs.open(path, "w")
  if handle then
    handle.write(content or "")
    handle.close()
  end
end

local root = find_root()
local tmp_dir = fs.combine(root, "data/tmp")
ensure_dir(tmp_dir)
local stale_path = fs.combine(tmp_dir, "stale_storage_test.tmp")
write_file(stale_path, "alt")

local kernel = dofile(fs.combine(root, "system/kernel.lua"))
local osys = kernel.boot({
  root = root,
  test_mode = true,
})

check("Tmp-Ordner vorhanden", fs.exists(tmp_dir) and fs.isDir(tmp_dir))
check("Tmp-Altdatei beim Boot geloescht", not fs.exists(stale_path))
check("Speicherstatus vorhanden", type(osys.storage_status) == "table")
check("Logger-Status vorhanden", type(osys.logger:status()) == "table")

local logger_factory = dofile(fs.combine(root, "system/logger.lua"))
local logger_root = fs.combine(tmp_dir, "logger_rotation_test")
if fs.exists(logger_root) then
  fs.delete(logger_root)
end
local test_logger = logger_factory.init(logger_root)
test_logger.max_size = 160
test_logger.max_files = 2
for index = 1, 20 do
  test_logger:info("Rotationstest " .. tostring(index) .. " " .. string.rep("x", 40))
end
local log_path = fs.combine(logger_root, "data/logs/system.log")
local rotated_one = log_path .. ".1"
local rotated_two = log_path .. ".2"
check("Logrotation erzeugt aktuelle oder rotierte Logs", fs.exists(log_path) or fs.exists(rotated_one))
check("Logrotation begrenzt Dateien", not fs.exists(log_path .. ".3") and (fs.exists(rotated_one) or fs.exists(rotated_two)))
check("Logger bleibt nach Rotation aktiv", test_logger:status().disabled ~= true)

local original_open = fs.open
local faulty_root = fs.combine(tmp_dir, "forced_error_logger")
if fs.exists(faulty_root) then
  fs.delete(faulty_root)
end
local faulty_logger = logger_factory.init(faulty_root)
fs.open = function(path, mode)
  if string.find(path, "forced_error_logger", 1, true) and mode == "a" then
    return {
      writeLine = function()
        error("Out of space", 0)
      end,
      close = function()
      end,
    }
  end
  return original_open(path, mode)
end
local ok_faulty = pcall(function()
  faulty_logger:info("Soll nicht crashen.")
end)
fs.open = original_open
check("Logger crasht bei Out of space nicht", ok_faulty)
check("Logger deaktiviert sich bei Out of space", faulty_logger:status().disabled == true)

local backup_factory = dofile(fs.combine(root, "system/backup_manager.lua"))
local backup_root = fs.combine(tmp_dir, "backup_prune_test")
if fs.exists(backup_root) then
  fs.delete(backup_root)
end
ensure_dir(fs.combine(backup_root, "data"))
write_file(fs.combine(backup_root, "data/settings.cfg"), "{ theme = \"shadow_dark\" }\n")
local backup_logger = logger_factory.init(fs.combine(tmp_dir, "backup_logger"))
local backups = backup_factory.init(backup_root, backup_logger)
backups.max_snapshots = 3
for index = 1, 5 do
  local path, err = backups:snapshot("prune_" .. tostring(index))
  check("Snapshot " .. tostring(index) .. " sicher erstellt", path ~= nil and not err)
end
check("Snapshot-Limit greift", #backups:list_kind("snapshot") <= 3)

local original_free_space = fs.getFreeSpace
fs.getFreeSpace = function()
  return 1
end
local skipped_path, skipped_err = backups:snapshot("no_space")
fs.getFreeSpace = original_free_space
check("Snapshot wird bei vollem Speicher ausgelassen", skipped_path == nil and type(skipped_err) == "string")

local original_snapshot = osys.backups.snapshot
osys.backups.snapshot = function()
  error("Out of space", 0)
end
local ok_theme = pcall(function()
  return shadow.setTheme(shadow.getThemeId())
end)
osys.backups.snapshot = original_snapshot
check("Themewechsel ignoriert defekte Snapshots", ok_theme)

if fs.exists(logger_root) then
  fs.delete(logger_root)
end
if fs.exists(faulty_root) then
  fs.delete(faulty_root)
end
if fs.exists(backup_root) then
  fs.delete(backup_root)
end

print("STORAGE_RESILIENCE_SMOKE_OK")
os.shutdown()
