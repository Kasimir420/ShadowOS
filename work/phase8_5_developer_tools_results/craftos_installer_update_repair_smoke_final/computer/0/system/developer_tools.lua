local developer_tools = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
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
    table.sort(result)
    return result
  end
  return {}
end

local function safe_size(path)
  if not safe_exists(path) or safe_is_dir(path) then
    return 0
  end
  local ok, size = pcall(fs.getSize, path)
  if ok and type(size) == "number" then
    return size
  end
  return 0
end

local function read_text(path, max_bytes)
  if not safe_exists(path) or safe_is_dir(path) then
    return nil, "Datei nicht gefunden."
  end
  local ok_open, handle = pcall(fs.open, path, "r")
  if not ok_open or not handle then
    return nil, "Datei konnte nicht gelesen werden."
  end
  local ok_read, content = pcall(function()
    return handle.readAll()
  end)
  pcall(function()
    handle.close()
  end)
  if not ok_read then
    return nil, tostring(content)
  end
  content = tostring(content or "")
  max_bytes = tonumber(max_bytes) or 12000
  if max_bytes > 0 and #content > max_bytes then
    content = string.sub(content, #content - max_bytes + 1) .. "\n... gekuerzt ..."
  end
  return content
end

local function read_table(path)
  local content = read_text(path, 0)
  if type(content) ~= "string" then
    return nil
  end
  local ok, data = pcall(textutils.unserialize, content)
  if ok and type(data) == "table" then
    return data
  end
  return nil
end

local function first_error_line(content)
  content = tostring(content or "")
  for line in string.gmatch(content .. "\n", "([^\n]*)\n") do
    if string.find(lower(line), "fehler", 1, true) or string.find(lower(line), "error", 1, true) then
      return line
    end
  end
  return ""
end

local function format_seconds(value)
  value = tonumber(value) or 0
  local hours = math.floor(value / 3600)
  local minutes = math.floor((value % 3600) / 60)
  local seconds = math.floor(value % 60)
  if hours > 0 then
    return string.format("%dh %02dm %02ds", hours, minutes, seconds)
  elseif minutes > 0 then
    return string.format("%dm %02ds", minutes, seconds)
  end
  return tostring(seconds) .. "s"
end

local function contact_key_map(contacts)
  local lookup = {}
  for _, contact in ipairs(contacts or {}) do
    local values = {
      contact.id,
      contact.name,
      contact.nickname,
      contact.shadownet_id,
      contact.shadownet_name,
    }
    for _, value in ipairs(values) do
      value = trim(value)
      if value ~= "" then
        lookup[lower(value)] = contact
      end
    end
  end
  return lookup
end

local function has_contact(lookup, value)
  value = trim(value)
  return value ~= "" and lookup[lower(value)] ~= nil
end

local function map_by_id(items)
  local result = {}
  for _, item in ipairs(items or {}) do
    if trim(item.id) ~= "" then
      result[lower(item.id)] = item
    end
  end
  return result
end

function developer_tools.init(kernel)
  local self = {
    kernel = kernel,
    events = {},
    max_events = 80,
  }

  function self:enabled()
    return self.kernel.settings:get("developer_mode") == true
  end

  function self:tools_visible()
    return self:enabled() and self.kernel.settings:get("developer_tools_visible") ~= false
  end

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

  function self:storage()
    if self.kernel.statistics and self.kernel.statistics.storage then
      return self.kernel.statistics:storage()
    end
    return {}
  end

  function self:overview()
    local system = self.kernel:system_info()
    local shadownet = self.kernel.shadownet and self.kernel.shadownet.summary and self.kernel.shadownet:summary() or {}
    local apps = self.kernel.app_manager and self.kernel.app_manager:list(true) or {}
    local contact_count = 0
    if self.kernel.contacts and self.kernel.contacts.count then
      contact_count = self.kernel.contacts:count()
    elseif self.kernel.contacts and self.kernel.contacts.list then
      contact_count = #self.kernel.contacts:list()
    end
    return {
      version = self.kernel.display_version or self.kernel.version,
      build_version = self.kernel.version,
      uptime = os.clock(),
      uptime_text = format_seconds(os.clock()),
      storage = self:storage(),
      app_count = #apps,
      contact_count = contact_count,
      company_count = shadownet.company_count or 0,
      faction_count = shadownet.faction_count or 0,
      message_count = shadownet.message_count or 0,
      windows = system.windows or {},
      registered_apps = #apps,
    }
  end

  function self:list_logs(query)
    local result = {}
    local dir = self.kernel:path("data/logs")
    query = lower(trim(query))
    for _, file_name in ipairs(safe_list(dir)) do
      local path = fs.combine(dir, file_name)
      if not safe_is_dir(path) then
        local haystack = lower(file_name)
        if query == "" or string.find(haystack, query, 1, true) then
          table.insert(result, {
            name = file_name,
            path = path,
            size = safe_size(path),
          })
        end
      end
    end
    table.sort(result, function(a, b)
      return a.name < b.name
    end)
    return result
  end

  function self:read_log(path)
    return read_text(path, 16000)
  end

  function self:delete_log(path)
    path = tostring(path or "")
    if path == "" or not safe_exists(path) or safe_is_dir(path) then
      return false, "Log nicht gefunden."
    end
    local log_dir = self.kernel:path("data/logs")
    if fs.getDir(path) ~= log_dir then
      return false, "Nur ShadowOS-Logs duerfen geloescht werden."
    end
    local ok, err = pcall(fs.delete, path)
    return ok, err
  end

  function self:list_crash_reports()
    local result = {}
    for _, crash in ipairs(self.kernel.crashes:list()) do
      local content = read_text(crash.path, 4000) or ""
      local summary = first_error_line(content)
      table.insert(result, {
        name = crash.name,
        path = crash.path,
        size = safe_size(crash.path),
        summary = summary ~= "" and summary or "Crash Report",
      })
    end
    return result
  end

  function self:read_crash_report(path)
    return read_text(path, 16000)
  end

  function self:performance()
    local perf = self.kernel.performance:stats()
    local redraw = self.kernel.redraw:stats()
    return {
      storage = self:storage(),
      uptime = perf.uptime,
      uptime_text = format_seconds(perf.uptime),
      redraw_interval = self.kernel:redraw_interval(),
      auto_timer = self.kernel.settings:get("auto_redraw_interval"),
      draw_count = perf.draw_count,
      event_count = perf.event_count,
      average_draw_duration = perf.average_draw_duration,
      last_draw_duration = perf.last_draw_duration,
      max_draw_duration = perf.max_draw_duration,
      last_draw_reason = perf.last_draw_reason,
      redraw_dirty = redraw.dirty,
      redraw_reason = redraw.reason,
      windows = #(self.kernel.window_manager:list()),
      registered_apps = #(self.kernel.app_manager:list(true)),
    }
  end

  function self:shadownet_diagnostics()
    local issues = {}
    local contacts = self.kernel.contacts and self.kernel.contacts:list() or {}
    local contact_lookup = contact_key_map(contacts)
    local companies = self.kernel.shadownet and self.kernel.shadownet:list("companies") or {}
    local factions = self.kernel.shadownet and self.kernel.shadownet:list("factions") or {}
    local messages = self.kernel.shadownet and self.kernel.shadownet:list("messages") or {}
    local company_by_id = map_by_id(companies)
    local faction_by_id = map_by_id(factions)

    local function issue(kind, text)
      table.insert(issues, {
        kind = kind,
        text = text,
      })
    end

    for _, company in ipairs(companies) do
      if trim(company.owner) ~= "" and not has_contact(contact_lookup, company.owner) then
        issue("firma", "Firma " .. tostring(company.id) .. ": Eigentuemer nicht in Kontakte.")
      end
      if trim(company.faction_id) ~= "" and not faction_by_id[lower(company.faction_id)] then
        issue("firma", "Firma " .. tostring(company.id) .. ": Fraktion fehlt: " .. tostring(company.faction_id))
      end
      for _, member in ipairs(company.members or {}) do
        if not has_contact(contact_lookup, member.contact_id) then
          issue("firma", "Firma " .. tostring(company.id) .. ": Mitglied fehlt: " .. tostring(member.contact_id))
        end
      end
    end

    for _, faction in ipairs(factions) do
      if trim(faction.founder) ~= "" and not has_contact(contact_lookup, faction.founder) then
        issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Gruender nicht in Kontakte.")
      end
      for _, member in ipairs(faction.members or {}) do
        if not has_contact(contact_lookup, member.contact_id) then
          issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Mitglied fehlt: " .. tostring(member.contact_id))
        end
      end
      for _, company_id in ipairs(faction.companies or {}) do
        local company = company_by_id[lower(company_id)]
        if not company then
          issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Firma fehlt: " .. tostring(company_id))
        elseif trim(company.faction_id) ~= trim(faction.id) then
          issue("fraktion", "Fraktion " .. tostring(faction.id) .. ": Firma " .. tostring(company_id) .. " verweist auf andere Fraktion.")
        end
      end
    end

    for _, company in ipairs(companies) do
      local faction_id = trim(company.faction_id)
      if faction_id ~= "" then
        local faction = faction_by_id[lower(faction_id)]
        local linked = false
        for _, current_id in ipairs(faction and faction.companies or {}) do
          if lower(current_id) == lower(company.id) then
            linked = true
          end
        end
        if faction and not linked then
          issue("firma", "Firma " .. tostring(company.id) .. ": Fraktions-Gegenlink fehlt.")
        end
      end
    end

    for _, message in ipairs(messages) do
      if trim(message.sender) == "" then
        issue("nachricht", "Nachricht " .. tostring(message.id) .. ": Absender fehlt.")
      end
      if trim(message.recipient) == "" then
        issue("nachricht", "Nachricht " .. tostring(message.id) .. ": Empfaenger fehlt.")
      end
    end

    local summary = self.kernel.shadownet and self.kernel.shadownet:summary() or {}
    return {
      summary = summary,
      issues = issues,
      ok = #issues == 0,
    }
  end

  function self:database_check()
    local checks = {}
    local required = {
      { id = "settings", path = "data/settings.cfg", table_required = true },
      { id = "contacts", path = "data/contacts.cfg", table_required = true },
      { id = "companies", path = "data/shadownet/companies.cfg", table_required = true },
      { id = "factions", path = "data/shadownet/factions.cfg", table_required = true },
      { id = "messages", path = "data/shadownet/messages.cfg", table_required = true },
      { id = "statistics", path = "data/statistics.cfg", table_required = true },
      { id = "app_state", path = "data/app_state.cfg", table_required = true },
      { id = "desktop_icons", path = "data/desktop_icons.cfg", table_required = true },
    }
    for _, item in ipairs(required) do
      local path = self.kernel:path(item.path)
      local exists = safe_exists(path)
      local valid = false
      local message = "OK"
      if not exists then
        message = "fehlt"
      elseif item.table_required and not read_table(path) then
        message = "ungueltig oder beschaedigt"
      else
        valid = true
      end
      table.insert(checks, {
        id = item.id,
        path = item.path,
        exists = exists,
        valid = valid,
        message = message,
      })
    end

    local diagnostics = self:shadownet_diagnostics()
    return {
      checks = checks,
      shadownet_ok = diagnostics.ok,
      issue_count = #(diagnostics.issues or {}),
      ok = diagnostics.ok,
    }
  end

  function self:status()
    local info = self.kernel:system_info()
    return {
      enabled = self:enabled(),
      tools_visible = self:tools_visible(),
      debug = self.kernel.settings:get("developer_show_debug") == true,
      performance_monitor = self.kernel.settings:get("developer_performance_monitor") ~= false,
      system = info,
      overview = self:overview(),
      redraw = self.kernel.redraw:stats(),
      performance = self.kernel.performance:stats(),
      monitors = self.kernel.monitors:list(),
      peripherals = self.kernel.peripherals:list(),
      processes = self.kernel.process_manager:list(),
      network = self.kernel.network:status(),
      crashes = self:list_crash_reports(),
      logs = self:list_logs(),
      backups = self.kernel.backups:list(),
      safe_mode = self.kernel.recovery:is_safe_mode(),
      events = self.events,
    }
  end

  return self
end

return developer_tools
