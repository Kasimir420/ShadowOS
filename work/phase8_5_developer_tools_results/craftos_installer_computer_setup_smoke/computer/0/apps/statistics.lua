local statistics_app = {}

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

local function line(text, kind, id)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    id = id,
  }
end

function statistics_app.create(api)
  local self = {
    scroll = 0,
    message = "Pfeile oder Touch oben/unten zum Scrollen.",
    skip_window_clear = true,
    last_rect_key = "",
    last_lines = {},
    last_rect = nil,
    uptime_timer = nil,
    uptime_updates = 0,
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  local function warning_text(warning)
    if warning == "red" then
      return "Speicherwarnung: kritisch (>90%)"
    elseif warning == "yellow" then
      return "Speicherwarnung: hoch (>80%)"
    end
    return "Speicherwarnung: keine"
  end

  function self:rows()
    local stats = api.getStatistics()
    local storage = stats.storage or {}
    local rows = {
      line(t("app.statistics.name", "ShadowOS Statistics"), "title"),
      line(""),
      line("Allgemein", "section"),
      line("Version: " .. tostring(stats.version or "?")),
      line("Installiert: " .. tostring(stats.installed_at or "unbekannt")),
      line("Letztes Update: " .. tostring(stats.last_update or "unbekannt")),
      line("Apps: " .. tostring(stats.app_count or 0)),
      line("Dateien: " .. tostring(stats.file_count or 0)),
      line("Themes: " .. tostring(stats.theme_count or 0)),
      line("Wallpaper: " .. tostring(stats.wallpaper_count or 0)),
      line("Spiele: " .. tostring(stats.game_count or 0)),
      line("Sprachen: " .. tostring(stats.language_count or 0)),
      line("Kontakte: " .. tostring(stats.contact_count or 0)),
      line("ShadowNet-Profile: " .. tostring(stats.shadownet_profile_count or 0)),
      line("ShadowNet-Nachrichten: " .. tostring(stats.shadownet_message_count or 0)),
      line("ShadowNet-Entwuerfe: " .. tostring(stats.shadownet_draft_count or 0)),
      line("ShadowNet-Archiv: " .. tostring(stats.shadownet_archived_message_count or 0)),
      line("Firmen: " .. tostring(stats.shadownet_company_count or 0)),
      line("Firmenmitglieder: " .. tostring(stats.shadownet_company_member_count or 0)),
      line("Mitglieder/Firma: " .. string.format("%.1f", tonumber(stats.shadownet_company_average_members) or 0)),
      line("Fraktionen: " .. tostring(stats.shadownet_faction_count or 0)),
      line("Fraktionsmitglieder: " .. tostring(stats.shadownet_faction_member_count or 0)),
      line("Fraktionsfirmen: " .. tostring(stats.shadownet_faction_company_count or 0)),
      line("Mitglieder/Fraktion: " .. string.format("%.1f", tonumber(stats.shadownet_faction_average_members) or 0)),
      line(""),
      line("System", "section"),
      line("Uptime: " .. format_seconds(stats.uptime), "text", "uptime"),
      line("Starts: " .. tostring(stats.boot_count or 0)),
      line("Neustarts: " .. tostring(stats.reboot_count or 0)),
      line("Letzter Start: " .. tostring(stats.last_boot or "unbekannt")),
      line("Letzter Shutdown: " .. tostring(stats.last_shutdown or "unbekannt")),
      line("Crash Reports: " .. tostring(stats.crash_count or 0)),
      line("Log-Dateien: " .. tostring(stats.log_count or 0)),
      line("Backups: " .. tostring(stats.backup_count or 0)),
      line("Snapshots: " .. tostring(stats.snapshot_count or 0)),
      line(""),
      line("Speicher", "section"),
      line("Gesamt: " .. tostring(storage.total_text or "unbekannt")),
      line("Belegt: " .. tostring(storage.used_text or "unbekannt")),
      line("Frei: " .. tostring(storage.free_text or "unbekannt")),
      line("Auslastung: " .. tostring(storage.percent_text or "unbekannt")),
      line(warning_text(storage.warning), storage.warning == "red" and "danger" or (storage.warning == "yellow" and "warning" or "text")),
      line("Taskleiste: " .. tostring(stats.taskbar_storage_enabled == true)),
      line(""),
      line("Groesste Bereiche", "section"),
    }

    local folders = stats.folders or {}
    for index = 1, math.min(6, #folders) do
      local folder = folders[index]
      table.insert(rows, line(tostring(folder.label) .. ": " .. tostring(folder.size_text) .. " (" .. tostring(folder.files or 0) .. " Dateien)"))
    end

    local developer = stats.developer or {}
    table.insert(rows, line(""))
    table.insert(rows, line("Entwicklermodus", "section"))
    table.insert(rows, line("Aktiv: " .. tostring(developer.enabled == true)))
    table.insert(rows, line("Werkzeuge verfuegbar: " .. tostring(developer.available == true)))
    table.insert(rows, line("Aufgezeichnete Events: " .. tostring(developer.events or 0)))
    return rows
  end

  function self:scroll_by(delta)
    local rows = self:rows()
    self.scroll = math.max(0, math.min(math.max(0, #rows - 1), self.scroll + delta))
    return true
  end

  function self:paint_line(rect, index, y, text, fg, theme)
    local padded = string.sub(tostring(text or ""), 1, rect.w)
    padded = padded .. string.rep(" ", math.max(0, rect.w - #padded))
    local key = tostring(fg) .. "|" .. padded
    term.setBackgroundColor(theme.window)
    term.setTextColor(fg)
    term.setCursorPos(rect.x, y)
    term.write(padded)
    self.last_lines[index] = key
  end

  function self:find_visible_row(id)
    local rows = self:rows()
    local visible = self.last_rect and math.max(1, self.last_rect.h - 1) or 0
    for index, row in ipairs(rows) do
      if row.id == id then
        local visible_index = index - self.scroll
        if visible_index >= 1 and visible_index <= visible then
          return row, visible_index
        end
        return nil, nil
      end
    end
    return nil, nil
  end

  function self:update_uptime_line()
    if not self.last_rect then
      return false
    end
    local visible = math.max(1, self.last_rect.h - 1)
    local _, visible_index = self:find_visible_row("uptime")
    if not visible_index or visible_index < 1 or visible_index > visible then
      return false
    end
    local theme = api.getTheme()
    local y = self.last_rect.y + visible_index - 1
    self:paint_line(self.last_rect, visible_index, y, "Uptime: " .. format_seconds(os.clock()), theme.text, theme)
    self.uptime_updates = self.uptime_updates + 1
    return true
  end

  function self:restart_uptime_timer()
    if os.startTimer then
      self.uptime_timer = os.startTimer(1)
    end
  end

  function self:render(rect)
    local theme = api.getTheme()
    local rows = self:rows()
    local visible = math.max(1, rect.h - 1)
    local rect_key = table.concat({ rect.x, rect.y, rect.w, rect.h }, ":")
    if rect_key ~= self.last_rect_key then
      self.last_lines = {}
    end
    self.last_rect_key = rect_key
    self.last_rect = {
      x = rect.x,
      y = rect.y,
      w = rect.w,
      h = rect.h,
    }

    for index = 1, visible do
      local row = rows[self.scroll + index]
      if row then
        local y = rect.y + index - 1
        local fg = theme.text
        if row.kind == "title" or row.kind == "section" then
          fg = theme.accent
        elseif row.kind == "danger" then
          fg = colors.red
        elseif row.kind == "warning" then
          fg = colors.yellow
        end
        self:paint_line(rect, index, y, row.text, fg, theme)
      else
        self:paint_line(rect, index, rect.y + index - 1, "", theme.text, theme)
      end
    end
    self:paint_line(rect, rect.h, rect.y + rect.h - 1, self.message, theme.muted, theme)
    self:restart_uptime_timer()
  end

  function self:handle_event(event, rect)
    if event[1] == "timer" and self.uptime_timer and event[2] == self.uptime_timer then
      self:update_uptime_line()
      self:restart_uptime_timer()
      return false
    end
    if event[1] == "key" then
      if event[2] == keys.down then
        return self:scroll_by(1)
      elseif event[2] == keys.up then
        return self:scroll_by(-1)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(6)
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-6)
      elseif event[2] == keys.home then
        self.scroll = 0
        return true
      elseif event[2] == keys["end"] then
        self.scroll = math.max(0, #self:rows() - (rect and rect.h or 10))
        return true
      end
      return false
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0)
    elseif event[1] == "mouse_click" then
      local y = event[4] or rect.y
      if y >= rect.y + math.floor(rect.h / 2) then
        return self:scroll_by(3)
      end
      return self:scroll_by(-3)
    end
    return false
  end

  return self
end

return statistics_app
