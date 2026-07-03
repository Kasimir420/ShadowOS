local dev_tools = {}

local tabs = {
  { id = "overview", label = "System" },
  { id = "logs", label = "Logs" },
  { id = "crashes", label = "Crashes" },
  { id = "performance", label = "Performance" },
  { id = "shadownet", label = "ShadowNet" },
  { id = "database", label = "Pruefung" },
}

local function trim(value)
  value = tostring(value or "")
  value = string.gsub(value, "^%s+", "")
  value = string.gsub(value, "%s+$", "")
  return value
end

local function lower(value)
  return string.lower(tostring(value or ""))
end

local function format_bytes(value)
  value = tonumber(value)
  if not value then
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

local function line(text, kind, data)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    data = data,
  }
end

local function split_lines(text)
  local rows = {}
  for value in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    table.insert(rows, line(value))
    if #rows >= 240 then
      table.insert(rows, line("... gekuerzt ...", "muted"))
      break
    end
  end
  if #rows == 0 then
    table.insert(rows, line("(leer)", "muted"))
  end
  return rows
end

function dev_tools.create(api)
  local self = {
    tab = "overview",
    scroll = 0,
    selected = 1,
    query = "",
    detail_title = nil,
    detail_rows = nil,
    detail_path = nil,
    detail_kind = nil,
    confirm_delete = nil,
    refresh_timer = nil,
    message = "Tab wechselt Ansicht. Pfeile/Touch scrollen.",
    skip_window_clear = true,
  }

  local function theme()
    return api.getTheme()
  end

  local function dev_enabled()
    return api.isDeveloperMode and api.isDeveloperMode() == true
  end

  function self:set_tab(tab)
    self.tab = tab
    self.scroll = 0
    self.selected = 1
    self.detail_title = nil
    self.detail_rows = nil
    self.detail_path = nil
    self.detail_kind = nil
    self.confirm_delete = nil
    self.message = "Ansicht: " .. tab
    return true
  end

  function self:next_tab()
    for index, tab in ipairs(tabs) do
      if tab.id == self.tab then
        local next_tab = tabs[(index % #tabs) + 1]
        return self:set_tab(next_tab.id)
      end
    end
    return self:set_tab("overview")
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:overview_rows()
    local overview = api.getDeveloperOverview and api.getDeveloperOverview() or {}
    local storage = overview.storage or {}
    local rows = {
      line("Systemuebersicht", "title"),
      line("Version: " .. tostring(overview.version or "?")),
      line("Build: " .. tostring(overview.build_version or "?")),
      line("Uptime: " .. tostring(overview.uptime_text or format_seconds(overview.uptime))),
      line("Speicher: " .. tostring(storage.used_text or "?") .. " / " .. tostring(storage.total_text or "?") .. " (" .. tostring(storage.percent_text or "?") .. ")"),
      line("Apps: " .. tostring(overview.app_count or 0)),
      line("Kontakte: " .. tostring(overview.contact_count or 0)),
      line("Firmen: " .. tostring(overview.company_count or 0)),
      line("Fraktionen: " .. tostring(overview.faction_count or 0)),
      line("ShadowNet-Nachrichten: " .. tostring(overview.message_count or 0)),
      line("Offene Fenster: " .. tostring(#(overview.windows or {}))),
      line("Registrierte Apps: " .. tostring(overview.registered_apps or 0)),
    }
    local settings = api.getSettings and api.getSettings() or {}
    table.insert(rows, line(""))
    table.insert(rows, line("Entwicklermodus", "section"))
    table.insert(rows, line("Debug-Informationen: " .. tostring(settings.developer_show_debug == true)))
    table.insert(rows, line("Performance-Monitor: " .. tostring(settings.developer_performance_monitor ~= false)))
    table.insert(rows, line("Developer-Tools sichtbar: " .. tostring(settings.developer_tools_visible ~= false)))
    return rows
  end

  function self:logs_rows()
    local rows = { line("Log Viewer", "title"), line("Suche: " .. (self.query ~= "" and self.query or "-"), "muted") }
    local logs = api.listDeveloperLogs and api.listDeveloperLogs(self.query) or {}
    for index, log in ipairs(logs) do
      local marker = index == self.selected and ">" or " "
      table.insert(rows, line(marker .. " " .. tostring(log.name) .. "  " .. format_bytes(log.size), "log", log))
    end
    if #logs == 0 then
      table.insert(rows, line("(keine Logs)", "muted"))
    end
    return rows
  end

  function self:crash_rows()
    local rows = { line("Crash Report Viewer", "title") }
    local crashes = api.listDeveloperCrashReports and api.listDeveloperCrashReports() or {}
    for index, crash in ipairs(crashes) do
      local marker = index == self.selected and ">" or " "
      table.insert(rows, line(marker .. " " .. tostring(crash.name) .. "  " .. tostring(crash.summary or ""), "crash", crash))
    end
    if #crashes == 0 then
      table.insert(rows, line("(keine Crash Reports)", "muted"))
    end
    return rows
  end

  function self:performance_rows()
    local perf = api.getDeveloperPerformance and api.getDeveloperPerformance() or {}
    local storage = perf.storage or {}
    return {
      line("Performance Monitor", "title"),
      line("Speicher: " .. tostring(storage.used_text or "?") .. " / " .. tostring(storage.total_text or "?") .. " (" .. tostring(storage.percent_text or "?") .. ")"),
      line("Uptime: " .. tostring(perf.uptime_text or format_seconds(perf.uptime))),
      line("Redraw-Intervall: " .. tostring(perf.redraw_interval or "?") .. "s"),
      line("Auto-Timer: " .. tostring(perf.auto_timer or "?") .. "s"),
      line("Draws: " .. tostring(perf.draw_count or 0)),
      line("Events: " .. tostring(perf.event_count or 0)),
      line("Letzter Draw: " .. string.format("%.4f", tonumber(perf.last_draw_duration) or 0)),
      line("Durchschnitt Draw: " .. string.format("%.4f", tonumber(perf.average_draw_duration) or 0)),
      line("Max Draw: " .. string.format("%.4f", tonumber(perf.max_draw_duration) or 0)),
      line("Draw-Grund: " .. tostring(perf.last_draw_reason or "")),
      line("Redraw dirty: " .. tostring(perf.redraw_dirty == true)),
      line("Redraw-Grund: " .. tostring(perf.redraw_reason or "")),
      line("Laufende Fenster: " .. tostring(perf.windows or 0)),
      line("Registrierte Apps: " .. tostring(perf.registered_apps or 0)),
    }
  end

  function self:shadownet_rows()
    local diag = api.getDeveloperShadowNetDiagnostics and api.getDeveloperShadowNetDiagnostics() or {}
    local summary = diag.summary or {}
    local rows = {
      line("ShadowNet Diagnose", "title"),
      line("Status: " .. (diag.ok and "OK" or "Warnungen"), diag.ok and "text" or "warning"),
      line("Profile: " .. tostring(summary.profile_count or 0)),
      line("Nachrichten: " .. tostring(summary.message_count or 0)),
      line("Firmen: " .. tostring(summary.company_count or 0)),
      line("Fraktionen: " .. tostring(summary.faction_count or 0)),
      line("Kontakt-Links: " .. tostring(summary.contact_link_count or 0)),
      line(""),
      line("Inkonsistenzen", "section"),
    }
    for _, issue in ipairs(diag.issues or {}) do
      table.insert(rows, line("- " .. tostring(issue.text or issue.kind), "warning"))
    end
    if #(diag.issues or {}) == 0 then
      table.insert(rows, line("(keine Inkonsistenzen gefunden)", "muted"))
    end
    return rows
  end

  function self:database_rows()
    local check = api.getDeveloperDatabaseCheck and api.getDeveloperDatabaseCheck() or {}
    local rows = {
      line("Datenbank-/Dateipruefung", "title"),
      line("Status: " .. (check.ok and "OK" or "Warnungen"), check.ok and "text" or "warning"),
      line("ShadowNet-Probleme: " .. tostring(check.issue_count or 0)),
      line(""),
    }
    for _, item in ipairs(check.checks or {}) do
      local status = item.valid and "OK" or tostring(item.message or "Fehler")
      table.insert(rows, line(tostring(item.path) .. ": " .. status, item.valid and "text" or "warning"))
    end
    return rows
  end

  function self:event_rows()
    local rows = { line("Debug Events", "title") }
    for _, event in ipairs(api.listRecentEvents and api.listRecentEvents() or {}) do
      table.insert(rows, line(tostring(event.name) .. " @" .. string.format("%.2f", tonumber(event.at) or 0)))
    end
    return rows
  end

  function self:rows()
    if not dev_enabled() then
      return {
        line("Developer Tools", "title"),
        line("Entwicklermodus ist deaktiviert.", "warning"),
        line("Aktiviere ihn in den Einstellungen."),
      }
    end
    if self.detail_rows then
      local rows = { line(self.detail_title or "Details", "title") }
      for _, row in ipairs(self.detail_rows) do
        table.insert(rows, row)
      end
      return rows
    elseif self.tab == "logs" then
      return self:logs_rows()
    elseif self.tab == "crashes" then
      return self:crash_rows()
    elseif self.tab == "performance" then
      return self:performance_rows()
    elseif self.tab == "shadownet" then
      return self:shadownet_rows()
    elseif self.tab == "database" then
      return self:database_rows()
    end
    local settings = api.getSettings and api.getSettings() or {}
    if settings.developer_show_debug == true and self.tab == "overview" then
      local rows = self:overview_rows()
      table.insert(rows, line(""))
      for _, row in ipairs(self:event_rows()) do
        table.insert(rows, row)
      end
      return rows
    end
    return self:overview_rows()
  end

  function self:clamp(rect)
    local rows = self:rows()
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(math.max(0, #rows - visible), tonumber(self.scroll) or 0))
    local selectable = self:selectable_items()
    if #selectable == 0 then
      self.selected = 1
    elseif self.selected < 1 then
      self.selected = 1
    elseif self.selected > #selectable then
      self.selected = #selectable
    end
  end

  function self:selectable_items()
    if self.tab == "logs" and not self.detail_rows then
      return api.listDeveloperLogs and api.listDeveloperLogs(self.query) or {}
    elseif self.tab == "crashes" and not self.detail_rows then
      return api.listDeveloperCrashReports and api.listDeveloperCrashReports() or {}
    end
    return {}
  end

  function self:scroll_by(delta, rect)
    local rows = self:rows()
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(math.max(0, #rows - visible), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:paint_line(rect, y, text, color, bg)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(bg or theme().window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:clear_rect(rect, colorset)
    for row = 0, rect.h - 1 do
      self:paint_line(rect, rect.y + row, "", colorset.text, colorset.window)
    end
  end

  function self:tab_bar()
    local labels = {}
    for _, tab in ipairs(tabs) do
      local label = tab.id == self.tab and ("[" .. tab.label .. "]") or tab.label
      table.insert(labels, label)
    end
    return table.concat(labels, " ")
  end

  function self:footer()
    if self.detail_rows then
      return "B Zurueck  D Loeschen"
    elseif self.tab == "logs" then
      return "Enter Oeffnen  S Suche  D Loeschen  Tab Ansicht"
    elseif self.tab == "crashes" then
      return "Enter Oeffnen  D Loeschen  Tab Ansicht"
    end
    return "Tab Ansicht  Pfeile/Touch scrollen"
  end

  function self:render(rect)
    local colorset = theme()
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local rows = self:rows()
    self:paint_line(rect, rect.y, "Developer Tools", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, self:tab_bar(), colorset.muted, colorset.window)

    local visible = self:visible_rows(rect)
    for index = 1, visible do
      local row = rows[self.scroll + index]
      local color = colorset.text
      if row and (row.kind == "title" or row.kind == "section") then
        color = colorset.accent
      elseif row and row.kind == "muted" then
        color = colorset.muted
      elseif row and row.kind == "warning" then
        color = colors.yellow
      elseif row and (row.kind == "log" or row.kind == "crash") then
        color = colorset.text
      end
      self:paint_line(rect, rect.y + 1 + index, row and row.text or "", color, colorset.window)
    end

    self:paint_line(rect, rect.y + rect.h - 2, self:footer(), colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
    self:start_refresh_timer()
  end

  function self:start_refresh_timer()
    local settings = api.getSettings and api.getSettings() or {}
    if not self.refresh_timer and settings.developer_performance_monitor ~= false and os.startTimer then
      self.refresh_timer = os.startTimer(2)
    end
  end

  function self:open_selected()
    if self.tab == "logs" then
      local log = self:selectable_items()[self.selected]
      if not log then
        self.message = "Kein Log ausgewaehlt."
        return true
      end
      local content, err = api.readDeveloperLog(log.path)
      if content then
        self.detail_title = "Log: " .. tostring(log.name)
        self.detail_rows = split_lines(content)
        self.detail_path = log.path
        self.detail_kind = "log"
        self.scroll = 0
        self.message = "Log geoeffnet."
      else
        self.message = tostring(err or "Log konnte nicht geoeffnet werden.")
      end
      return true
    elseif self.tab == "crashes" then
      local crash = self:selectable_items()[self.selected]
      if not crash then
        self.message = "Kein Crash Report ausgewaehlt."
        return true
      end
      local content, err = api.readDeveloperCrashReport(crash.path)
      if content then
        self.detail_title = "Crash: " .. tostring(crash.name)
        self.detail_rows = split_lines(content)
        self.detail_path = crash.path
        self.detail_kind = "crash"
        self.scroll = 0
        self.message = "Crash Report geoeffnet."
      else
        self.message = tostring(err or "Crash Report konnte nicht geoeffnet werden.")
      end
      return true
    end
    return false
  end

  function self:delete_selected()
    if self.detail_path and self.detail_kind == "log" then
      if self.confirm_delete ~= self.detail_path then
        self.confirm_delete = self.detail_path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteDeveloperLog(self.detail_path)
      self.detail_path = nil
      self.detail_rows = nil
      self.detail_title = nil
      self.detail_kind = nil
      self.confirm_delete = nil
      self.scroll = 0
      self.message = ok and "Log geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    elseif self.detail_path and self.detail_kind == "crash" then
      if self.confirm_delete ~= self.detail_path then
        self.confirm_delete = self.detail_path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteCrashReport(self.detail_path)
      self.detail_path = nil
      self.detail_rows = nil
      self.detail_title = nil
      self.detail_kind = nil
      self.confirm_delete = nil
      self.scroll = 0
      self.message = ok and "Crash Report geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    elseif self.tab == "logs" then
      local log = self:selectable_items()[self.selected]
      if not log then
        self.message = "Kein Log ausgewaehlt."
        return true
      end
      if self.confirm_delete ~= log.path then
        self.confirm_delete = log.path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteDeveloperLog(log.path)
      self.confirm_delete = nil
      self.message = ok and "Log geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    elseif self.tab == "crashes" then
      local crash = self:selectable_items()[self.selected]
      if not crash then
        self.message = "Kein Crash Report ausgewaehlt."
        return true
      end
      if self.confirm_delete ~= crash.path then
        self.confirm_delete = crash.path
        self.message = "Zum Loeschen erneut D druecken."
        return true
      end
      local ok, err = api.deleteCrashReport(crash.path)
      self.confirm_delete = nil
      self.message = ok and "Crash Report geloescht." or tostring(err or "Loeschen fehlgeschlagen.")
      return true
    end
    return false
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Logs suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:click_tab(x, rect)
    local rel = x - rect.x + 1
    local width = math.max(1, math.floor(rect.w / #tabs))
    local index = math.max(1, math.min(#tabs, math.floor((rel - 1) / width) + 1))
    return self:set_tab(tabs[index].id)
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.detail_rows then
      if rel <= 12 then
        self.detail_title = nil
        self.detail_rows = nil
        self.detail_path = nil
        self.detail_kind = nil
        self.confirm_delete = nil
        self.scroll = 0
        self.message = "Zurueck."
        return true
      end
      return self:delete_selected()
    elseif self.tab == "logs" then
      if rel <= 16 then
        return self:open_selected()
      elseif rel <= 26 then
        return self:prompt_search()
      elseif rel <= 38 then
        return self:delete_selected()
      end
      return self:next_tab()
    elseif self.tab == "crashes" then
      if rel <= 16 then
        return self:open_selected()
      elseif rel <= 28 then
        return self:delete_selected()
      end
      return self:next_tab()
    end
    return self:next_tab()
  end

  function self:handle_event(event, rect)
    if event[1] == "timer" and self.refresh_timer and event[2] == self.refresh_timer then
      self.refresh_timer = nil
      if self.tab == "overview" or self.tab == "performance" then
        return true
      end
      return false
    elseif event[1] == "char" and self.tab == "logs" and not self.detail_rows then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      self.confirm_delete = event[2] == keys.d and self.confirm_delete or nil
      if event[2] == keys.tab then
        return self:next_tab()
      elseif event[2] == keys.up then
        return self:scroll_by(-1, rect)
      elseif event[2] == keys.down then
        return self:scroll_by(1, rect)
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
      elseif event[2] == keys.home then
        self.scroll = 0
        return true
      elseif event[2] == keys["end"] then
        self.scroll = math.max(0, #self:rows() - self:visible_rows(rect))
        return true
      elseif event[2] == keys.enter then
        return self:open_selected()
      elseif event[2] == keys.s and self.tab == "logs" and not self.detail_rows then
        return self:prompt_search()
      elseif event[2] == keys.d then
        return self:delete_selected()
      elseif event[2] == keys.b or event[2] == keys.left or event[2] == keys.escape then
        if self.detail_rows then
          self.detail_title = nil
          self.detail_rows = nil
          self.detail_path = nil
          self.detail_kind = nil
          self.scroll = 0
          self.message = "Zurueck."
          return true
        end
      elseif event[2] == keys.backspace and self.tab == "logs" and not self.detail_rows then
        self.query = string.sub(self.query, 1, -2)
        self.selected = 1
        self.scroll = 0
        return true
      end
      return false
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y == rect.y + 1 then
        return self:click_tab(x, rect)
      elseif y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      elseif x >= rect.x + rect.w - 2 then
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 4 or -4, rect)
      end
      if (self.tab == "logs" or self.tab == "crashes") and not self.detail_rows then
        local row = y - rect.y - 3
        if row >= 1 then
          local index = self.scroll + row - 1
          local offset = self.tab == "logs" and 2 or 1
          local item_index = index - offset
          if item_index >= 1 and self:selectable_items()[item_index] then
            self.selected = item_index
            return self:open_selected()
          end
        end
        return true
      end
      return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 4 or -4, rect)
    end
    return false
  end

  return self
end

return dev_tools
