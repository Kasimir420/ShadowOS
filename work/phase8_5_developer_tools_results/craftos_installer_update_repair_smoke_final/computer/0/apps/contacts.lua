local contacts_app = {}

local edit_fields = {
  { key = "name", label = "Name", required = true },
  { key = "nickname", label = "Spitzname" },
  { key = "description", label = "Kurzbeschreibung" },
  { key = "notes", label = "Notizen" },
  { key = "location", label = "Standort" },
  { key = "faction", label = "Fraktion" },
  { key = "company", label = "Firma" },
  { key = "phone", label = "Telefon" },
  { key = "email", label = "E-Mail" },
  { key = "shadownet_id", label = "ShadowNet-ID" },
  { key = "shadownet_name", label = "ShadowNet-Name" },
  { key = "tags", label = "Tags" },
}

local function join_tags(tags)
  if type(tags) ~= "table" then
    return tostring(tags or "")
  end
  return table.concat(tags, ", ")
end

local function split_tags(text)
  local result = {}
  local seen = {}
  for tag in string.gmatch(tostring(text or ""), "([^,;]+)") do
    tag = string.gsub(tag, "^%s+", "")
    tag = string.gsub(tag, "%s+$", "")
    if tag ~= "" then
      local key = string.lower(tag)
      if not seen[key] then
        table.insert(result, tag)
        seen[key] = true
      end
    end
  end
  table.sort(result, function(a, b)
    return string.lower(a) < string.lower(b)
  end)
  return result
end

local function line(text, kind)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
  }
end

local function trim(text)
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

