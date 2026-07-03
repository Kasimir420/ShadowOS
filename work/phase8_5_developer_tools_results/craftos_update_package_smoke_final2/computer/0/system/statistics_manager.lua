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
