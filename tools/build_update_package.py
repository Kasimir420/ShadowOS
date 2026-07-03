from __future__ import annotations

from pathlib import Path

from build_full_installer import CLEAN_OVERRIDES, ROOT, RUNTIME_FILES


OUTPUT = ROOT / "dist" / "shadowos_update.lua"
LEGACY_OUTPUT = ROOT / "outputs" / "shadowos_update.lua"
ROOT_OUTPUT = ROOT / "shadowos_update.lua"
VERSION = "0.1.1"

PRESERVED_EXACT = {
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

PRESERVED_PREFIXES = (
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
)

BACKUP_PATHS = [
    "boot.lua",
    "startup",
    "startup.lua",
    "system",
    "lib",
    "apps",
    "docs",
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
]

SNAPSHOT_PATHS = [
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
]

SETTINGS_ORDER = [
    "language",
    "ui_scale",
    "username",
    "version",
    "developer_mode",
    "developer_show_debug",
    "developer_performance_monitor",
    "developer_tools_visible",
    "taskbar_storage",
    "wallpaper",
    "network_autostart",
    "nickname",
    "network_status",
    "login_enabled",
    "password",
    "hostname",
    "theme",
    "modem_side",
    "boot_animation",
    "boot_animation_duration",
    "shutdown_animation",
    "boot_sound",
    "shutdown_sound",
    "lock_sound",
    "unlock_sound",
    "system_sound_volume",
    "auto_redraw_interval",
    "update_channel",
    "minecraft_day",
    "default_printer",
    "auto_login",
    "screensaver_enabled",
    "screensaver",
    "screensaver_timeout",
    "desktop_auto_arrange",
    "desktop_icon_spacing",
    "desktop_edit_mode",
]

DEFAULT_SETTINGS = {
    "language": "de",
    "ui_scale": "normal",
    "username": "user",
    "version": VERSION,
    "developer_mode": False,
    "developer_show_debug": False,
    "developer_performance_monitor": True,
    "developer_tools_visible": True,
    "taskbar_storage": False,
    "wallpaper": "data/wallpapers/shadowos.nfp",
    "network_autostart": False,
    "nickname": "Shadow",
    "network_status": "offline",
    "login_enabled": False,
    "password": "",
    "hostname": "shadowos",
    "theme": "shadow_dark",
    "modem_side": "",
    "boot_animation": True,
    "boot_animation_duration": 1,
    "shutdown_animation": True,
    "boot_sound": True,
    "shutdown_sound": True,
    "lock_sound": True,
    "unlock_sound": True,
    "system_sound_volume": 1,
    "auto_redraw_interval": 1,
    "update_channel": "stable",
    "minecraft_day": 0,
    "default_printer": "",
    "auto_login": True,
    "screensaver_enabled": True,
    "screensaver": "matrix",
    "screensaver_timeout": 0,
    "desktop_auto_arrange": True,
    "desktop_icon_spacing": 12,
    "desktop_edit_mode": False,
}


def is_preserved(path: str) -> bool:
    return path in PRESERVED_EXACT or any(path.startswith(prefix) for prefix in PRESERVED_PREFIXES)


def long_bracket(text: str) -> str:
    for level in range(0, 20):
        eq = "=" * level
        close = f"]{eq}]"
        if close not in text:
            return f"[{eq}[\n{text}]{eq}]"
    raise ValueError("No Lua long-bracket delimiter available")


def lua_string(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_value(value: object) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    return lua_string(str(value))


def read_file(path: str) -> str:
    if path in CLEAN_OVERRIDES:
        return CLEAN_OVERRIDES[path]
    content = (ROOT / path).read_text(encoding="utf-8")
    return content.replace("\r\n", "\n").replace("\r", "\n")


UPDATE_HEADER = """-- ShadowOS Update-Paket
-- Nutzung auf bestehender Installation:
--   shadowos_update.lua
-- Rollback:
--   shadowos_update.lua rollback data/backups/<backup>

local VERSION = "__VERSION__"
local UPDATE_LOG = "data/logs/update.log"

local function println(text)
  print("[ShadowOS Update] " .. tostring(text))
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

local function append_log(text)
  ensure_dir("data/logs")
  local handle = fs.open(UPDATE_LOG, "a")
  if handle then
    handle.writeLine("[" .. textutils.formatTime(os.time(), true) .. "] " .. tostring(text))
    handle.close()
  end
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

local function copy_file(source, target)
  local content = read_file(source)
  if content == nil then
    return false
  end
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

local function starts_with(value, prefix)
  return string.sub(value, 1, #prefix) == prefix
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

local function unique_backup_dir()
  local stamp = "update_" .. timestamp()
  local base = fs.combine("data/backups", stamp)
  local candidate = base
  local index = 1
  while fs.exists(candidate) do
    candidate = base .. "_" .. tostring(index)
    index = index + 1
  end
  return candidate
end

local function unique_snapshot_file()
  local stamp = "update_" .. timestamp()
  local base = fs.combine("data/snapshots", stamp .. ".cfg")
  local candidate = base
  local index = 1
  while fs.exists(candidate) do
    candidate = fs.combine("data/snapshots", stamp .. "_" .. tostring(index) .. ".cfg")
    index = index + 1
  end
  return candidate
end

local function unique_report_file()
  local stamp = "update_report_" .. timestamp()
  local base = fs.combine("data/logs", stamp .. ".cfg")
  local candidate = base
  local index = 1
  while fs.exists(candidate) do
    candidate = fs.combine("data/logs", stamp .. "_" .. tostring(index) .. ".cfg")
    index = index + 1
  end
  return candidate
end
"""


UPDATE_LOGIC = """
local function is_preserved_path(path)
  path = tostring(path or "")
  if PRESERVED_EXACT[path] then
    return true
  end
  for _, prefix in ipairs(PRESERVED_PREFIXES) do
    if starts_with(path, prefix) then
      return true
    end
  end
  return false
end

local function backup_existing()
  local backup_dir = unique_backup_dir()
  ensure_dir(backup_dir)
  for _, path in ipairs(BACKUP_PATHS) do
    if fs.exists(path) then
      copy_tree(path, fs.combine(backup_dir, path))
    end
  end
  append_log("Backup erstellt: " .. backup_dir)
  return backup_dir
end

local function create_snapshot()
  ensure_dir("data/snapshots")
  local files = {}
  for _, path in ipairs(SNAPSHOT_PATHS) do
    if fs.exists(path) and not fs.isDir(path) then
      files[path] = read_file(path) or ""
    end
  end
  local path = unique_snapshot_file()
  write_file(path, textutils.serialize({
    kind = "update_snapshot",
    version = current_version(),
    new_version = VERSION,
    created = timestamp(),
    files = files,
  }))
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
  append_log("Rollback wiederhergestellt: " .. tostring(backup_dir))
  return true
end

local function manifest_path()
  return "data/update_manifest.cfg"
end

local function read_manifest()
  local data = read_table(manifest_path())
  if type(data) == "table" and type(data.files) == "table" then
    return data
  end
  return { version = "unbekannt", files = {} }
end

local function file_map()
  local map = {}
  for _, file in ipairs(FILES) do
    map[file.path] = file
  end
  return map
end

local function write_manifest()
  local files = {}
  for _, file in ipairs(FILES) do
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

local function sorted_insert(list, value)
  table.insert(list, value)
end

local function sort_list(list)
  table.sort(list)
  return list
end

local function collect_change_report()
  local report = {
    old_version = current_version(),
    new_version = VERSION,
    changed = {},
    added = {},
    removed = {},
    backup = "",
    snapshot = "",
    status = "pending",
  }
  local old_manifest = read_manifest()
  local current_files = file_map()
  for _, file in ipairs(FILES) do
    if not is_preserved_path(file.path) then
      local current = read_file(file.path)
      if current == nil then
        sorted_insert(report.added, file.path)
      elseif current ~= file.content then
        sorted_insert(report.changed, file.path)
      end
    end
  end
  for path in pairs(old_manifest.files or {}) do
    if not current_files[path] and not is_preserved_path(path) and fs.exists(path) then
      sorted_insert(report.removed, path)
    end
  end
  sort_list(report.changed)
  sort_list(report.added)
  sort_list(report.removed)
  return report
end

local function serialize_value(value)
  if type(value) == "string" then
    return string.format("%q", value)
  elseif type(value) == "boolean" or type(value) == "number" then
    return tostring(value)
  end
  return "nil"
end

local function settings_table_content(values)
  local lines = { "{" }
  for _, key in ipairs(SETTINGS_ORDER) do
    table.insert(lines, "  " .. key .. " = " .. serialize_value(values[key]) .. ",")
  end
  table.insert(lines, "}")
  table.insert(lines, "")
  return table.concat(lines, "\\n")
end

local function migrate_settings()
  local existing = read_table("data/settings.cfg") or {}
  local migrated = {}
  for _, key in ipairs(SETTINGS_ORDER) do
    if key == "version" then
      migrated[key] = VERSION
    elseif existing[key] ~= nil then
      migrated[key] = existing[key]
    else
      migrated[key] = DEFAULT_SETTINGS[key]
    end
  end
  write_file("data/settings.cfg", settings_table_content(migrated))
  append_log("Einstellungen migriert: " .. tostring(existing.version or "unbekannt") .. " -> " .. VERSION)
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
    source = tostring(source or "update"),
    changed_count = #(report and report.changed or {}),
    added_count = #(report and report.added or {}),
    removed_count = #(report and report.removed or {}),
    note = "Update-Paket",
  })
  write_file("data/changelog.cfg", textutils.serialize(changelog))
  append_log("Changelog aktualisiert: " .. tostring(old_version or "unbekannt") .. " -> " .. tostring(new_version or VERSION))
end

local function remove_obsolete_files(report)
  for _, path in ipairs(report.removed or {}) do
    if not is_preserved_path(path) and fs.exists(path) and not fs.isDir(path) then
      fs.delete(path)
      append_log("Veraltete Datei entfernt: " .. path)
    end
  end
end

local function write_payload()
  for _, dir in ipairs(DIRS) do
    ensure_dir(dir)
  end
  for index, file in ipairs(FILES) do
    if not is_preserved_path(file.path) then
      write_file(file.path, file.content)
    end
    if index % 12 == 0 then
      println("Dateien aktualisiert: " .. tostring(index) .. "/" .. tostring(#FILES))
    end
  end
  local startup_content = [[if shell and shell.run then
  shell.run("/boot.lua")
else
  dofile("boot.lua")
end
]]
  write_file("startup", startup_content)
  write_file("startup.lua", startup_content)
end

local function verify_required()
  local missing = {}
  for _, path in ipairs(REQUIRED) do
    if not fs.exists(path) then
      table.insert(missing, path)
    end
  end
  if #missing > 0 then
    for _, path in ipairs(missing) do
      println("Fehlt: " .. path)
    end
    return false
  end
  return true
end

local function print_limited(title, list)
  println(title .. ": " .. tostring(#list))
  for index, path in ipairs(list) do
    if index <= 10 then
      println("  " .. path)
    elseif index == 11 then
      println("  ...")
      break
    end
  end
end

local function write_update_report(report)
  ensure_dir("data/logs")
  local path = unique_report_file()
  report.created = timestamp()
  write_file(path, textutils.serialize(report))
  append_log("Update-Report geschrieben: " .. path)
  return path
end

local function run_update()
  if not is_installed() then
    error("Keine bestehende ShadowOS-Installation gefunden. Bitte Vollinstaller nutzen.", 0)
  end
  println("Eigenstaendiges Update-Paket startet.")
  local report = collect_change_report()
  println("Alte Version: " .. tostring(report.old_version))
  println("Neue Version: " .. tostring(report.new_version))
  print_limited("Geaenderte Dateien", report.changed)
  print_limited("Neue Dateien", report.added)
  print_limited("Entfernte Dateien", report.removed)

  report.snapshot = create_snapshot()
  report.backup = backup_existing()

  write_payload()
  migrate_settings()
  migrate_statistics()
  migrate_changelog(report.old_version, VERSION, "update", report)
  remove_obsolete_files(report)
  write_manifest()

  if not verify_required() then
    report.status = "failed"
    local report_path = write_update_report(report)
    println("Update fehlgeschlagen. Report: /" .. report_path)
    println("Rollback: shadowos_update.lua rollback " .. tostring(report.backup))
    return false
  end

  report.status = "success"
  local report_path = write_update_report(report)
  println("Update erfolgreich.")
  println("Report: /" .. report_path)
  println("Backup: /" .. tostring(report.backup))
  return true
end

local args = { ... }
if args[1] == "rollback" then
  local backup_dir = args[2]
  if restore_backup(backup_dir) then
    println("Rollback erfolgreich: " .. tostring(backup_dir))
  else
    error("Rollback fehlgeschlagen. Backup nicht gefunden: " .. tostring(backup_dir), 0)
  end
  return
end

local ok, err = xpcall(run_update, debug.traceback)
if not ok then
  term.setTextColor(colors.red)
  println("FEHLER:")
  print(err)
  term.setTextColor(colors.white)
  pcall(append_log, "Update-Fehler: " .. tostring(err))
  return
end

if os.shutdown then
  os.shutdown()
end
"""


def build() -> None:
    missing = [path for path in RUNTIME_FILES if path not in CLEAN_OVERRIDES and not (ROOT / path).is_file()]
    if missing:
        raise SystemExit("Missing runtime files: " + ", ".join(missing))

    payload_files = [path for path in RUNTIME_FILES if not is_preserved(path)]

    lines: list[str] = [UPDATE_HEADER.replace("__VERSION__", VERSION)]
    lines.append("local DIRS = {")
    dirs = sorted({str(Path(path).parent).replace("\\", "/") for path in payload_files if str(Path(path).parent) not in {"", "."}})
    for directory in dirs:
        lines.append(f"  {lua_string(directory)},")
    lines.append("  \"data/logs\",")
    lines.append("  \"data/backups\",")
    lines.append("  \"data/snapshots\",")
    lines.append("}\n")

    lines.append("local REQUIRED = {")
    for path in ["boot.lua", "startup", "startup.lua", "system/kernel.lua", "lib/shadow_api.lua", "apps/terminal.lua"]:
        lines.append(f"  {lua_string(path)},")
    lines.append("}\n")

    lines.append("local PRESERVED_EXACT = {")
    for path in sorted(PRESERVED_EXACT):
        lines.append(f"  [{lua_string(path)}] = true,")
    lines.append("}\n")

    lines.append("local PRESERVED_PREFIXES = {")
    for prefix in PRESERVED_PREFIXES:
        lines.append(f"  {lua_string(prefix)},")
    lines.append("}\n")

    lines.append("local BACKUP_PATHS = {")
    for path in BACKUP_PATHS:
        lines.append(f"  {lua_string(path)},")
    lines.append("}\n")

    lines.append("local SNAPSHOT_PATHS = {")
    for path in SNAPSHOT_PATHS:
        lines.append(f"  {lua_string(path)},")
    lines.append("}\n")

    lines.append("local SETTINGS_ORDER = {")
    for key in SETTINGS_ORDER:
        lines.append(f"  {lua_string(key)},")
    lines.append("}\n")

    lines.append("local DEFAULT_SETTINGS = {")
    for key in SETTINGS_ORDER:
        lines.append(f"  {key} = {lua_value(DEFAULT_SETTINGS[key])},")
    lines.append("}\n")

    lines.append("local FILES = {")
    for path in payload_files:
        content = read_file(path)
        lines.append("  {")
        lines.append(f"    path = {lua_string(path)},")
        lines.append(f"    content = {long_bracket(content)},")
        lines.append("  },")
    lines.append("}\n")
    lines.append(UPDATE_LOGIC)

    update_script = "\n".join(lines)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    LEGACY_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(update_script, encoding="utf-8", newline="\n")
    LEGACY_OUTPUT.write_text(update_script, encoding="utf-8", newline="\n")
    ROOT_OUTPUT.write_text(update_script, encoding="utf-8", newline="\n")

    print(f"Wrote {OUTPUT}")
    print(f"Wrote {LEGACY_OUTPUT}")
    print(f"Wrote {ROOT_OUTPUT}")
    print(f"Payload files: {len(payload_files)}")
    print(f"Update package bytes: {OUTPUT.stat().st_size}")


if __name__ == "__main__":
    build()
