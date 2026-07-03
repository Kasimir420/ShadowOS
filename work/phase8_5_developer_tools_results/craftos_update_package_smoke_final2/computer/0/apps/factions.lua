local factions_app = {}

local edit_fields = {
  { key = "name", label = "Fraktionsname", required = true },
  { key = "short_description", label = "Kurzbeschreibung" },
  { key = "long_description", label = "Ausfuehrliche Beschreibung" },
  { key = "founder", label = "Gruender (Kontakt, ID oder ShadowNet-ID)" },
  { key = "founded_at", label = "Gruendungsdatum" },
  { key = "status", label = "Status active/inactive" },
  { key = "tags", label = "Tags" },
}

local rank_labels = {
  founder = "Gruender",
  deputy = "Stellvertreter",
  administrator = "Administrator",
  officer = "Offizier",
  member = "Mitglied",
  recruit = "Rekrut",
}

local rank_aliases = {
  gruender = "founder",
  grunder = "founder",
  founder = "founder",
  stellvertreter = "deputy",
  deputy = "deputy",
  administrator = "administrator",
  admin = "administrator",
  offizier = "officer",
  officer = "officer",
  mitglied = "member",
  member = "member",
  rekrut = "recruit",
  recruit = "recruit",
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

local function normalize_rank(value)
  value = lower(trim(value))
  if value == "" then
    return "member"
  end
  return rank_aliases[value] or value
end

local function rank_label(value)
  value = normalize_rank(value)
  return rank_labels[value] or value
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

local function line(text, kind, index)
  return {
    text = tostring(text or ""),
    kind = kind or "text",
    index = index,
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

function factions_app.create(api)
  local self = {
    mode = "list",
    selected = 1,
    scroll = 0,
    detail_scroll = 0,
    contact_selected = 1,
    contact_scroll = 0,
    company_selected = 1,
    company_scroll = 0,
    query = "",
    contact_query = "",
    company_query = "",
    current_id = nil,
    selected_member = 1,
    selected_company = 1,
    confirm_delete = nil,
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

  function self:all_contacts()
    return api.listContacts and api.listContacts() or {}
  end

  function self:contacts()
    if self.contact_query ~= "" and api.searchContacts then
      return api.searchContacts(self.contact_query)
    end
    return self:all_contacts()
  end

  function self:all_companies()
    return api.listShadowNetCompanies and api.listShadowNetCompanies() or {}
  end

  function self:companies()
    local result = {}
    local query = lower(trim(self.company_query))
    for _, company in ipairs(self:all_companies()) do
      local haystack = lower(table.concat({
        company.id,
        company.name,
        company.owner,
        company.short_description,
        join_tags(company.tags),
      }, " "))
      if query == "" or string.find(haystack, query, 1, true) then
        table.insert(result, company)
      end
    end
    return result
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

  function self:resolve_company(value)
    local needle = lower(trim(value))
    if needle == "" then
      return nil
    end
    for _, company in ipairs(self:all_companies()) do
      if lower(trim(company.id)) == needle or lower(trim(company.name)) == needle then
        return company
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

  function self:member_label(member)
    local contact = self:contact_for_member(member)
    local label = contact and contact_label(contact) or trim(member and member.contact_id or member)
    if label == "" then
      label = "Unbekannt"
    end
    return label
  end

  function self:founder_label(faction)
    local founder = trim(faction and faction.founder or "")
    if founder == "" then
      return "-"
    end
    local contact = self:resolve_contact(founder)
    return contact and contact_label(contact) or founder
  end

  function self:company_label(company_or_id)
    local company = type(company_or_id) == "table" and company_or_id or self:resolve_company(company_or_id)
    if not company then
      return trim(company_or_id)
    end
    return tostring(company.name or company.id)
  end

  function self:faction_matches(faction, query)
    query = lower(trim(query))
    if query == "" then
      return true
    end
    local parts = {
      faction.id,
      faction.name,
      faction.short_description,
      faction.long_description,
      faction.description,
      self:founder_label(faction),
      join_tags(faction.tags),
    }
    for _, member in ipairs(faction.members or {}) do
      table.insert(parts, self:member_label(member))
      table.insert(parts, member.contact_id)
      table.insert(parts, member.rank)
    end
    for _, company_id in ipairs(faction.companies or {}) do
      table.insert(parts, self:company_label(company_id))
      table.insert(parts, company_id)
    end
    local haystack = lower(table.concat(parts, " "))
    return string.find(haystack, query, 1, true) ~= nil
  end

  function self:factions()
    local result = {}
    for _, faction in ipairs(api.listShadowNetFactions and api.listShadowNetFactions() or {}) do
      if self:faction_matches(faction, self.query) then
        table.insert(result, faction)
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

  function self:selected_faction()
    self:clamp()
    return self:factions()[self.selected]
  end

  function self:current_faction()
    return api.getShadowNetFaction and api.getShadowNetFaction(self.current_id or "") or nil
  end

  function self:visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:max_scroll(rect)
    return math.max(0, #self:factions() - self:visible_rows(rect))
  end

  function self:clamp(rect)
    local count = #self:factions()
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
    local factions = self:factions()
    if #factions > 0 then
      local first = self.scroll + 1
      local last = math.min(#factions, self.scroll + visible)
      self.selected = math.max(first, math.min(last, self.selected))
    else
      self.selected = 1
    end
    return true
  end

  function self:list_visible_rows(rect)
    return math.max(1, (rect and rect.h or 10) - 5)
  end

  function self:contact_max_scroll(rect)
    return math.max(0, #self:contacts() - self:list_visible_rows(rect))
  end

  function self:company_max_scroll(rect)
    return math.max(0, #self:companies() - self:list_visible_rows(rect))
  end

  function self:contact_scroll_by(delta, rect)
    local visible = self:list_visible_rows(rect)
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

  function self:company_scroll_by(delta, rect)
    local visible = self:list_visible_rows(rect)
    self.company_scroll = math.max(0, math.min(self:company_max_scroll(rect), (tonumber(self.company_scroll) or 0) + (tonumber(delta) or 0)))
    local companies = self:companies()
    if #companies > 0 then
      local first = self.company_scroll + 1
      local last = math.min(#companies, self.company_scroll + visible)
      self.company_selected = math.max(first, math.min(last, self.company_selected))
    else
      self.company_selected = 1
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

  function self:row_text(faction, selected)
    local marker = selected and ">" or " "
    local name = trim(faction.name) ~= "" and faction.name or faction.id
    return marker .. " " .. name .. " | " .. self:founder_label(faction) .. " | M:" .. tostring(#(faction.members or {})) .. " | F:" .. tostring(#(faction.companies or {})) .. " | " .. status_label(faction.status)
  end

  function self:render_list(rect, colorset)
    self:clear_rect(rect, colorset)
    self:clamp(rect)
    local factions = self:factions()
    self:paint_line(rect, rect.y, "Fraktionen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.query ~= "" and self.query or "-"), colorset.muted, colorset.window)
    local visible = self:visible_rows(rect)
    local first = self.scroll + 1
    local last = math.min(#factions, first + visible - 1)
    for row = 1, visible do
      local index = first + row - 1
      local faction = factions[index]
      local y = rect.y + 1 + row
      if faction then
        self:paint_line(rect, y, self:row_text(faction, index == self.selected), index == self.selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #factions == 0 then
      self:paint_line(rect, rect.y + 2, "(keine Fraktionen)", colorset.muted, colorset.window)
    elseif first > 1 or last < #factions then
      self:paint_line(rect, rect.y, "Fraktionen  " .. tostring(first) .. "-" .. tostring(last) .. "/" .. tostring(#factions), colorset.accent, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "N Neu  S Suche  Enter Details  E Edit  D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:detail_rows(faction, rect)
    if not faction then
      return { line("Keine Fraktion ausgewaehlt.", "muted") }
    end
    local rows = {
      line("Fraktion: " .. tostring(faction.name or faction.id), "title"),
      line("ID: " .. tostring(faction.id or "")),
      line("Gruender: " .. self:founder_label(faction)),
      line("Gruendung: " .. tostring(faction.founded_at or "")),
      line("Status: " .. status_label(faction.status)),
      line("Mitglieder: " .. tostring(#(faction.members or {}))),
      line("Firmen: " .. tostring(#(faction.companies or {}))),
      line("Tags: " .. join_tags(faction.tags)),
      line(""),
      line("Kurzbeschreibung", "section"),
      line(tostring(faction.short_description or faction.description or ""), "muted"),
      line(""),
      line("Beschreibung", "section"),
    }
    for _, item in ipairs(wrap_text(faction.long_description or faction.description or "", math.max(8, rect and rect.w or 40))) do
      table.insert(rows, line(item))
    end
    table.insert(rows, line(""))
    table.insert(rows, line("Mitglieder", "section"))
    if #(faction.members or {}) == 0 then
      table.insert(rows, line("(keine Mitglieder)", "muted"))
    else
      for index, member in ipairs(faction.members or {}) do
        local selected = index == (self.selected_member or 1)
        local prefix = selected and ">" or " "
        local contact = self:contact_for_member(member)
        local shadow_id = contact and contact_shadow_id(contact) or trim(member.contact_id)
        local shadow_text = shadow_id ~= "" and (" [" .. shadow_id .. "]") or ""
        table.insert(rows, line(prefix .. " " .. self:member_label(member) .. shadow_text .. " - " .. rank_label(member.rank), "member", index))
      end
    end
    table.insert(rows, line(""))
    table.insert(rows, line("Firmen", "section"))
    if #(faction.companies or {}) == 0 then
      table.insert(rows, line("(keine Firmen)", "muted"))
    else
      for index, company_id in ipairs(faction.companies or {}) do
        local selected = index == (self.selected_company or 1)
        local prefix = selected and ">" or " "
        local company = self:resolve_company(company_id)
        local extra = ""
        if company and trim(company.faction_id) ~= trim(faction.id) then
          extra = " (!)"
        end
        table.insert(rows, line(prefix .. " " .. self:company_label(company_id) .. extra, "company", index))
      end
    end
    table.insert(rows, line(""))
    table.insert(rows, line("ShadowNet-Verknuepfungen werden aus Kontakten und Firmen gelesen.", "muted"))
    return rows
  end

  function self:render_detail(rect, colorset)
    self:clear_rect(rect, colorset)
    local faction = self:current_faction()
    local rows = self:detail_rows(faction, rect)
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
      elseif item and item.kind == "member" and item.index == self.selected_member then
        color = colorset.accent
      elseif item and item.kind == "company" and item.index == self.selected_company then
        color = colorset.accent
      end
      self.detail_visible[row] = item
      self:paint_line(rect, rect.y + row - 1, item and item.text or "", color, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "B Zurueck E Edit A Mitglied R Rang X Weg C Firma V Weg D Loeschen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render_pick_contacts(rect, colorset)
    self:clear_rect(rect, colorset)
    local contacts = self:contacts()
    local visible = self:list_visible_rows(rect)
    self.contact_scroll = math.max(0, math.min(self:contact_max_scroll(rect), tonumber(self.contact_scroll) or 0))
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

  function self:render_pick_companies(rect, colorset)
    self:clear_rect(rect, colorset)
    local companies = self:companies()
    local visible = self:list_visible_rows(rect)
    self.company_scroll = math.max(0, math.min(self:company_max_scroll(rect), tonumber(self.company_scroll) or 0))
    self:paint_line(rect, rect.y, "Firma zuordnen", colorset.accent, colorset.window)
    self:paint_line(rect, rect.y + 1, "Suche: " .. (self.company_query ~= "" and self.company_query or "-"), colorset.muted, colorset.window)
    local first = self.company_scroll + 1
    for row = 1, visible do
      local index = first + row - 1
      local company = companies[index]
      local y = rect.y + 1 + row
      if company then
        local marker = index == self.company_selected and ">" or " "
        local assigned = trim(company.faction_id) ~= "" and (" [" .. trim(company.faction_id) .. "]") or ""
        self:paint_line(rect, y, marker .. " " .. self:company_label(company) .. assigned, index == self.company_selected and colorset.accent or colorset.text, colorset.window)
      else
        self:paint_line(rect, y, "", colorset.text, colorset.window)
      end
    end
    if #companies == 0 then
      self:paint_line(rect, rect.y + 2, "Keine Firmen vorhanden.", colorset.muted, colorset.window)
    end
    self:paint_line(rect, rect.y + rect.h - 2, "Enter Waehlen  S Suche  B Abbrechen", colorset.muted, colorset.window)
    self:paint_line(rect, rect.y + rect.h - 1, self.message, colorset.muted, colorset.window)
  end

  function self:render(rect)
    local colorset = theme()
    if self.mode == "detail" then
      self:render_detail(rect, colorset)
    elseif self.mode == "pick_member" then
      self:render_pick_contacts(rect, colorset)
    elseif self.mode == "pick_company" then
      self:render_pick_companies(rect, colorset)
    else
      self:render_list(rect, colorset)
    end
  end

  function self:prompt_search()
    local ok, value = api.openKeyboard("Fraktionen suchen", self.query)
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

  function self:prompt_company_search()
    local ok, value = api.openKeyboard("Firmen suchen", self.company_query)
    if ok then
      self.company_query = trim(value or "")
      self.company_selected = 1
      self.company_scroll = 0
      self.message = self.company_query ~= "" and ("Firmensuche: " .. self.company_query) or "Firmensuche geloescht."
    end
    return true
  end

  function self:add_member_to_payload(payload, contact_id, rank)
    payload.members = type(payload.members) == "table" and payload.members or {}
    local key = lower(trim(contact_id))
    if key == "" then
      return false
    end
    for _, member in ipairs(payload.members) do
      if lower(trim(member.contact_id)) == key then
        member.rank = normalize_rank(rank or member.rank)
        return true
      end
    end
    table.insert(payload.members, {
      contact_id = trim(contact_id),
      rank = normalize_rank(rank),
    })
    return true
  end

  function self:prompt_faction(existing)
    existing = existing or {}
    local payload = {
      id = existing.id,
      members = existing.members or {},
      companies = existing.companies or {},
      ranks = existing.ranks,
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
      elseif field.key == "founder" then
        initial = self:founder_label(existing)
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
      elseif field.key == "founder" then
        local contact = value ~= "" and self:resolve_contact(value) or nil
        if value ~= "" and not contact then
          self.message = "Gruender nicht in Kontakte gefunden."
          return nil
        end
        payload.founder = contact and contact.id or ""
      elseif field.key == "status" then
        payload.status = normalize_status(value)
      else
        payload[field.key] = value
      end
    end
    if payload.short_description == "" and payload.long_description ~= "" then
      payload.short_description = string.sub(payload.long_description, 1, 40)
    end
    if payload.founder ~= "" then
      self:add_member_to_payload(payload, payload.founder, "founder")
    end
    return payload
  end

  function self:create_faction()
    local payload = self:prompt_faction({})
    if not payload then
      return true
    end
    local faction, err = api.saveShadowNetFaction(payload)
    if faction then
      self.query = ""
      self.current_id = faction.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.selected_member = 1
      self.selected_company = 1
      self.message = "Fraktion erstellt."
      api.notify("Fraktion erstellt: " .. tostring(faction.name))
    else
      self.message = tostring(err or "Fraktion konnte nicht erstellt werden.")
    end
    return true
  end

  function self:edit_faction()
    local faction = self.mode == "detail" and self:current_faction() or self:selected_faction()
    if not faction then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    local payload = self:prompt_faction(faction)
    if not payload then
      return true
    end
    local saved, err = api.saveShadowNetFaction(payload)
    if saved then
      self.current_id = saved.id
      self.mode = "detail"
      self.detail_scroll = 0
      self.message = "Fraktion gespeichert."
      api.notify("Fraktion gespeichert: " .. tostring(saved.name))
    else
      self.message = tostring(err or "Fraktion konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:open_selected()
    local faction = self:selected_faction()
    if not faction then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    self.current_id = faction.id
    self.mode = "detail"
    self.detail_scroll = 0
    self.selected_member = 1
    self.selected_company = 1
    self.confirm_delete = nil
    self.message = "Details geoeffnet."
    return true
  end

  function self:delete_faction()
    local faction = self.mode == "detail" and self:current_faction() or self:selected_faction()
    if not faction then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    if self.confirm_delete ~= faction.id then
      self.confirm_delete = faction.id
      self.message = "Zum Loeschen D erneut druecken."
      return true
    end
    for _, company_id in ipairs(faction.companies or {}) do
      local company = api.getShadowNetCompany and api.getShadowNetCompany(company_id) or nil
      if company and trim(company.faction_id) == trim(faction.id) then
        company.faction_id = ""
        api.saveShadowNetCompany(company)
      end
    end
    local ok, err = api.deleteShadowNetFaction(faction.id)
    if ok then
      self.confirm_delete = nil
      self.current_id = nil
      self.mode = "list"
      self.message = "Fraktion geloescht."
      self:clamp()
    else
      self.message = tostring(err or "Fraktion konnte nicht geloescht werden.")
    end
    return true
  end

  function self:begin_add_member()
    if not self:current_faction() then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    self.mode = "pick_member"
    self.contact_query = ""
    self.contact_selected = 1
    self.contact_scroll = 0
    self.message = "Kontakt als Mitglied waehlen."
    return true
  end

  function self:add_contact_member(contact, rank)
    local faction = self:current_faction()
    if not faction or not contact then
      self.message = "Kein Kontakt gewaehlt."
      return true
    end
    self:add_member_to_payload(faction, contact.id, rank or "member")
    local saved, err = api.saveShadowNetFaction(faction)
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
    local ok, rank = api.openKeyboard("Rang", "Mitglied")
    if not ok then
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    end
    return self:add_contact_member(contact, normalize_rank(rank))
  end

  function self:change_member_rank()
    local faction = self:current_faction()
    if not faction or #(faction.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#faction.members, tonumber(self.selected_member) or 1))
    local member = faction.members[self.selected_member]
    local ok, rank = api.openKeyboard("Neuer Rang", rank_label(member.rank))
    if not ok then
      self.message = "Rangwechsel abgebrochen."
      return true
    end
    member.rank = normalize_rank(rank)
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      self.current_id = saved.id
      self.message = "Rang geaendert."
    else
      self.message = tostring(err or "Rang konnte nicht gespeichert werden.")
    end
    return true
  end

  function self:remove_member()
    local faction = self:current_faction()
    if not faction or #(faction.members or {}) == 0 then
      self.message = "Kein Mitglied ausgewaehlt."
      return true
    end
    self.selected_member = math.max(1, math.min(#faction.members, tonumber(self.selected_member) or 1))
    table.remove(faction.members, self.selected_member)
    self.selected_member = math.max(1, math.min(self.selected_member, #(faction.members or {})))
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      self.current_id = saved.id
      self.message = "Mitglied entfernt."
    else
      self.message = tostring(err or "Mitglied konnte nicht entfernt werden.")
    end
    return true
  end

  function self:begin_add_company()
    if not self:current_faction() then
      self.message = "Keine Fraktion ausgewaehlt."
      return true
    end
    self.mode = "pick_company"
    self.company_query = ""
    self.company_selected = 1
    self.company_scroll = 0
    self.message = "Firma waehlen."
    return true
  end

  function self:remove_company_from_faction_payload(faction, company_id)
    local result = {}
    local removed = false
    for _, current_id in ipairs(faction.companies or {}) do
      if lower(trim(current_id)) == lower(trim(company_id)) then
        removed = true
      elseif trim(current_id) ~= "" then
        table.insert(result, trim(current_id))
      end
    end
    faction.companies = result
    return removed
  end

  function self:assign_company(company)
    local faction = self:current_faction()
    if not faction or not company then
      self.message = "Keine Firma gewaehlt."
      return true
    end
    local company_id = trim(company.id)
    for _, other in ipairs(api.listShadowNetFactions and api.listShadowNetFactions() or {}) do
      local changed = self:remove_company_from_faction_payload(other, company_id)
      if trim(other.id) == trim(faction.id) then
        local exists = false
        for _, current_id in ipairs(other.companies or {}) do
          if lower(trim(current_id)) == lower(company_id) then
            exists = true
          end
        end
        if not exists then
          table.insert(other.companies, company_id)
          changed = true
        end
      end
      if changed then
        api.saveShadowNetFaction(other)
      end
    end
    company.faction_id = faction.id
    api.saveShadowNetCompany(company)
    self.mode = "detail"
    self.current_id = faction.id
    local saved_faction = api.getShadowNetFaction and api.getShadowNetFaction(faction.id) or nil
    self.selected_company = #(saved_faction and saved_faction.companies or {})
    self.message = "Firma zugeordnet."
    return true
  end

  function self:select_company()
    local company = self:companies()[self.company_selected]
    if not company then
      self.message = "Keine Firma vorhanden."
      self.mode = "detail"
      return true
    end
    return self:assign_company(company)
  end

  function self:remove_company()
    local faction = self:current_faction()
    if not faction or #(faction.companies or {}) == 0 then
      self.message = "Keine Firma ausgewaehlt."
      return true
    end
    self.selected_company = math.max(1, math.min(#faction.companies, tonumber(self.selected_company) or 1))
    local company_id = faction.companies[self.selected_company]
    self:remove_company_from_faction_payload(faction, company_id)
    local saved, err = api.saveShadowNetFaction(faction)
    if saved then
      local company = api.getShadowNetCompany and api.getShadowNetCompany(company_id) or nil
      if company and trim(company.faction_id) == trim(faction.id) then
        company.faction_id = ""
        api.saveShadowNetCompany(company)
      end
      self.current_id = saved.id
      self.selected_company = math.max(1, math.min(self.selected_company, #(saved.companies or {})))
      self.message = "Firma entfernt."
    else
      self.message = tostring(err or "Firma konnte nicht entfernt werden.")
    end
    return true
  end

  function self:detail_scroll_by(delta, rect)
    local rows = self:detail_rows(self:current_faction(), rect)
    local visible = math.max(1, (rect and rect.h or 10) - 2)
    self.detail_scroll = math.max(0, math.min(math.max(0, #rows - visible), (tonumber(self.detail_scroll) or 0) + (tonumber(delta) or 0)))
    return true
  end

  function self:handle_list_key(key, rect)
    local count = #self:factions()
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
      return self:create_faction()
    elseif key == keys.e then
      return self:edit_faction()
    elseif key == keys.d then
      return self:delete_faction()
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
      self.message = "Zurueck zur Fraktionsliste."
      return true
    elseif key == keys.e then
      return self:edit_faction()
    elseif key == keys.d then
      return self:delete_faction()
    elseif key == keys.a then
      return self:begin_add_member()
    elseif key == keys.r then
      return self:change_member_rank()
    elseif key == keys.x then
      return self:remove_member()
    elseif key == keys.c then
      return self:begin_add_company()
    elseif key == keys.v then
      return self:remove_company()
    end
    return false
  end

  function self:handle_pick_member_key(key, rect)
    local count = #self:contacts()
    if key == keys.up then
      self.contact_selected = math.max(1, self.contact_selected - 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.down then
      self.contact_selected = math.min(math.max(1, count), self.contact_selected + 1)
      return self:contact_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:contact_scroll_by(-math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:contact_scroll_by(math.max(1, self:list_visible_rows(rect) - 1), rect)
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

  function self:handle_pick_company_key(key, rect)
    local count = #self:companies()
    if key == keys.up then
      self.company_selected = math.max(1, self.company_selected - 1)
      return self:company_scroll_by(0, rect)
    elseif key == keys.down then
      self.company_selected = math.min(math.max(1, count), self.company_selected + 1)
      return self:company_scroll_by(0, rect)
    elseif key == keys.pageUp then
      return self:company_scroll_by(-math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.pageDown then
      return self:company_scroll_by(math.max(1, self:list_visible_rows(rect) - 1), rect)
    elseif key == keys.enter then
      return self:select_company()
    elseif key == keys.s then
      return self:prompt_company_search()
    elseif key == keys.b or key == keys.left or key == keys.escape then
      self.mode = "detail"
      self.message = "Firmen-Auswahl abgebrochen."
      return true
    end
    return false
  end

  function self:click_footer(x, rect)
    local rel = x - rect.x + 1
    if self.mode == "detail" then
      if rel <= 10 then
        self.mode = "list"
        self.message = "Zurueck zur Fraktionsliste."
        return true
      elseif rel <= 18 then
        return self:edit_faction()
      elseif rel <= 31 then
        return self:begin_add_member()
      elseif rel <= 39 then
        return self:change_member_rank()
      elseif rel <= 45 then
        return self:remove_member()
      elseif rel <= 53 then
        return self:begin_add_company()
      elseif rel <= 59 then
        return self:remove_company()
      end
      return self:delete_faction()
    elseif self.mode == "pick_member" then
      if rel <= 16 then
        return self:select_member_contact()
      elseif rel <= 26 then
        return self:prompt_contact_search()
      end
      self.mode = "detail"
      self.message = "Mitglied-Auswahl abgebrochen."
      return true
    elseif self.mode == "pick_company" then
      if rel <= 16 then
        return self:select_company()
      elseif rel <= 26 then
        return self:prompt_company_search()
      end
      self.mode = "detail"
      self.message = "Firmen-Auswahl abgebrochen."
      return true
    end

    if rel <= 8 then
      return self:create_faction()
    elseif rel <= 18 then
      return self:prompt_search()
    elseif rel <= 34 then
      return self:open_selected()
    elseif rel <= 43 then
      return self:edit_faction()
    end
    return self:delete_faction()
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
        return self:handle_pick_member_key(event[2], rect)
      elseif self.mode == "pick_company" then
        return self:handle_pick_company_key(event[2], rect)
      end
      return self:handle_list_key(event[2], rect)
    elseif event[1] == "mouse_scroll" then
      if self.mode == "detail" then
        return self:detail_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick_member" then
        return self:contact_scroll_by(event[2] or 0, rect)
      elseif self.mode == "pick_company" then
        return self:company_scroll_by(event[2] or 0, rect)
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
        if item and item.kind == "member" and item.index then
          self.selected_member = item.index
          self.message = "Mitglied gewaehlt: " .. tostring(item.index)
          return true
        elseif item and item.kind == "company" and item.index then
          self.selected_company = item.index
          self.message = "Firma gewaehlt: " .. tostring(item.index)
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
        if row >= 1 and row <= self:list_visible_rows(rect) then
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
      elseif self.mode == "pick_company" then
        if y == rect.y + 1 then
          return self:prompt_company_search()
        end
        local row = y - rect.y - 1
        if row >= 1 and row <= self:list_visible_rows(rect) then
          local index = self.company_scroll + row
          if self:companies()[index] then
            self.company_selected = index
            return self:select_company()
          end
        end
        if x >= rect.x + rect.w - 2 then
          return self:company_scroll_by(y >= rect.y + math.floor(rect.h / 2) and 3 or -3, rect)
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
        if self:factions()[index] then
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

return factions_app
