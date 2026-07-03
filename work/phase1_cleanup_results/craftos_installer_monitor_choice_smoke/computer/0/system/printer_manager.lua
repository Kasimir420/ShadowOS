local printer_manager = {}

local function has_type(kind, wanted)
  if type(kind) == "string" then
    return kind == wanted
  end
  if type(kind) == "table" then
    for _, item in ipairs(kind) do
      if item == wanted then
        return true
      end
    end
  end
  return false
end

local function split_lines(text)
  local result = {}
  for line in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
    table.insert(result, line)
  end
  if #result == 0 then
    table.insert(result, "")
  end
  return result
end

function printer_manager.init(settings, sounds, logger)
  local self = {
    settings = settings,
    sounds = sounds,
    logger = logger,
    printers = {},
    last_status = "Bereit.",
  }

  function self:scan()
    local printers = {}
    if peripheral and peripheral.getNames and peripheral.getType and peripheral.wrap then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_type, kind = pcall(peripheral.getType, name)
        if ok_type and has_type(kind, "printer") then
          local ok_wrap, device = pcall(peripheral.wrap, name)
          if ok_wrap and device then
            table.insert(printers, {
              id = name,
              device = device,
            })
          end
        end
      end
    end
    table.sort(printers, function(a, b)
      return a.id < b.id
    end)
    self.printers = printers
    if #printers > 0 and (self.settings:get("default_printer") or "") == "" then
      self.settings:set("default_printer", printers[1].id)
    end
    return self:list()
  end

  function self:list()
    local result = {}
    local default_id = self.settings:get("default_printer") or ""
    for _, printer in ipairs(self.printers) do
      local paper = nil
      local ink = nil
      if printer.device and printer.device.getPaperLevel then
        local ok, value = pcall(printer.device.getPaperLevel)
        if ok then
          paper = value
        end
      end
      if printer.device and printer.device.getInkLevel then
        local ok, value = pcall(printer.device.getInkLevel)
        if ok then
          ink = value
        end
      end
      table.insert(result, {
        id = printer.id,
        default = printer.id == default_id,
        paper = paper,
        ink = ink,
      })
    end
    return result
  end

  function self:find(id)
    if #self.printers == 0 then
      self:scan()
    end
    id = id or self.settings:get("default_printer") or ""
    if id == "" and self.printers[1] then
      id = self.printers[1].id
    end
    for _, printer in ipairs(self.printers) do
      if printer.id == id then
        return printer
      end
    end
    return nil
  end

  function self:set_default(id)
    if not self:find(id) then
      return false, "Drucker nicht gefunden."
    end
    self.settings:set("default_printer", id)
    self.last_status = "Standarddrucker: " .. tostring(id)
    return true
  end

  function self:status()
    return {
      printers = self:list(),
      default_printer = self.settings:get("default_printer") or "",
      last_status = self.last_status,
    }
  end

  function self:print_text(text, title, id)
    local printer = self:find(id)
    if not printer or not printer.device then
      self.last_status = "Kein Drucker gefunden."
      return false, self.last_status
    end
    if not printer.device.newPage or not printer.device.endPage or not printer.device.write then
      self.last_status = "Drucker-API unvollstaendig."
      return false, self.last_status
    end

    local ok_page, err_page = pcall(printer.device.newPage)
    if not ok_page or err_page == false then
      self.last_status = "Neue Seite konnte nicht gestartet werden."
      return false, self.last_status
    end

    if printer.device.setPageTitle then
      pcall(printer.device.setPageTitle, tostring(title or "ShadowOS Druck"))
    end

    local width, height = 25, 21
    if printer.device.getPageSize then
      local ok_size, page_w, page_h = pcall(printer.device.getPageSize)
      if ok_size and page_w and page_h then
        width = page_w
        height = page_h
      end
    end

    local row = 1
    for _, line in ipairs(split_lines(text)) do
      while #line > 0 and row <= height do
        local part = string.sub(line, 1, width)
        line = string.sub(line, width + 1)
        if printer.device.setCursorPos then
          pcall(printer.device.setCursorPos, 1, row)
        end
        pcall(printer.device.write, part)
        row = row + 1
      end
      if row <= height and line == "" then
        row = row + 1
      end
      if row > height then
        break
      end
    end

    local ok_end, err_end = pcall(printer.device.endPage)
    if not ok_end or err_end == false then
      self.last_status = "Seite konnte nicht beendet werden."
      return false, self.last_status
    end

    if self.sounds then
      self.sounds:play("print")
    end
    self.last_status = "Gedruckt auf " .. tostring(printer.id)
    return true, self.last_status
  end

  function self:print_file(path, id)
    if not path or path == "" or not fs.exists(path) or fs.isDir(path) then
      self.last_status = "Datei nicht gefunden."
      return false, self.last_status
    end
    local handle = fs.open(path, "r")
    if not handle then
      self.last_status = "Datei konnte nicht gelesen werden."
      return false, self.last_status
    end
    local content = handle.readAll() or ""
    handle.close()
    return self:print_text(content, fs.getName(path), id)
  end

  self:scan()
  return self
end

return printer_manager
