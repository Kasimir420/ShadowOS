local shadownet_messages = {}

local folders = {
  { id = "inbox", label = "Posteingang" },
  { id = "sent", label = "Gesendet" },
  { id = "drafts", label = "Entwuerfe" },
  { id = "archive", label = "Archiv" },
}

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

local function lower(text)
  return string.lower(tostring(text or ""))
end

local function now()
  local ok, value = pcall(os.epoch, "utc")
  if ok and value then
    return value
  end
  return math.floor(os.clock() * 1000)
end

local function pad(text, width)
  text = tostring(text or "")
  if #text > width then
    return string.sub(text, 1, math.max(0, width - 1)) .. ">"
  end
  return text .. string.rep(" ", math.max(0, width - #text))
end

local function status_label(status)
  if status == "draft" then
    return "Entwurf"
  elseif status == "unread" then
    return "Ungelesen"
  elseif status == "archived" then
    return "Archiviert"
  end
  return "Gelesen"
end

local function folder_for(message, local_sender)
  if message.status == "draft" or message.folder == "drafts" then
    return "drafts"
  elseif message.status == "archived" or message.folder == "archive" then
    return "archive"
  elseif message.folder == "sent" or (trim(message.sender) ~= "" and trim(message.sender) == trim(local_sender)) then
    return "sent"
  end
  return "inbox"
end

local function contact_recipient(contact)
  if not contact then
    return ""
  end
  if trim(contact.shadownet_id) ~= "" then
    return trim(contact.shadownet_id)
  elseif trim(contact.shadownet_name) ~= "" then
    return trim(contact.shadownet_name)
  end
  return trim(contact.id)
end

local function contact_label(contact)
  if not contact then
    return "Unbekannt"
  end
  local parts = { tostring(contact.name or contact.id or "?") }
  local sn = contact_recipient(contact)
  if sn ~= "" then
    table.insert(parts, "[" .. sn .. "]")
  end
  if trim(contact.shadownet_name) ~= "" then
    table.insert(parts, "(" .. trim(contact.shadownet_name) .. ")")
  end
  return table.concat(parts, " ")
end

local function line(text, kind)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
  }
end

local function wrap_text(text, width)
  local rows = {}
  width = math.max(8, tonumber(width) or 20)
  for raw in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    if raw == "" then
      table.insert(rows, "")
    else
      local current = raw
      while #current > width do
        table.insert(rows, string.sub(current, 1, width))
        current = string.sub(current, width + 1)
      end
      table.insert(rows, current)
    end
  end
  if #rows == 0 then
    table.insert(rows, "")
  end
  return rows
end

function shadownet_messages.create(api)
  local self = {
    folder = "inbox",
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    contact_selected = 1,
    contact_scroll = 0,
    query = "",
    contact_query = "",
    current_id = nil,
    confirm_delete = nil,
    compose = nil,
    message = "N Neu  Enter Lesen  A Archiv  D Loeschen  Tab Ordner",
    skip_window_clear = true,
  }

  local function theme()
    return api.getTheme()
  end

  function self:local_sender()
    local hostname = api.getSetting and trim(api.getSetting("hostname")) or ""
    local username = api.getSetting and trim(api.getSetting("username")) or ""
    if hostname ~= "" then
      return hostname
    elseif username ~= "" then
      return username
    end
    return "local"
  end

  function self:shadow_time()
    local date = api.getMinecraftDate and api.getMinecraftDate() or nil
    local date_text = date and date.text or "Tag 0"
    local time_text = "00:00"
    if textutils and textutils.formatTime and os.time then
      local ok, value = pcall(function()
        return textutils.formatTime(os.time(), true)
      end)
      if ok and value then
        time_text = tostring(value)
      end
    end
    return tostring(date_text) .. " " .. tostring(time_text)
  end

  function self:contacts()
    if self.contact_query ~= "" and api.searchContacts then
      return api.searchContacts(self.contact_query)
    end
    return api.listContacts and api.listContacts() or {}
  end

  function self:contact_lookup()
    local lookup = {}
    for _, contact in ipairs(api.listContacts and api.listContacts() or {}) do
      local label = contact_label(contact)
      lookup[tostring(contact.id or "")] = label
      if trim(contact.shadownet_id) ~= "" then
        lookup[trim(contact.shadownet_id)] = label
      end
      if trim(contact.shadownet_name) ~= "" then
        lookup[trim(contact.shadownet_name)] = label
      end
    end
    return lookup
  end

  function self:display_name(value, lookup)
    value = trim(value)
    if value == "" then
      return "-"
    end
    return lookup[value] or value
  end

  function self:messages()
    local lookup = self:contact_lookup()
    local query = lower(trim(self.query))
    local local_sender = self:local_sender()
    local result = {}
    for _, message in ipairs(api.listShadowNetMessages and api.listShadowNetMessages() or {}) do
      local folder = folder_for(message, local_sender)
      local matches_folder = folder == self.folder
      local haystack = lower(table.concat({
        tostring(message.sender or ""),
        tostring(message.recipient or ""),
        self:display_name(message.sender, lookup),
        self:display_name(message.recipient, lookup),
        tostring(message.subject or ""),
        tostring(message.text or ""),
      }, " "))
      if matches_folder and (query == "" or string.find(haystack, query, 1, true)) then
        table.insert(result, message)
      end
    end
    table.sort(result, function(a, b)
      local at = tonumber(a.timestamp) or 0
      local bt = tonumber(b.timestamp) or 0
      if at == bt then
        return tostring(a.id or "") > tostring(b.id or "")
      end
      return at > bt
    end)
    return result
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 6)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:messages() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:messages()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
    local visible = self:visible_rows(rect)
    if count > 0 then
      if self.selected < self.scroll + 1 then
        self.scroll = self.selected - 1
      elseif self.selected > self.scroll + visible then
        self.scroll = self.selected - visible
      end
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), tonumber(self.scroll) or 0))
  end

  function self:scroll_by(delta, rect)
    local visible = self:visible_rows(rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (tonumber(self.scroll) or 0) + (tonumber(delta) or 0)))
    local messages = self:messages()
    if #messages > 0 then
      local first = self.scroll + 1
      local last = math.min(#messages, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:selected_message()
    self:clamp()
    return self:messages()[self.selected]
  end

  function self:switch_folder(id)
    for _, folder in ipairs(folders) do
      if folder.id == id then
        self.folder = id
        self.mode = "list"
        self.selected = 1
        self.scroll = 0
        self.detail_scroll = 0
        self.current_id = nil
        self.confirm_delete = nil
        self.message = folder.label
        return true
      end
    end
    return false
  end

  function self:next_folder()
    for index, folder in ipairs(folders) do
      if folder.id == self.folder then
        local next_folder = folders[(index % #folders) + 1]
        return self:switch_folder(next_folder.id)
      end
    end
    return self:switch_folder("inbox")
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

  function self:render_tabs(rect, colorset)
    local text = {}
    for index, folder in ipairs(folders) do
      local label = tostring(index) .. " " .. folder.label
      if folder.id == self.folder then
        label = "[" .. label .. "]"
      end
      table.insert(text, label)
    end
    self:paint_line(rect, rect.y + 1, table.concat(text, "  "), colorset.accent, colorset.window)
  end

  function self:row_text(message, selected, lookup)
    local marker = selected and ">" or " "
    local person = self.folder == "sent" and self:display_name(message.recipient, lookup) or self:display_name(message.sender, lookup)
    local subject = trim(message.subject)
    if subject == "" then
      subject = "(ohne Betreff)"
    end
    return marker .. " " .. status_label(message.status) .. " | " .. person .. " | " .. subject
  end

  function self:render_list(rect, colorset)
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local messages = self:messages()
    local lookup = self:contact_lookup()
    self:paint_line(rect, rect.y, "ShadowNet Messages", colorset.accent, colorset.window)
    self:render_tabs(rect, colorset)
    self:paint_line(rect, rect.y + 2, "Suche: " .. (self.query ~= "" and self.query or "-"), colorset.muted, colorset.window)

    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#messages, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local message = messages[index]
      local y = rect.y + 2 + row
      if message then
        local color = index == self.selected and colorset.accent or colorset.text
        if message.status == "unread" then
          color = index == self.selected and colorset.accent or colors.yellow
        elseif message.status == "draft" then
          color = index == self.selected and colorset.accent or colors.lightBlue
        elseif message.status == "archived" then
          color = colorset.muted
        end
        self:paint_line(rect, y, self:row_text(message, index == self.selected, lookup), color, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end

    if #messages == 0 then
      self:paint_line(rect, rect.y + 3, "(keine Nachrichten)", colorset.muted, colorset.window)
    elseif first > 1 or last < #messages then
      self:paint_line(rect, rect.y, "ShadowNet Messages  " .. tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#messages), colorset.accent, colorset.window)
    end

    self:paint_line(rect, rect.y + rect.h - 2, "N Neu  S Suche  Enter Lesen  A Archiv  D Loeschen  Tab Ordner", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:detail_rows(message, rect)
    local lookup = self:contact_lookup()
    if not message then
      return { line("Keine Nachricht ausgewaehlt.", "muted") }
    end
    local rows = {
      line(trim(message.subject) ~= "" and message.subject or "(ohne Betreff)", "title"),
      line("Von: " .. self:display_name(message.sender, lookup)),
      line("An: " .. self:display_name(message.recipient, lookup)),
      line("Zeit: " .. tostring(message.shadow_time or message.timestamp or "-")),
      line("Status: " .. status_label(message.status)),
      line(""),
      line("Nachricht", "section"),
    }
    for _, item in ipairs(wrap_text(message.text or "", math.max(8, (rect and rect.w or 40)))) do
      table.insert(rows, line(item))
    end
    return rows
  end

  function self:render_detail(rect, colorset)
    self:clear_rect(rect, colorset)
    local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
    local rows = self:detail_rows(message, rect)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), self.detail_scroll or 0))
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = colorset.text
      if item and (item.kind == "title" or item.kind == "section") then
        color = colorset.accent
      elseif item and item.kind == "muted" then
        color = colorset.muted
      end
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, colorset.window)
    end
    local footer = "B Zurueck  A Archiv  D Loeschen"
    if message and (message.status == "draft" or message.folder == "drafts") then
      footer = "B Zurueck  E Bearbeiten  S Senden  D Loeschen"
    end
    self:paint_line(rect, rect.y + rect.h - 2, footer, colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:contact_visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:contact_max_scroll(rect)
    return math.max(0, #self:contacts() - self:contact_visible_rows(rect))
  end

  function self:contact_scroll_by(delta, rect)
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), (self.contact_scroll or 0) + (tonumber(delta) or 0)))
    local contacts = self:contacts()
    if #contacts > 0 then
      local first = self.contact_scroll + 1
      local last = math.min(#contacts, self.contact_scroll + visible)
      self.contact_selected = math.max(first, math.min(last, self.contact_selected))
    else
      self.contact_selected = 1
    end
    return true
  end

  function self:render_pick(rect, colorset)
    self:clear_rect(rect, colorset)
    local contacts = self:contacts()
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), self.contact_scroll or 0))
    if self.contact_selected < 1 then
      self.contact_selected = 1
    elseif self.contact_selected > math.max(1, #contacts) then
      self.contact_selected = math.max(1, #contacts)
    end
    self:paint_line(rect, rect.y, "Empfaenger aus Kontakte waehlen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.contact_query ~= "" and self.contact_query or "-"), colorset.muted, colorset.window)
    local first = self.contact_scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local contact = contacts[index]
      local y = rect.y + 1 + row
      if contact then
        local marker = index == self.contact_selected and ">" or " "
        self:paint_line(rect, y, marker .. " " .. contact_label(contact), index == self.contact_selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #contacts == 0 then
      self:paint_line(rect, rect.y + 2, "Keine Kontakte vorhanden. M fuer manuelle ID.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  M Manuell  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_compose_action(rect, colorset)
    self:clear_rect(rect, colorset)
    local compose = self.compose or {}
    local rows = {
      line("Nachricht vorbereiten", "title"),
      line("An: " .. tostring(compose.recipient_label or compose.recipient or "-")),
      line("Betreff: " .. tostring(compose.subject or "")),
      line(""),
      line("Text", "section"),
    }
    for _, item in ipairs(wrap_text(compose.text or "", rect.w)) do
      table.insert(rows, line(item))
    end
    for row = 1, math.min(#rows, rect.h - 2) do
      local item = rows[row]
      local color = colorset.text
      if item.kind == "title" or item.kind == "section" then
        color = colorset.accent
      end
      self:paint_line(rect, rect.y + row - 1, item.text, color, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "S Senden  D Entwurf speichern  E Bearbeiten  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render(rect)
    local colorset = theme()
    if self.mode == "detail" then
      self:render_detail(rect, colorset)
    elseif self.mode == "pick" then
      self:render_pick(rect, colorset)
    elseif self.mode == "compose_action" then
      self:render_compose_action(rect, colorset)
    else
      self:render_list(rect, colorset)
    end
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Nachrichten suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:prompt_contact_search()
    local ok, value = api.openKeyboard("Kontakte suchen", self.contact_query)
    if ok then
      self.contact_query = trim(value or "")
      self.contact_selected = 1
      self.contact_scroll = 0
      self.message = self.contact_query ~= "" and ("Kontaktsuche: " .. self.contact_query) or "Kontaktsuche geloescht."
    end
    return true
  end

  function self:begin_compose(existing)
    self.compose = {
      id = existing and existing.id or nil,
      subject = existing and existing.subject or "",
      text = existing and existing.text or "",
      recipient = existing and existing.recipient or "",
      recipient_label = existing and existing.recipient or "",
    }
    self.contact_query = ""
    self.contact_selected = 1
    self.contact_scroll = 0
    self.mode = "pick"
    self.message = "Empfaenger auswaehlen."
    return true
  end

  function self:select_manual_recipient()
    local ok, value = api.openKeyboard("ShadowNet-ID oder Name", self.compose and self.compose.recipient or "")
    if not ok then
      self.message = "Empfaenger-Auswahl abgebrochen."
      return true
    end
    value = trim(value)
    if value == "" then
      self.message = "Empfaenger fehlt."
      return true
    end
    self.compose.recipient = value
    self.compose.recipient_label = value
    return self:prompt_subject_text()
  end

  function self:select_contact()
    local contact = self:contacts()[self.contact_selected]
    if not contact then
      return self:select_manual_recipient()
    end
    self.compose.recipient = contact_recipient(contact)
    self.compose.recipient_label = contact_label(contact)
    if self.compose.recipient == "" then
      self.compose.recipient = tostring(contact.id or "")
    end
    return self:prompt_subject_text()
  end

  function self:prompt_subject_text()
    local ok_subject, subject = api.openKeyboard("Betreff", self.compose.subject or "")
    if not ok_subject then
      self.message = "Nachricht abgebrochen."
      self.mode = "list"
      return true
    end
    local ok_text, text = api.openKeyboard("Nachricht", self.compose.text or "")
    if not ok_text then
      self.message = "Nachricht abgebrochen."
      self.mode = "list"
      return true
    end
    self.compose.subject = trim(subject or "")
    self.compose.text = tostring(text or "")
    self.mode = "compose_action"
    self.message = "S senden oder D als Entwurf speichern."
    return true
  end

  function self:save_compose(as_draft)
    local compose = self.compose or {}
    if trim(compose.recipient) == "" then
      self.message = "Empfaenger fehlt."
      return true
    end
    local payload = {
      id = compose.id,
      sender = self:local_sender(),
      local_sender = self:local_sender(),
      recipient = compose.recipient,
      subject = compose.subject or "",
      text = compose.text or "",
      timestamp = now(),
      shadow_time = self:shadow_time(),
      status = as_draft and "draft" or "read",
      folder = as_draft and "drafts" or "sent",
    }
    local saved, err = api.saveShadowNetMessage(payload)
    if saved then
      self.mode = "detail"
      self.current_id = saved.id
      self.detail_scroll = 0
      self.compose = nil
      self.folder = as_draft and "drafts" or "sent"
      self.message = as_draft and "Entwurf gespeichert." or "Nachricht lokal gesendet."
      api.notify(self.message)
    else
      self.message = tostring(err or "Nachricht konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:open_selected()
    local message = self:selected_message()
    if not message then
      self.message = "Keine Nachricht ausgewaehlt."
      return true
    end
    self.current_id = message.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.confirm_delete = nil
    if message.status == "unread" then
      message.status = "read"
      api.saveShadowNetMessage(message)
    end
    self.message = "Nachricht geoeffnet."
    return true
  end

  function self:archive_current()
    local message = self.mode == "detail" and api.getShadowNetMessage(self.current_id or "") or self:selected_message()
    if not message then
      self.message = "Keine Nachricht ausgewaehlt."
      return true
    end
    if message.status == "draft" then
      self.message = "Entwuerfe koennen nicht archiviert werden."
      return true
    end
    message.status = "archived"
    message.folder = "archive"
    local saved, err = api.saveShadowNetMessage(message)
    if saved then
      self.folder = "archive"
      self.current_id = saved.id
      self.mode = "detail"
      self.message = "Nachricht archiviert."
    else
      self.message = tostring(err or "Archivieren fehlgeschlagen.")
    end
    return true
  end

  function self:delete_current()
    local message = self.mode == "detail" and api.getShadowNetMessage(self.current_id or "") or self:selected_message()
    if not message then
      self.message = "Keine Nachricht ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= message.id then
      self.confirm_delete = message.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    local ok, err = api.deleteShadowNetMessage(message.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Nachricht geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Loeschen fehlgeschlagen.")
    end
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil, rect)
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (self.detail_scroll or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:messages()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.pageUp then
      self.confirm_delete = nil
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      self.confirm_delete = nil
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      self.confirm_delete = nil
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      self.confirm_delete = nil
      return true
    elseif key == keys.tab then
      return self:next_folder()
    elseif key == keys.one or key == keys.numPad1 then
      return self:switch_folder("inbox")
    elseif key == keys.two or key == keys.numPad2 then
      return self:switch_folder("sent")
    elseif key == keys.three or key == keys.numPad3 then
      return self:switch_folder("drafts")
    elseif key == keys.four or key == keys.numPad4 then
      return self:switch_folder("archive")
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      return self:begin_compose()
    elseif key == keys.s then
      return self:prompt_search()
    elseif key == keys.a then
      return self:archive_current()
    elseif key == keys.d then
      return self:delete_current()
    elseif key == keys.backspace then
      self.query = string.sub(self.query, 1, -2)
      self.selected = 1
      self.scroll = 0
      return true
    end
    return false
  end

  function self:handle_detail_key(key, rect)
    if key == keys.up then
      return self:detail_scroll_by(-1, rect)
    elseif key == keys.down then
      return self:detail_scroll_by(1, rect)
    elseif key == keys.pageUp then
      return self:detail_scroll_by(-math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.pageDown then
      return self:detail_scroll_by(math.max(1, (rect and rect.h or 10) - 3), rect)
    elseif key == keys.b or key == keys.left then
      self.mode = "list"
      self.message = "Zurueck zur Liste."
      return true
    elseif key == keys.a then
      return self:archive_current()
    elseif key == keys.d then
      return self:delete_current()
    elseif key == keys.e then
      local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
      if message and (message.status == "draft" or message.folder == "drafts") then
        return self:begin_compose(message)
      end
      self.message = "Nur Entwuerfe koennen bearbeitet werden."
      return true
    elseif key == keys.s then
      local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
      if message and (message.status == "draft" or message.folder == "drafts") then
        self.compose = {
          id = message.id,
          recipient = message.recipient,
          recipient_label = message.recipient,
          subject = message.subject,
          text = message.text,
        }
        return self:save_compose(false)
      end
    end
    return false
  end

  function self:handle_pick_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.contact_selected = math.max(1, self.contact_selected - 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.down then
      self.contact_selected = math.min(math.max(1, count), self.contact_selected + 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:contact_scroll_by(-math.max(1, self:contact_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:contact_scroll_by(math.max(1, self:contact_visible_rows(rect) - 1), rect)
    elseif key == keys.enter then
      return self:select_contact()
    elseif key == keys.s then
      return self:prompt_contact_search()
    elseif key == keys.m then
      return self:select_manual_recipient()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    end
    return false
  end

  function self:handle_compose_action_key(key)
    if key == keys.s then
      return self:save_compose(false)
    elseif key == keys.d then
      return self:save_compose(true)
    elseif key == keys.e then
      return self:prompt_subject_text()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    end
    return false
  end

  function self:click_tabs(x, rect)
    local rel = x - rect.x + 1
    local width = math.max(1, math.floor(rect.w / #folders))
    local index = math.max(1, math.min(#folders, math.floor((rel - 1) / width) + 1))
    return self:switch_folder(folders[index].id)
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.mode == "detail" then
      if rel <= 10 then
        self.mode = "list"
        self.message = "Zurueck zur Liste."
        return true
      elseif rel <= 23 then
        local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
        if message and (message.status == "draft" or message.folder == "drafts") then
          return self:begin_compose(message)
        end
        return self:archive_current()
      elseif rel <= 34 then
        local message = api.getShadowNetMessage and api.getShadowNetMessage(self.current_id or "") or nil
        if message and (message.status == "draft" or message.folder == "drafts") then
          self.compose = {
            id = message.id,
            recipient = message.recipient,
            recipient_label = message.recipient,
            subject = message.subject,
            text = message.text,
          }
          return self:save_compose(false)
        end
      end
      return self:delete_current()
    elseif self.mode == "pick" then
      if rel <= 16 then
        return self:select_contact()
      elseif rel <= 26 then
        return self:prompt_contact_search()
      elseif rel <= 38 then
        return self:select_manual_recipient()
      end
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    elseif self.mode == "compose_action" then
      if rel <= 10 then
        return self:save_compose(false)
      elseif rel <= 30 then
        return self:save_compose(true)
      elseif rel <= 44 then
        return self:prompt_subject_text()
      end
      self.mode = "list"
      self.compose = nil
      self.message = "Nachricht abgebrochen."
      return true
    end

    if rel <= 8 then
      return self:begin_compose()
    elseif rel <= 18 then
      return self:prompt_search()
    elseif rel <= 32 then
      return self:open_selected()
    elseif rel <= 43 then
      return self:archive_current()
    end
    return self:delete_current()
  end

  function self:handle_event(event, rect)
    if event[1] == "char" and self.mode == "list" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      if self.mode == "detail" then
        return self:handle_detail_key(event[2], rect)
      elseif self.mode == "pick" then
        return self:handle_pick_key(event[2], rect)
      elseif self.mode == "compose_action" then
        return self:handle_compose_action_key(event[2])
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick" then
        return self:contact_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y == rect.y + 1 and self.mode == "list" then
        return self:click_tabs(x, rect)
      end
      if y == rect.y + 2 and self.mode == "list" then
        return self:prompt_search()
      end
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if x >= rect.x + rect.w - 2 then
        if self.mode == "detail" then
          return self:detail_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        elseif self.mode == "pick" then
          return self:contact_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        end
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      end
      if self.mode == "detail" then
        return self:detail_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      elseif self.mode == "pick" then
        local row = y - rect.y - 1
        if row >= 1 and row <= self:contact_visible_rows(rect) then
          local index = self.contact_scroll + row
          if self:contacts()[index] then
            self.contact_selected = index
            return self:select_contact()
          end
        end
        return true
      elseif self.mode == "compose_action" then
        return true
      end
      local row = y - rect.y - 2
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:messages()[index] then
          self.selected = index
          return self:open_selected()
        end
      end
      return true
    end
    return false
  end

  return self
end

return shadownet_messages
