local companies_app = {}

local edit_fields = {
  { key = "name", label = "Firmenname", required = true },
  { key = "short_description", label = "Kurzbeschreibung" },
  { key = "long_description", label = "Ausfuehrliche Beschreibung" },
  { key = "owner", label = "Eigentuemer (Kontakt, ID oder ShadowNet-ID)" },
  { key = "faction_id", label = "Fraktion (optional: Name oder ID)" },
  { key = "founded_at", label = "Gruendungsdatum" },
  { key = "status", label = "Status active/inactive" },
  { key = "tags", label = "Tags" },
}

local role_labels = {
  owner = "Eigentuemer",
  director = "Geschaeftsfuehrer",
  manager = "Manager",
  employee = "Mitarbeiter",
  guest = "Gast",
}

local role_aliases = {
  eigentuemer = "owner",
  owner = "owner",
  besitzer = "owner",
  geschaeftsfuehrer = "director",
  geschaeftsfuhrer = "director",
  director = "director",
  ceo = "director",
  manager = "manager",
  mitarbeiter = "employee",
  employee = "employee",
  staff = "employee",
  gast = "guest",
  guest = "guest",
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

local function normalize_status(value)
  value = lower(trim(value))
  if value == "inactive" or value == "inaktiv" then
    return "inactive"
  end
  return "active"
end

local function status_label(value)
  if normalize_status(value) == "inactive" then
    return "inaktiv"
  end
  return "aktiv"
end

local function normalize_role(value)
  value = lower(trim(value))
  if value == "" then
    return "employee"
  end
  return role_aliases[value] or value
end

local function role_label(value)
  value = normalize_role(value)
  return role_labels[value] or value
end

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
    tag = trim(tag)
    if tag ~= "" then
      local key = lower(tag)
      if not seen[key] then
        seen[key] = true
        table.insert(result, tag)
      end
    end
  end
  table.sort(result, function(a, b)
    return lower(a) < lower(b)
  end)
  return result
end

local function line(text, kind, member_index)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    member_index = member_index,
  }
end

local function wrap_text(text, width)
  local rows = {}
  width = math.max(8, tonumber(width) or 40)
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

local function contact_shadow_id(contact)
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
  local label = trim(contact.name)
  if label == "" then
    label = trim(contact.id)
  end
  local shadow_id = contact_shadow_id(contact)
  if shadow_id ~= "" then
    label = label .. " [" .. shadow_id .. "]"
  end
  if trim(contact.shadownet_name) ~= "" then
    label = label .. " (" .. trim(contact.shadownet_name) .. ")"
  end
  return label
end

