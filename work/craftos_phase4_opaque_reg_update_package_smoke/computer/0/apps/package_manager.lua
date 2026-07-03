local package_manager_app = {}

function package_manager_app.create(api)
  local self = {
    mode = "store",
    selected = 1,
    message = "Paketmanager bereit.",
  }

  function self:items()
    if self.mode == "apps" then
      return api.listInstalledApps()
    elseif self.mode == "plugins" then
      return api.listPlugins()
    end
    return api.listStorePackages()
  end

  function self:render(rect)
    local theme = api.getTheme()
    local title = "Pakete"
    if self.mode == "apps" then
      title = "Apps"
    elseif self.mode == "plugins" then
      title = "Plugins"
    end

    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(title .. "  [S] Store  [A] Apps  [P] Plugins", 1, rect.w))

    local items = self:items()
    local max_rows = rect.h - 3
    for index = 1, math.min(#items, max_rows) do
      local item = items[index]
      local marker = index == self.selected and ">" or " "
      local state = ""
      if self.mode == "store" then
        state = item.installed and "installiert" or "verfuegbar"
      elseif self.mode == "apps" then
        state = item.active and "aktiv" or "inaktiv"
      else
        state = item.active and "aktiv" or "inaktiv"
      end
      term.setCursorPos(rect.x, rect.y + index)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. item.id .. " - " .. item.name .. " [" .. state .. "]", 1, rect.w))
    end

    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.setTextColor(theme.muted)
    term.write(string.sub("Enter Aktion, hoch/runter Auswahl", 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:run_action()
    local item = self:items()[self.selected]
    if not item then
      return
    end
    if self.mode == "store" then
      if item.installed then
        local ok, err = api.removePackage(item.id)
        self.message = ok and ("Entfernt: " .. item.id) or tostring(err)
      else
        local ok, err = api.installPackage(item.id)
        self.message = ok and ("Installiert: " .. item.id) or tostring(err)
      end
    elseif self.mode == "apps" then
      local ok, err
      if item.active then
        ok, err = api.disableApp(item.id)
      else
        ok, err = api.enableApp(item.id)
      end
      self.message = ok and ("App geaendert: " .. item.id) or tostring(err)
    elseif self.mode == "plugins" then
      local ok, err
      if item.active then
        ok, err = api.disablePlugin(item.id)
      else
        ok, err = api.enablePlugin(item.id)
      end
      self.message = ok and ("Plugin geaendert: " .. item.id) or tostring(err)
    end
  end

  function self:set_mode(mode)
    self.mode = mode
    self.selected = 1
  end

  function self:handle_event(event)
    if event[1] == "key" then
      if event[2] == keys.s then
        self:set_mode("store")
        return true
      elseif event[2] == keys.a then
        self:set_mode("apps")
        return true
      elseif event[2] == keys.p then
        self:set_mode("plugins")
        return true
      elseif event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #self:items()), self.selected + 1)
        return true
      elseif event[2] == keys.enter then
        self:run_action()
        return true
      end
    elseif event[1] == "mouse_click" then
      local y = event[4]
      self.selected = math.max(1, y - 1)
      self:run_action()
      return true
    end
    return false
  end

  return self
end

return package_manager_app
