local printer_app = {}

function printer_app.create(api)
  local self = {
    selected = 1,
    mode = "list",
    input = "",
    text = "ShadowOS Testdruck",
    message = api.t("printer.help", "R Scan, D Standard, T Text, F Datei, P Drucken."),
  }

  local function printers()
    return api.listPrinters()
  end

  function self:selected_printer()
    return printers()[self.selected]
  end

  function self:render_list(rect, theme)
    local items = printers()
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("printer.title", "Drucker"), 1, rect.w))

    if #items == 0 then
      term.setTextColor(theme.muted)
      term.setCursorPos(rect.x, rect.y + 2)
      term.write(string.sub(api.t("printer.none", "Keine Drucker erkannt."), 1, rect.w))
    end

    for index, printer in ipairs(items) do
      if index > rect.h - 5 then
        break
      end
      local marker = index == self.selected and ">" or " "
      local default = printer.default and " *" or ""
      local paper = printer.paper ~= nil and (" Papier:" .. tostring(printer.paper)) or ""
      local ink = printer.ink ~= nil and (" Tinte:" .. tostring(printer.ink)) or ""
      term.setCursorPos(rect.x, rect.y + index + 1)
      term.setTextColor(index == self.selected and theme.accent or theme.text)
      term.write(string.sub(marker .. " " .. printer.id .. default .. paper .. ink, 1, rect.w))
    end

    local status = api.getPrinterStatus()
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 3)
    term.write(string.sub("Status: " .. tostring(status.last_status or ""), 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub(api.t("printer.help", "R Scan, D Standard, T Text, F Datei, P Drucken."), 1, rect.w))
  end

  function self:render_input(rect, theme)
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y)
    local title = self.mode == "file" and "Datei drucken" or "Text drucken"
    term.write(string.sub(title, 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    local label = self.mode == "file" and "Pfad: " or "Text: "
    term.write(string.sub(label .. self.input, 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub("Enter druckt, F2 bricht ab.", 1, rect.w))
  end

  function self:render(rect)
    local theme = api.getTheme()
    if self.mode == "list" then
      self:render_list(rect, theme)
    else
      self:render_input(rect, theme)
    end
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:print_text()
    local printer = self:selected_printer()
    local ok, err = api.printText(self.text, "ShadowOS", printer and printer.id or nil)
    self.message = ok and tostring(err) or tostring(err)
    return true
  end

  function self:handle_input(event)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.f2 then
        self.mode = "list"
        self.input = ""
        self.message = "Abgebrochen."
        return true
      elseif event[2] == keys.enter then
        local printer = self:selected_printer()
        if self.mode == "file" then
          local ok, err = api.printFile(self.input, printer and printer.id or nil)
          self.message = ok and tostring(err) or tostring(err)
        else
          self.text = self.input ~= "" and self.input or self.text
          self:print_text()
        end
        self.mode = "list"
        self.input = ""
        return true
      end
    end
    return false
  end

  function self:handle_event(event, rect)
    if self.mode ~= "list" then
      if event[1] == "mouse_click" and rect and event[4] == rect.y + 2 and api.openKeyboard then
        local ok, value = api.openKeyboard(self.mode == "file" and "Dateipfad" or "Drucktext", self.input)
        if ok then
          self.input = value or ""
          return self:handle_input({ "key", keys.enter })
        end
        return true
      end
      return self:handle_input(event)
    end

    local items = printers()
    if event[1] == "key" then
      if event[2] == keys.up then
        self.selected = math.max(1, self.selected - 1)
        return true
      elseif event[2] == keys.down then
        self.selected = math.min(math.max(1, #items), self.selected + 1)
        return true
      elseif event[2] == keys.r then
        api.refreshPrinters()
        self.message = "Drucker neu gescannt."
        return true
      elseif event[2] == keys.d then
        local printer = self:selected_printer()
        if printer then
          local ok, err = api.setDefaultPrinter(printer.id)
          self.message = ok and ("Standarddrucker: " .. printer.id) or tostring(err)
        end
        return true
      elseif event[2] == keys.t then
        self.mode = "text"
        self.input = self.text
        return true
      elseif event[2] == keys.f then
        self.mode = "file"
        self.input = ""
        return true
      elseif event[2] == keys.p then
        return self:print_text()
      end
    elseif event[1] == "mouse_click" then
      local row = event[4] - rect.y - 1
      if row >= 1 and row <= #items then
        self.selected = row
        return true
      end
    end
    return false
  end

  api.refreshPrinters()
  return self
end

return printer_app
