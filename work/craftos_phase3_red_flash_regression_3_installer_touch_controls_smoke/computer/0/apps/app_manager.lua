local app_manager_app = {}

local categories = { "all", "system", "network", "tools", "games", "media", "development" }

local function next_category(current)
  for index, category in ipairs(categories) do
    if category == current then
      local next_index = index + 1
      if next_index > #categories then
        next_index = 1
      end
      return categories[next_index]
    end
  end
  return "all"
end

function app_manager_app.create(api)
  local self = {
    query = "",
    category = "all",
    selected = 1,
    message = api.t("app_manager.help", "Tippen sucht, Tab Filter, Enter startet, D Desktop, A aktiv."),
  }

  local function t(key, fallback)
    return api.t(key, fallback)
  end

  local function category_label(category)
    if category == "all" then
      return t("app_manager.all", "Alle")
    end
    return t("category." .. category, category)
  end

  function self:apps()
    return api.searchApps(self.query, self.category, true)
  end

  function self:clamp()
    local count = #self:apps()
    if count < 1 then
      self.selected = 1
    elseif self.selected > count then
      self.selected = count
    elseif self.selected < 1 then
      self.selected = 1
    end
  end

  function self:selected_app()
    self:clamp()
    return self:apps()[self.selected]
  end

  function self:render(rect)
    local theme = api.getTheme()
    self:clamp()
    local apps = self:apps()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(t("app_manager.title", "App-Manager"), 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + 1)
    local header = t("app_manager.category", "Kategorie") .. ": " .. category_label(self.category) .. " | " .. t("app_manager.search", "Suche") .. ": " .. self.query
    term.write(string.sub(header, 1, rect.w))

    local max_rows = rect.h - 4
    for index = 1, math.min(#apps, max_rows) do
      local app = apps[index]
      local marker = index == self.selected and ">" or " "
      local desktop = api.isAppOnDesktop(app.id) and "[D]" or "[ ]"
      local active = app.active and " " or " " .. t("app_manager.hidden", "inaktiv")
      local name = t("app." .. tostring(app.id) .. ".name", app.name)
      local row = marker .. desktop .. " " .. name .. " {" .. category_label(app.category or "tools") .. "}" .. active
      term.setCursorPos(rect.x, rect.y + index + 2)
      term.setTextColor(index == self.selected and theme.accent or (app.active and theme.text or theme.muted))
      term.write(string.sub(row, 1, rect.w))
    end

    if #apps == 0 then
      term.setCursorPos(rect.x, rect.y + 3)
      term.setTextColor(theme.muted)
      term.write("(keine Apps)")
    end

    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:toggle_desktop()
    local app = self:selected_app()
    if not app then
      return true
    end
    if api.isAppOnDesktop(app.id) then
      api.hideAppFromDesktop(app.id)
      self.message = t("app_manager.desktop_off", "Desktop: aus") .. " - " .. app.id
    else
      api.showAppOnDesktop(app.id)
      self.message = t("app_manager.desktop_on", "Desktop: an") .. " - " .. app.id
    end
    return true
  end

  function self:toggle_active()
    local app = self:selected_app()
    if not app then
      return true
    end
    if app.active then
      api.disableApp(app.id)
      self.message = "App deaktiviert: " .. app.id
    else
      api.enableApp(app.id)
      self.message = "App aktiviert: " .. app.id
    end
    return true
  end

  function self:launch()
    local app = self:selected_app()
    if app and app.active then
      api.launchApp(app.id)
      self.message = "Gestartet: " .. app.id
    elseif app then
      self.message = "App ist deaktiviert."
    end
    return true
  end

  function self:row_at(y, rect)
    if not rect then
      return nil, nil
    end
    local index = y - rect.y - 2
    local apps = self:apps()
    if index >= 1 and index <= #apps and index <= math.max(0, rect.h - 4) then
      return apps[index], index
    end
    return nil, nil
  end

  function self:handle_event(event, rect)
    local apps = self:apps()
    if event[1] == "char" then
      self.query = self.query .. event[2]
      self.selected = 1
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.query = string.sub(self.query, 1, -2)
        self.selected = 1
        return true
      elseif event[2] == keys.tab then
        self.category = next_category(self.category)
        self.selected = 1
        return true
      elseif event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #apps), self.selected + 1)
        return true
      elseif event[2] == keys.enter then
        return self:launch()
      elseif event[2] == keys.d then
        return self:toggle_desktop()
      elseif event[2] == keys.a then
        return self:toggle_active()
      elseif event[2] == keys.f1 then
        self.query = ""
        self.category = "all"
        self.selected = 1
        self.message = "Filter zurueckgesetzt."
        return true
      end
    elseif event[1] == "mouse_click" then
      local x = event[3]
      local y = event[4]
      if rect and y == rect.y + 1 and api.openKeyboard then
        local ok, value = api.openKeyboard(t("app_manager.search", "Suche"), self.query)
        if ok then
          self.query = value or ""
          self.selected = 1
        end
        return true
      end
      local app, index = self:row_at(y, rect)
      if app then
        self.selected = index
        if rect and x >= rect.x + 1 and x <= rect.x + 3 then
          return self:toggle_desktop()
        end
        return self:launch()
      end
      return true
    end
    return false
  end

  return self
end

return app_manager_app
