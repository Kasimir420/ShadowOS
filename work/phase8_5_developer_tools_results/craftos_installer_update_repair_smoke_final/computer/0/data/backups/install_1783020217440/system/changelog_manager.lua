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