function contacts_app.create(api)
  local self = {
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    query = "",
    current_id = nil,
    confirm_delete = nil,
    message = "N Neu  S Suche  Enter Details  E Edit  D Loeschen",
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  function self:contacts()
    if self.query ~= "" and api.searchContacts then
      return api.searchContacts(self.query)
    end
    return api.listContacts()
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 4)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:contacts() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:contacts()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), self.scroll or 0))
    local visible = self:visible_rows(rect)
    if self.selected < self.scroll + 1 then
      self.scroll = self.selected - 1
    elseif self.selected > self.scroll + visible then
      self.scroll = self.selected - visible
    end
    self.scroll = math.max(0, math.min(self:max_scroll(rect), self.scroll or 0))
  end

  function self:scroll_by(delta, rect)
    self.scroll = math.max(0, math.min(self:max_scroll(rect), (self.scroll or 0) + (tonumber(delta) or 0)))
    local contacts = self:contacts()
    local visible = self:visible_rows(rect)
    if #contacts > 0 then
      local first = self.scroll + 1
      local last = math.min(#contacts, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:selected_contact()
    self:clamp()
    return self:contacts()[self.selected]
  end

  function self:detail_rows(contact)
    if not contact then
      return { line("Kein Kontakt ausgewaehlt.", "muted") }
    end
    local rows = {
      line("Kontakt: " .. tostring(contact.name or contact.id), "title"),
      line("ID: " .. tostring(contact.id or "")),
      line("Name: " .. tostring(contact.name or "")),
      line("Spitzname: " .. tostring(contact.nickname or "")),
      line("Beschreibung: " .. tostring(contact.description or "")),
      line("Standort: " .. tostring(contact.location or "")),
      line("Fraktion: " .. tostring(contact.faction or "")),
      line("Firma: " .. tostring(contact.company or "")),
      line("Telefon: " .. tostring(contact.phone or "")),
      line("E-Mail: " .. tostring(contact.email or "")),
      line("ShadowNet-ID: " .. tostring(contact.shadownet_id or "")),
      line("ShadowNet-Name: " .. tostring(contact.shadownet_name or "")),
      line("Hostname: " .. tostring(contact.hostname or "")),
      line("Status: " .. tostring(contact.status or "")),
      line("Tags: " .. join_tags(contact.tags)),
      line(""),
      line("Notizen", "section"),
    }
    local notes = tostring(contact.notes or "")
    if notes == "" then
      table.insert(rows, line("(keine Notizen)", "muted"))
    else
      for note_line in string.gmatch(notes .. "\n", "([^\n]*)\n") do
        table.insert(rows, line(note_line))
      end
    end
    return rows
  end

  function self:paint_line(rect, y, text, color, theme)
    local value = string.sub(tostring(text or ""), 1, rect.w)
    value = value .. string.rep(" ", math.max(0, rect.w - #value))
    term.setCursorPos(rect.x, y)
    term.setBackgroundColor(theme.window)
    term.setTextColor(color)
    term.write(value)
  end

  function self:render_list(rect, theme)
    local contacts = self:contacts()
    self:clamp(rect)
    self:paint_line(rect, rect.y, t("app.contacts.name", "Kontakte"), theme.accent, theme)
    local search = "Suche: " .. (self.query ~= "" and self.query or "-")
    self:paint_line(rect, rect.y + 1, search, theme.muted, theme)

    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local contact = contacts[index]
      local y = rect.y + row + 1
      if contact then
        local marker = index == self.selected and ">" or " "
        local nick = contact.nickname ~= "" and " (" .. tostring(contact.nickname) .. ")" or ""
        local description = contact.description ~= "" and " - " .. tostring(contact.description) or ""
        local text = marker .. " " .. tostring(contact.name or contact.id) .. nick .. description
        self:paint_line(rect, y, text, index == self.selected and theme.accent or theme.text, theme)
      else
        self:paint_line(rect, y, "", theme.text, theme)
      end
    end

    if #contacts == 0 then
      self:paint_line(rect, rect.y + 2, "(keine Kontakte)", theme.muted, theme)
    end
    local footer = "N Neu  S Suche  Enter Details  E Edit  D Loeschen"
    if #contacts > visible then
      footer = tostring(first) .. "-" .. tostring(math.min(#contacts, first + visible - 1)) .. "/" .. tostring(#contacts) .. "  " .. footer
    end
    self:paint_line(rect, rect.y + rect.h - 2, footer, theme.muted, theme)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, theme.muted, theme)
  end

  function self:render_detail(rect, theme)
    local contact = api.getContact(self.current_id or "")
    local rows = self:detail_rows(contact)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), self.detail_scroll or 0))
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = theme.text
      if item and item.kind == "title" then
        color = theme.accent
      elseif item and (item.kind == "section" or item.kind == "muted") then
        color = theme.muted
      end
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, theme)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "B Zurueck  E Bearbeiten  D Loeschen", theme.muted, theme)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, theme.muted, theme)
  end

  function self:render(rect)
    local theme = api.getTheme()
    if self.mode == "detail" then
      self:render_detail(rect, theme)
    else
      self:render_list(rect, theme)
    end
  end

  function self:prompt_contact(existing)
    local payload = {}
    existing = existing or {}
    for _, field in ipairs(edit_fields) do
      local initial = field.key == "tags" and join_tags(existing.tags) or tostring(existing[field.key] or "")
      local ok, value = api.openKeyboard(field.label, initial)
      if not ok then
        self.message = "Bearbeitung abgebrochen."
        return nil
      end
      value = trim(value or "")
      if field.required and value == "" then
        self.message = field.label .. " fehlt."
        return nil
      end
      if field.key == "tags" then
        payload.tags = split_tags(value)
      else
        payload[field.key] = value
      end
    end
    return payload
  end

  function self:create_contact()
    local payload = self:prompt_contact({})
    if not payload then
      return true
    end
    local contact, err = api.createContact(payload)
    if contact then
      self.query = ""
      self.current_id = contact.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Kontakt erstellt."
      api.notify("Kontakt erstellt: " .. tostring(contact.name))
    else
      self.message = tostring(err or "Kontakt konnte nicht erstellt werden.")
    end
    return true
  end

  function self:edit_contact()
    local contact = self.mode == "detail" and api.getContact(self.current_id or "") or self:selected_contact()
    if not contact then
      self.message = "Kein Kontakt ausgewaehlt."
      return true
    end
    local payload = self:prompt_contact(contact)
    if not payload then
      return true
    end
    local updated, err = api.updateContact(contact.id, payload)
    if updated then
      self.current_id = updated.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Kontakt gespeichert."
      api.notify("Kontakt gespeichert: " .. tostring(updated.name))
    else
      self.message = tostring(err or "Kontakt konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:delete_contact()
    local contact = self.mode == "detail" and api.getContact(self.current_id or "") or self:selected_contact()
    if not contact then
      self.message = "Kein Kontakt ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= contact.id then
      self.confirm_delete = contact.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    local ok, err = api.deleteContact(contact.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Kontakt geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Kontakt konnte nicht geloescht werden.")
    end
    return true
  end

  function self:open_search()
    local ok, value = api.openKeyboard("Kontakte suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.mode = "list"
      self.message = self.query ~= "" and ("Suche: " .. self.query) or "Suche geloescht."
    end
    return true
  end

  function self:open_selected()
    local contact = self:selected_contact()
    if not contact then
      self.message = "Kein Kontakt ausgewaehlt."
      return true
    end
    self.current_id = contact.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.confirm_delete = nil
    self.message = "Details geoeffnet."
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(api.getContact(self.current_id or ""))
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (self.detail_scroll or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.selected = math.max(1, self.selected - 1)
      self:clamp(rect)
      return true
    elseif key == keys.down then
      self.selected = math.min(math.max(1, count), self.selected + 1)
      self:clamp(rect)
      return true
    elseif key == keys.pageUp then
      return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
    elseif key == keys.home then
      self.selected = 1
      self.scroll = 0
      return true
    elseif key == keys["end"] then
      self.selected = math.max(1, count)
      self.scroll = self:max_scroll(rect)
      return true
    elseif key == keys.enter then
      return self:open_selected()
    elseif key == keys.n then
      return self:create_contact()
    elseif key == keys.e then
      return self:edit_contact()
    elseif key == keys.d then
      return self:delete_contact()
    elseif key == keys.s then
      return self:open_search()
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
      self.message = "Zurueck zur Kontaktliste."
      return true
    elseif key == keys.e then
      return self:edit_contact()
    elseif key == keys.d then
      return self:delete_contact()
    end
    return false
  end

  function self:handle_event(event, rect)
    if event[1] == "char" and self.mode == "list" then
      self.query = self.query .. event[2]
      self.selected = 1
      self.scroll = 0
      return true
    elseif event[1] == "key" then
      self.confirm_delete = event[2] == keys.d and self.confirm_delete or nil
      if self.mode == "detail" then
        return self:handle_detail_key(event[2], rect)
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if self.mode == "detail" then
        if y >= rect.y + rect.h - 2 then
          local rel = x - rect.x + 1
          if rel <= 12 then
            self.mode = "list"
            self.message = "Zurueck zur Kontaktliste."
            return true
          elseif rel <= 28 then
            return self:edit_contact()
          end
          return self:delete_contact()
        end
        if x >= rect.x + rect.w - 2 or y >= rect.y + math.floor(rect.h / 2) then
          return self:detail_scroll_by(3, rect)
        end
        return self:detail_scroll_by(-3, rect)
      end

      if y == rect.y + 1 then
        return self:open_search()
      end
      if y >= rect.y + rect.h - 2 then
        local rel = x - rect.x + 1
        if rel <= 10 then
          return self:create_contact()
        elseif rel <= 22 then
          return self:open_search()
        elseif rel <= 34 then
          return self:edit_contact()
        end
        return self:delete_contact()
      end
      if x >= rect.x + rect.w - 2 then
        if y >= rect.y + math.floor(rect.h / 2) then
          return self:scroll_by(math.max(1, self:visible_rows(rect) - 1), rect)
        end
        return self:scroll_by(-math.max(1, self:visible_rows(rect) - 1), rect)
      end
      local row = y - rect.y - 1
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:contacts()[index] then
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

return contacts_app
