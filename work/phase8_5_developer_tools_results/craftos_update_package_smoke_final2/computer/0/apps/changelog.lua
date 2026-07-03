local changelog_app = {}

local function line(text, kind)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
  }
end

local function bool_text(value)
  return value and "ja" or "nein"
end

local function section_rows(title, values)
  local rows = { line(title, "section") }
  if type(values) ~= "table" or #values == 0 then
    table.insert(rows, line("  -"))
    return rows
  end
  for _, value in ipairs(values) do
    table.insert(rows, line("  * " .. tostring(value)))
  end
  return rows
end

function changelog_app.create(api)
  local self = {
    scroll = 0,
    message = "Pfeile, Mausrad oder Touch zum Scrollen.",
    skip_window_clear = true,
    last_lines = {},
    last_rect_key = "",
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  function self:rows()
    local summary = api.getChangelogSummary()
    local releases = api.listChangelogReleases()
    local updates = api.listUpdateHistory()
    local rows = {
      line(t("app.changelog.name", "Changelog"), "title"),
      line(""),
      line("Aktuelle Version", "section"),
      line("ShadowOS: " .. tostring(summary.display_version or "unbekannt")),
      line("Build: " .. tostring(summary.build_version or "unbekannt")),
      line("Installiert: " .. tostring(summary.installed_at or "unbekannt")),
      line("Letztes Update: " .. tostring(summary.last_update or "unbekannt")),
      line("Was ist neu offen: " .. bool_text(summary.pending_whats_new == true)),
      line(""),
      line("Versionshistorie", "section"),
    }

    for _, release in ipairs(releases) do
      table.insert(rows, line(tostring(release.display or release.version) .. " (" .. tostring(release.version or "?") .. ")", "release"))
      table.insert(rows, line("Datum: " .. tostring(release.date or "unbekannt")))
      for _, item in ipairs(section_rows("Neu", release.new)) do
        table.insert(rows, item)
      end
      for _, item in ipairs(section_rows("Verbessert", release.improved)) do
        table.insert(rows, item)
      end
      for _, item in ipairs(section_rows("Behoben", release.fixed)) do
        table.insert(rows, item)
      end
      table.insert(rows, line(""))
    end

    table.insert(rows, line("Update-Historie", "section"))
    if #updates == 0 then
      table.insert(rows, line("Noch keine lokalen Updates aufgezeichnet."))
    else
      for index = #updates, 1, -1 do
        local entry = updates[index]
        local title = tostring(entry.installed_at or "unbekannt")
          .. "  "
          .. tostring(entry.from_version or "?")
          .. " -> "
          .. tostring(entry.to_version or "?")
        table.insert(rows, line(title, "release"))
        table.insert(rows, line("Quelle: " .. tostring(entry.source or "local")))
        table.insert(rows, line("Dateien: +" .. tostring(entry.added_count or 0)
          .. " ~" .. tostring(entry.changed_count or 0)
          .. " -" .. tostring(entry.removed_count or 0)))
        if entry.note and entry.note ~= "" then
          table.insert(rows, line("Notiz: " .. tostring(entry.note)))
        end
      end
    end
    return rows
  end

  function self:max_scroll(rect)
    return math.max(0, #self:rows() - math.max(1, (rect and rect.h or 10) - 1))
  end

  function self:scroll_by(delta, rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), self.scroll + (tonumber(delta) or 0)))
    return true
  end

  function self:paint_line(rect, index, y, text, fg, theme)
    local padded = string.sub(tostring(text or ""), 1, rect.w)
    padded = padded .. string.rep(" ", math.max(0, rect.w - #padded))
    term.setBackgroundColor(theme.window)
    term.setTextColor(fg)
    term.setCursorPos(rect.x, y)
    term.write(padded)
    self.last_lines[index] = tostring(fg) .. "|" .. padded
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
    self.scroll = math.max(0, math.min(math.max(0, #rows - visible), self.scroll))

    for index = 1, visible do
      local row = rows[self.scroll + index]
      local fg = theme.text
      local text = ""
      if row then
        text = row.text
        if row.kind == "title" or row.kind == "section" then
          fg = theme.accent
        elseif row.kind == "release" then
          fg = colors.cyan
        end
      end
      self:paint_line(rect, index, rect.y + index - 1, text, fg, theme)
    end

    local footer = self.message
    if #rows > visible then
      footer = tostring(self.scroll + 1) .. "-" .. tostring(math.min(#rows, self.scroll + visible)) .. "/" .. tostring(#rows)
        .. "  " .. self.message
    end
    self:paint_line(rect, rect.h, rect.y + rect.h - 1, footer, theme.muted, theme)
  end

  function self:handle_event(event, rect)
    if event[1] == "key" then
      if event[2] == keys.down then
        return self:scroll_by(1, rect)
      elseif event[2] == keys.up then
        return self:scroll_by(-1, rect)
      elseif event[2] == keys.pageDown then
        return self:scroll_by(math.max(1, (rect and rect.h or 10) - 2), rect)
      elseif event[2] == keys.pageUp then
        return self:scroll_by(-math.max(1, (rect and rect.h or 10) - 2), rect)
      elseif event[2] == keys.home then
        self.scroll = 0
        return true
      elseif event[2] == keys["end"] then
        self.scroll = self:max_scroll(rect)
        return true
      elseif event[2] == keys.enter then
        api.acknowledgeWhatsNew()
        self.message = "Was-ist-neu-Status bestaetigt."
        return true
      end
    elseif event[1] == "mouse_scroll" then
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" then
      local y = event[4] or rect.y
      if y >= rect.y + math.floor(rect.h / 2) then
        return self:scroll_by(3, rect)
      end
      return self:scroll_by(-3, rect)
    end
    return false
  end

  return self
end

return changelog_app
