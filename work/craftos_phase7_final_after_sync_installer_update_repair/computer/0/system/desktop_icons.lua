local desktop_icons = {}

local default_icons = {
  { id = "terminal", label = "Terminal", app_id = "terminal", x = 2, y = 5, symbol = ">" },
  { id = "files", label = "Dateien", app_id = "files", x = 2, y = 8, symbol = "#" },
  { id = "settings", label = "Setup", app_id = "settings", x = 2, y = 11, symbol = "*" },
  { id = "chat", label = "Chat", app_id = "chat", x = 14, y = 5, symbol = "@" },
  { id = "packages", label = "Pakete", app_id = "packages", x = 14, y = 8, symbol = "+" },
  { id = "devtools", label = "Dev", app_id = "devtools", x = 14, y = 11, symbol = "D" },
  { id = "notes", label = "Notizen", app_id = "notes", x = 26, y = 5, symbol = "N" },
  { id = "calculator", label = "Rechner", app_id = "calculator", x = 26, y = 8, symbol = "=" },
  { id = "games", label = "Spiele", app_id = "games", x = 26, y = 11, symbol = "G" },
  { id = "appmanager", label = "Apps", app_id = "appmanager", x = 38, y = 5, symbol = "A" },
  { id = "changelog", label = "Change", app_id = "changelog", x = 38, y = 8, symbol = "C" },
  { id = "contacts", label = "Kontakte", app_id = "contacts", x = 38, y = 11, symbol = "&" },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_icon_list(source)
  local result = {}
  for _, icon in ipairs(source or {}) do
    local item = {}
    for key, value in pairs(icon) do
      item[key] = value
    end
    table.insert(result, item)
  end
  return result
end

local function copy_icons()
  return copy_icon_list(default_icons)
end

local function icon_width(icon)
  return math.max(8, #(tostring(icon and icon.label or icon and icon.id or "")))
end

local function spacing_value(spacing)
  if spacing == "small" then
    return 8
  elseif spacing == "large" then
    return 16
  elseif spacing == "normal" then
    return 12
  end
  spacing = tonumber(spacing) or 12
  if spacing <= 8 then
    return 8
  elseif spacing >= 16 then
    return 16
  end
  return 12
end

local function clamp(value, min_value, max_value)
  value = tonumber(value) or min_value
  if value < min_value then
    return min_value
  end
  if value > max_value then
    return max_value
  end
  return value
end

function desktop_icons.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/desktop_icons.cfg"),
    layout_path = combine(root or "", "data/desktop_layout.cfg"),
    icons = copy_icons(),
  }

  function self:ensure_data_dir()
    local dir = combine(self.root, "data")
    if not fs.exists(dir) then
      fs.makeDir(dir)
    end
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
      self.icons = copy_icon_list(loaded)
      return true
    end
    if self.logger then
      self.logger:error("Desktop-Icons ungueltig, Standardwerte werden genutzt.")
    end
    self.icons = copy_icons()
    return false
  end

  function self:save()
    self:ensure_data_dir()
    local handle = fs.open(self.path, "w")
    if not handle then
      return false
    end
    handle.write(textutils.serialize(self.icons))
    handle.close()
    return true
  end

  function self:save_layout(config)
    self:ensure_data_dir()
    local handle = fs.open(self.layout_path, "w")
    if not handle then
      return false
    end
    local payload = {
      version = 1,
      saved_at = os.epoch and os.epoch("utc") or os.clock(),
      icons = copy_icon_list(self.icons),
      config = config or {},
    }
    handle.write(textutils.serialize(payload))
    handle.close()
    return true
  end

  function self:load_layout()
    self:ensure_data_dir()
    if not fs.exists(self.layout_path) then
      return false, "Kein gespeichertes Desktop-Layout vorhanden."
    end
    local handle = fs.open(self.layout_path, "r")
    if not handle then
      return false, "Desktop-Layout konnte nicht geoeffnet werden."
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if not ok or type(loaded) ~= "table" then
      return false, "Desktop-Layout ist ungueltig."
    end

    local icons = loaded.icons or loaded
    if type(icons) ~= "table" then
      return false, "Desktop-Layout enthaelt keine Icons."
    end

    self.icons = copy_icon_list(icons)
    self:save()
    return true, loaded.config or {}
  end

  function self:list()
    return self.icons
  end

  function self:defaults()
    return copy_icons()
  end

  function self:reset()
    self.icons = copy_icons()
    self:save()
    return true
  end

  function self:has(app_id)
    for _, icon in ipairs(self.icons) do
      if icon.app_id == app_id or icon.id == app_id then
        return true
      end
    end
    return false
  end

  function self:next_slot()
    local taken = {}
    for _, icon in ipairs(self.icons) do
      taken[tostring(icon.x) .. ":" .. tostring(icon.y)] = true
    end
    for y = 5, 17, 3 do
      for x = 2, 50, 12 do
        if not taken[tostring(x) .. ":" .. tostring(y)] then
          return x, y
        end
      end
    end
    return 2, 5
  end

  function self:arrange(screen_w, screen_h, spacing)
    screen_w = tonumber(screen_w) or 51
    screen_h = tonumber(screen_h) or 19
    spacing = spacing_value(spacing)
    local row_step = 3
    local column_step = 14
    if spacing <= 8 then
      row_step = 2
      column_step = 10
    elseif spacing >= 16 then
      row_step = 4
      column_step = 18
    end
    local x = 2
    local y = 5
    local max_y = math.max(5, screen_h - 2)
    local max_x = math.max(2, screen_w - 8)
    for _, icon in ipairs(self.icons) do
      icon.x = x
      icon.y = y
      y = y + row_step
      if y > max_y then
        y = 5
        x = x + column_step
        if x > max_x then
          x = 2
        end
      end
    end
    self:save()
    return true
  end

  function self:add(icon)
    if not icon then
      return false
    end
    self:remove(icon.id or icon.app_id)
    table.insert(self.icons, icon)
    self:save()
    return true
  end

  function self:remove(id)
    local changed = false
    for index = #self.icons, 1, -1 do
      if self.icons[index].id == id or self.icons[index].app_id == id then
        table.remove(self.icons, index)
        changed = true
      end
    end
    if changed then
      self:save()
    end
    return changed
  end

  function self:show_app(app)
    if not app then
      return false
    end
    if self:has(app.id) then
      return true
    end
    local x, y = self:next_slot()
    return self:add({
      id = app.id,
      label = app.name or app.id,
      app_id = app.id,
      x = x,
      y = y,
      symbol = app.icon or "*",
    })
  end

  function self:set_visible(app, visible)
    if visible then
      return self:show_app(app)
    end
    return self:remove(app and app.id or app)
  end

  function self:move(id, x, y, screen_w, screen_h)
    screen_w = tonumber(screen_w) or 51
    screen_h = tonumber(screen_h) or 19
    for _, icon in ipairs(self.icons) do
      if icon.id == id then
        local max_x = math.max(1, screen_w - icon_width(icon) + 1)
        local max_y = math.max(1, screen_h - 2)
        icon.x = clamp(x, 1, max_x)
        icon.y = clamp(y, 1, max_y)
        self:save()
        return true
      end
    end
    return false
  end

  function self:at(x, y)
    for _, icon in ipairs(self.icons) do
      local width = icon_width(icon)
      if x >= icon.x and x < icon.x + width and y >= icon.y and y <= icon.y + 1 then
        return icon
      end
    end
    return nil
  end

  self:load()
  return self
end

return desktop_icons
