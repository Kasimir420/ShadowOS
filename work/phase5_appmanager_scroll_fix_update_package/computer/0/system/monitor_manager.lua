local monitor_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source or {}) do
    if type(value) == "table" then
      result[key] = copy_table(value)
    else
      result[key] = value
    end
  end
  return result
end

local function is_monitor_type(kind)
  if type(kind) == "string" then
    return kind == "monitor"
  end
  if type(kind) == "table" then
    for _, item in ipairs(kind) do
      if item == "monitor" then
        return true
      end
    end
  end
  return false
end

local monitor_roles = {
  "desktop",
  "chat",
  "dashboard",
  "status",
  "unassigned",
}

function monitor_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    path = combine(root or "", "data/monitor_layout.cfg"),
    layout_data = {
      roles = {
        terminal = "desktop",
      },
    },
    displays = {},
    last_scan = 0,
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      if self.logger then
        self.logger:error("Monitor-Layout konnte nicht gespeichert werden.")
      end
      return false
    end
    handle.write(textutils.serialize(self.layout_data))
    handle.close()
    return true
  end

  function self:load()
    self:ensure_data_dir()
    if not fs.exists(self.path) then
      self:save()
      return true
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return false
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.layout_data = loaded
      self.layout_data.roles = self.layout_data.roles or {}
      self.layout_data.roles.terminal = self.layout_data.roles.terminal or "desktop"
      return true
    end
    self.layout_data = {
      roles = {
        terminal = "desktop",
      },
    }
    self:save()
    return false
  end

  function self:display_exists(display_id)
    for _, display in ipairs(self.displays) do
      if display.id == display_id then
        return true
      end
    end
    return false
  end

  function self:scan()
    local width, height = term.getSize()
    local displays = {
      {
        id = "terminal",
        kind = "terminal",
        role = self.layout_data.roles.terminal or "desktop",
        width = width,
        height = height,
        primary = true,
        available = true,
      },
    }

    if peripheral and peripheral.getNames and peripheral.getType then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_kind, kind = pcall(peripheral.getType, name)
        if ok_kind and is_monitor_type(kind) then
          local monitor = peripheral.wrap(name)
          local monitor_width, monitor_height = nil, nil
          if monitor and monitor.getSize then
            local ok_size, w, h = pcall(monitor.getSize)
            if ok_size then
              monitor_width = w
              monitor_height = h
            end
          end
          table.insert(displays, {
            id = name,
            kind = "monitor",
            role = self.layout_data.roles[name] or "unassigned",
            width = monitor_width,
            height = monitor_height,
            primary = false,
            available = true,
          })
        end
      end
    end

    table.sort(displays, function(a, b)
      if a.id == "terminal" then
        return true
      end
      if b.id == "terminal" then
        return false
      end
      return a.id < b.id
    end)

    self.displays = displays
    self.last_scan = os.clock()
    return self:list()
  end

  function self:list()
    local result = {}
    for _, display in ipairs(self.displays) do
      table.insert(result, copy_table(display))
    end
    return result
  end

  function self:refresh()
    return self:scan()
  end

  function self:assign(display_id, role)
    display_id = tostring(display_id or "")
    role = tostring(role or "unassigned")
    self:scan()
    if not self:display_exists(display_id) then
      return false, "Display nicht gefunden: " .. display_id
    end
    self.layout_data.roles[display_id] = role
    self:save()
    self:scan()
    return true
  end

  function self:next_role(display_id)
    self:scan()
    local current = self.layout_data.roles[display_id] or "unassigned"
    local next_index = 1
    for index, role in ipairs(monitor_roles) do
      if role == current then
        next_index = index + 1
        break
      end
    end
    if next_index > #monitor_roles then
      next_index = 1
    end
    local next_role = monitor_roles[next_index]
    local ok, err = self:assign(display_id, next_role)
    if not ok then
      return false, err
    end
    return true, next_role
  end

  function self:roles()
    local result = {}
    for _, role in ipairs(monitor_roles) do
      table.insert(result, role)
    end
    return result
  end

  function self:desktop_targets()
    if #self.displays == 0 then
      self:scan()
    end

    local monitors = {}
    local terminal_display = nil
    for _, display in ipairs(self.displays) do
      if display.id == "terminal" then
        terminal_display = display
      elseif display.role == "desktop" then
        table.insert(monitors, copy_table(display))
      end
    end

    if #monitors > 0 then
      return monitors
    end

    if terminal_display then
      return { copy_table(terminal_display) }
    end

    return {
      {
        id = "terminal",
        kind = "terminal",
        role = "desktop",
        primary = true,
        available = true,
      },
    }
  end

  function self:layout()
    return {
      roles = copy_table(self.layout_data.roles),
      displays = self:list(),
      last_scan = self.last_scan,
    }
  end

  function self:primary()
    if #self.displays == 0 then
      self:scan()
    end
    return copy_table(self.displays[1])
  end

  self:load()
  self:scan()
  return self
end

return monitor_manager