function companies_app.create(api)
  local self = {
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    contact_selected = 1,
    contact_scroll = 0,
    query = "",
    contact_query = "",
    current_id = nil,
    selected_member = 1,
    confirm_delete = nil,
    pending_member_action = nil,
    message = "N Neu  S Suche  Enter Details  E Edit  D Loeschen",
    skip_window_clear = true,
    detail_visible = {},
  }

  local function theme()
    return api.getTheme()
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

  function self:all_contacts()
    return api.listContacts and api.listContacts() or {}
  end

  function self:resolve_contact(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, contact in ipairs(self:all_contacts()) do
      local candidates = {
        contact.id,
        contact.name,
        contact.nickname,
        contact.shadownet_id,
        contact.shadownet_name,
      }
      for _, candidate in ipairs(candidates) do
        if lower(trim(candidate)) == needle then
          return contact
        end
      end
    end
    return nil
  end

  function self:contact_for_member(member)
    if type(member) ~= "table" then
      return self:resolve_contact(member)
    end
    return self:resolve_contact(member.contact_id or member.id or "")
  end

  function self:owner_label(company)
    local owner = trim(company and company.owner or "")
    if owner == "" then
      return "-"
    end
    local contact = self:resolve_contact(owner)
    return contact and contact_label(contact) or owner
  end

  function self:member_label(member)
    local contact = self:contact_for_member(member)
    local label = contact and contact_label(contact) or trim(member and member.contact_id or member)
    if label == "" then
      label = "Unbekannt"
    end
    return label
  end

  function self:resolve_faction(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, faction in ipairs(api.listShadowNetFactions and api.listShadowNetFactions() or {}) do
      if lower(trim(faction.id)) == needle or lower(trim(faction.name)) == needle then
        return faction
      end
    end
    return nil
  end

  function self:faction_label(company)
    local faction_id = trim(company and company.faction_id or "")
    if faction_id == "" then
      return "-"
    end
    local faction = self:resolve_faction(faction_id)
    return faction and tostring(faction.name or faction.id) or faction_id
  end

  function self:company_matches(company, query)
    query = lower(trim(query))
    if query == "" then
      return true
    end
    local parts = {
      company.id,
      company.name,
      company.short_description,
      company.long_description,
      company.description,
      self:owner_label(company),
      self:faction_label(company),
      join_tags(company.tags),
    }
    for _, member in ipairs(company.members or {}) do
      table.insert(parts, self:member_label(member))
      table.insert(parts, member.contact_id)
      table.insert(parts, member.role)
    end
    local haystack = lower(table.concat(parts, " "))
    return string.find(haystack, query, 1, true) ~= nil
  end

  function self:companies()
    local result = {}
    for _, company in ipairs(api.listShadowNetCompanies and api.listShadowNetCompanies() or {}) do
      if self:company_matches(company, self.query) then
        table.insert(result, company)
      end
    end
    table.sort(result, function(a, b)
      local left = lower(a.name or a.id)
      local right = lower(b.name or b.id)
      if left == right then
        return tostring(a.id or "") < tostring(b.id or "")
      end
      return left < right
    end)
    return result
  end

  function self:selected_company()
    self:clamp()
    return self:companies()[self.selected]
  end

  function self:current_company()
    return api.getShadowNetCompany and api.getShadowNetCompany(self.current_id or "") or nil
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:companies() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:companies()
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
    local companies = self:companies()
    if #companies > 0 then
      local first = self.scroll + 1
      local last = math.min(#companies, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:contact_visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:contact_max_scroll(rect)
    return math.max(0, #self:contacts() - self:contact_visible_rows(rect))
  end

  function self:contact_scroll_by(delta, rect)
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), (tonumber(self.contact_scroll) or 0) + (tonumber(delta) or 0)))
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

  function self:row_text(company, selected)
    local marker = selected and ">" or " "
    local name = trim(company.name) ~= "" and company.name or company.id
    return marker .. " " .. name .. " | " .. self:owner_label(company) .. " | " .. self:faction_label(company) .. " | " .. tostring(#(company.members or {})) .. " | " .. status_label(company.status)
  end

  function self:render_list(rect, colorset)
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local companies = self:companies()
    self:paint_line(rect, rect.y, "Firmen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.query ~= "" and self.query or "-"), colorset.muted, colorset.window)
    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#companies, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local company = companies[index]
      local y = rect.y + 1 + row
      if company then
        self:paint_line(rect, y, self:row_text(company, index == self.selected), index == self.selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #companies == 0 then
      self:paint_line(rect, rect.y + 2, "(keine Firmen)", colorset.muted, colorset.window)
    elseif first > 1 or last < #companies then
      self:paint_line(rect, rect.y, "Firmen  " .. tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#companies), colorset.accent, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "N Neu  S Suche  Enter Details  E Edit  D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:detail_rows(company, rect)
    if not company then
      return { line("Keine Firma ausgewaehlt.", "muted") }
    end
    local rows = {
      line("Firma: " .. tostring(company.name or company.id), "title"),
      line("ID: " .. tostring(company.id or "")),
      line("Eigentuemer: " .. self:owner_label(company)),
      line("Fraktion: " .. self:faction_label(company)),
      line("Gruendung: " .. tostring(company.founded_at or "")),
      line("Status: " .. status_label(company.status)),
      line("Mitglieder: " .. tostring(#(company.members or {}))),
      line("Tags: " .. join_tags(company.tags)),
      line(""),
      line("Kurzbeschreibung", "section"),
      line(tostring(company.short_description or company.description or ""), "muted"),
      line(""),
      line("Beschreibung", "section"),
    }
    for _, item in ipairs(wrap_text(company.long_description or company.description or "", math.max(8, rect and rect.w or 40))) do
      table.insert(rows, line(item))
    end
    table.insert(rows, line(""))
    table.insert(rows, line("Mitglieder", "section"))
    if #(company.members or {}) == 0 then
      table.insert(rows, line("(keine Mitglieder)", "muted"))
    else
      for index, member in ipairs(company.members or {}) do
        local selected = index == (self.selected_member or 1)
        local prefix = selected and ">" or " "
        local contact = self:contact_for_member(member)
        local shadow_id = contact and contact_shadow_id(contact) or trim(member.contact_id)
        local shadow_text = shadow_id ~= "" and (" [" .. shadow_id .. "]") or ""
        table.insert(rows, line(prefix .. " " .. self:member_label(member) .. shadow_text .. " - " .. role_label(member.role), "member", index))
      end
    end
    table.insert(rows, line(""))
    table.insert(rows, line("ShadowNet-Verknuepfungen werden aus den Kontaktfeldern ShadowNet-ID und ShadowNet-Name gelesen.", "muted"))
    return rows
  end

  function self:render_detail(rect, colorset)
    self:clear_rect(rect, colorset)
    local company = self:current_company()
    local rows = self:detail_rows(company, rect)
    local visible = math.max(1, rect.h - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), tonumber(self.detail_scroll) or 0))
    self.detail_visible = {}
    for row = 1, visible do
      local item = rows[self.detail_scroll + row]
      local color = colorset.text
      if item and (item.kind == "title" or item.kind == "section") then
        color = colorset.accent
      elseif item and item.kind == "muted" then
        color = colorset.muted
      elseif item and item.kind == "member" and item.member_index == self.selected_member then
        color = colorset.accent
      end
      self.detail_visible[row] = item
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "B Zurueck E Edit A Mitglied R Rolle X Entfernen D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_pick(rect, colorset)
    self:clear_rect(rect, colorset)
    local contacts = self:contacts()
    local visible = self:contact_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), tonumber(self.contact_scroll) or 0))
    if self.contact_selected < 1 then
      self.contact_selected = 1
    elseif self.contact_selected > math.max(1, #contacts) then
      self.contact_selected = math.max(1, #contacts)
    end
    self:paint_line(rect, rect.y, "Mitglied aus Kontakte waehlen", colorset.accent, colorset.window)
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
      self:paint_line(rect, rect.y + 2, "Keine Kontakte vorhanden.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render(rect)
    local colorset = theme()
    if self.mode == "detail" then
      self:render_detail(rect, colorset)
    elseif self.mode == "pick_member" then
      self:render_pick(rect, colorset)
    else
      self:render_list(rect, colorset)
    end
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Firmen suchen", self.query)
    if ok then
      self.query = trim(value or "")
      self.selected = 1
      self.scroll = 0
      self.mode = "list"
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

  function self:prompt_company(existing)
    existing = existing or {}
    local payload = {
      id = existing.id,
      members = existing.members or {},
      created_at = existing.created_at,
      founded_at = trim(existing.founded_at or ""),
    }
    if payload.founded_at == "" then
      payload.founded_at = self:shadow_time()
    end
    for _, field in ipairs(edit_fields) do
      local initial
      if field.key == "tags" then
        initial = join_tags(existing.tags)
      elseif field.key == "owner" then
        initial = self:owner_label(existing)
        if initial == "-" then
          initial = ""
        end
      elseif field.key == "faction_id" then
        initial = self:faction_label(existing)
        if initial == "-" then
          initial = ""
        end
      elseif field.key == "status" then
        initial = normalize_status(existing.status or "active")
      else
        initial = tostring(payload[field.key] or existing[field.key] or "")
      end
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
      elseif field.key == "owner" then
        local contact = value ~= "" and self:resolve_contact(value) or nil
        if value ~= "" and not contact then
          self.message = "Eigentuemer nicht in Kontakte gefunden."
          return nil
        end
        payload.owner = contact and contact.id or ""
      elseif field.key == "faction_id" then
        local faction = value ~= "" and self:resolve_faction(value) or nil
        if value ~= "" and not faction then
          self.message = "Fraktion nicht gefunden."
          return nil
        end
        payload.faction_id = faction and faction.id or ""
      elseif field.key == "status" then
        payload.status = normalize_status(value)
      else
        payload[field.key] = value
      end
    end
    if payload.short_description == "" and payload.long_description ~= "" then
      payload.short_description = string.sub(payload.long_description, 1, 40)
    end
    if payload.owner ~= "" then
      self:add_member_to_payload(payload, payload.owner, "owner")
    end
    return payload
  end

  function self:sync_company_faction(company_id, faction_id)
    company_id = trim(company_id)
    faction_id = trim(faction_id)
    if company_id == "" or not api.listShadowNetFactions or not api.saveShadowNetFaction then
      return true
    end
    for _, faction in ipairs(api.listShadowNetFactions()) do
      local changed = false
      local companies = {}
      local has = false
      for _, current_id in ipairs(faction.companies or {}) do
        current_id = trim(current_id)
        if current_id ~= "" and lower(current_id) ~= lower(company_id) then
          table.insert(companies, current_id)
        elseif lower(current_id) == lower(company_id) then
          has = true
          changed = true
        end
      end
      if trim(faction.id) == faction_id then
        table.insert(companies, company_id)
        changed = changed or not has
      end
      if changed then
        faction.companies = companies
        api.saveShadowNetFaction(faction)
      end
    end
    return true
  end

  function self:add_member_to_payload(payload, contact_id, role)
    payload.members = type(payload.members) == "table" and payload.members or {}
    local key = lower(trim(contact_id))
    if key == "" then
      return false
    end
    for _, member in ipairs(payload.members) do
      if lower(trim(member.contact_id)) == key then
        member.role = normalize_role(role or member.role)
        return true
      end
    end
    table.insert(payload.members, {
      contact_id = trim(contact_id),
      role = normalize_role(role),
    })
    return true
  end

  function self:create_company()
    local payload = self:prompt_company({})
    if not payload then
      return true
    end
    local company, err = api.saveShadowNetCompany(payload)
    if company then
      self:sync_company_faction(company.id, company.faction_id)
      self.query = ""
      self.current_id = company.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.selected_member = 1
      self.message = "Firma erstellt."
      api.notify("Firma erstellt: " .. tostring(company.name))
    else
      self.message = tostring(err or "Firma konnte nicht erstellt werden.")
    end
    return true
  end

  function self:edit_company()
    local company = self.mode == "detail" and self:current_company() or self:selected_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    local payload = self:prompt_company(company)
    if not payload then
      return true
    end
    local saved, err = api.saveShadowNetCompany(payload)
    if saved then
      self:sync_company_faction(saved.id, saved.faction_id)
      self.current_id = saved.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Firma gespeichert."
      api.notify("Firma gespeichert: " .. tostring(saved.name))
    else
      self.message = tostring(err or "Firma konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:open_selected()
    local company = self:selected_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    self.current_id = company.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.selected_member = 1
    self.confirm_delete = nil
    self.message = "Details geoeffnet."
    return true
  end

  function self:delete_company()
    local company = self.mode == "detail" and self:current_company() or self:selected_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= company.id then
      self.confirm_delete = company.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    self:sync_company_faction(company.id, "")
    local ok, err = api.deleteShadowNetCompany(company.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Firma geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Firma konnte nicht geloescht werden.")
    end
    return true
  end

  function self:begin_add_member()
    local company = self:current_company()
    if not company then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    self.mode = "pick_member"
    self.pending_member_action = "add"
    self.contact_query = ""
    self.contact_selected = 1
    self.contact_scroll = 0
    self.message = "Kontakt als Mitglied waehlen."
    return true
  end

  function self:add_contact_member(contact, role)
    local company = self:current_company()
    if not company or not contact then
      self.message = "Kein Kontakt gewaehlt."
      return true
    end
    local payload = company
    local ok = self:add_member_to_payload(payload, contact.id, role or "employee")
    if not ok then
      self.message = "Kontakt konnte nicht hinzugefuegt werden."
      return true
    end
    local saved, err = api.saveShadowNetCompany(payload)
    if saved then
      self.current_id = saved.id
      self.mode = "detail"
      self.selected_member = #(saved.members or {})
      self.detail_scroll = 0
      self.message = "Mitglied hinzugefuegt."
    else
      self.message = tostring(err or "Mitglied konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:select_member_contact()
    local contact = self:contacts()[self.contact_selected]
    if not contact then
      self.message = "Kein Kontakt vorhanden."
      self.mode = "detail"
      return true
    end
    local ok, role = api.openKeyboard("Rolle", "Mitarbeiter")
    if not ok then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return self:add_contact_member(contact, normalize_role(role))
  end

  function self:change_member_role()
    local company = self:current_company()
    if not company or #(company.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#company.members, tonumber(self.selected_member) or 1))
    local member = company.members[self.selected_member]
    local ok, role = api.openKeyboard("Neue Rolle", role_label(member.role))
    if not ok then
      self.message = "Rollenwechsel abgebrochen."
      return true
    end
    member.role = normalize_role(role)
    local saved, err = api.saveShadowNetCompany(company)
    if saved then
      self.current_id = saved.id
      self.message = "Rolle geaendert."
    else
      self.message = tostring(err or "Rolle konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:remove_member()
    local company = self:current_company()
    if not company or #(company.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#company.members, tonumber(self.selected_member) or 1))
    table.remove(company.members, self.selected_member)
    self.selected_member = math.max(1, math.min(self.selected_member, #(company.members or {})))
    local saved, err = api.saveShadowNetCompany(company)
    if saved then
      self.current_id = saved.id
      self.message = "Mitglied entfernt."
    else
      self.message = tostring(err or "Mitglied konnte nicht entfernt werden.")
    end
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(self:current_company(), rect)
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (tonumber(self.detail_scroll) or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:companies()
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
      return self:create_company()
    elseif key == keys.e then
      return self:edit_company()
    elseif key == keys.d then
      return self:delete_company()
    elseif key == keys.s then
      return self:prompt_search()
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
      self.message = "Zurueck zur Firmenliste."
      return true
    elseif key == keys.e then
      return self:edit_company()
    elseif key == keys.d then
      return self:delete_company()
    elseif key == keys.a then
      return self:begin_add_member()
    elseif key == keys.r then
      return self:change_member_role()
    elseif key == keys.x then
      return self:remove_member()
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
      return self:select_member_contact()
    elseif key == keys.s then
      return self:prompt_contact_search()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return false
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.mode == "detail" then
      if rel <= 10 then
        self.mode = "list"
        self.message = "Zurueck zur Firmenliste."
        return true
      elseif rel <= 18 then
        return self:edit_company()
      elseif rel <= 31 then
        return self:begin_add_member()
      elseif rel <= 39 then
        return self:change_member_role()
      elseif rel <= 51 then
        return self:remove_member()
      end
      return self:delete_company()
    elseif self.mode == "pick_member" then
      if rel <= 16 then
        return self:select_member_contact()
      elseif rel <= 26 then
        return self:prompt_contact_search()
      end
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end

    if rel <= 8 then
      return self:create_company()
    elseif rel <= 18 then
      return self:prompt_search()
    elseif rel <= 34 then
      return self:open_selected()
    elseif rel <= 43 then
      return self:edit_company()
    end
    return self:delete_company()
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
      elseif self.mode == "pick_member" then
        return self:handle_pick_key(event[2], rect)
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick_member" then
        return self:contact_scroll_by(event[2] or 0, rect)
      end
      return self:scroll_by(event[2] or 0, rect)
    elseif event[1] == "mouse_click" and rect then
      local x = event[3]
      local y = event[4]
      if y >= rect.y + rect.h - 2 then
        return self:click_footer(x, rect)
      end
      if self.mode == "detail" then
        local row = y - rect.y + 1
        local item = self.detail_visible[row]
        if item and item.member_index then
          self.selected_member = item.member_index
          self.message = "Mitglied gewaehlt: " .. tostring(item.member_index)
          return true
        end
        if x >= rect.x + rect.w - 2 or y >= rect.y + math.floor(rect.h / 2) then
          return self:detail_scroll_by(3, rect)
        end
        return self:detail_scroll_by(-3, rect)
      elseif self.mode == "pick_member" then
        if y == rect.y + 1 then
          return self:prompt_contact_search()
        end
        local row = y - rect.y - 1
        if row >= 1 and row <= self:contact_visible_rows(rect) then
          local index = self.contact_scroll + row
          if self:contacts()[index] then
            self.contact_selected = index
            return self:select_member_contact()
          end
        end
        if x >= rect.x + rect.w - 2 then
          return self:contact_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
        end
        return true
      end

      if y == rect.y + 1 then
        return self:prompt_search()
      end
      if x >= rect.x + rect.w - 2 then
        return self:scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
      end
      local row = y - rect.y - 1
      if row >= 1 and row <= self:visible_rows(rect) then
        local index = self.scroll + row
        if self:companies()[index] then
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

return companies_app
