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
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_icons()
  local result = {}
  for _, icon in ipairs(default_icons) do
    local item = {}
    for key, value in pairs(icon) do
      item[key] = value
    end
    table.insert(result, item)
  end
  return result
end

function desktop_icons.init(root, logger)
  local self = {
    root = root or "",
    logger = logger,
    path = combine(root or "", "data/desktop_icons.cfg"),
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
      self.icons = loaded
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

  function self:list()
    return self.icons
  end

  function self:add(icon)
    table.insert(self.icons, icon)
    self:save()
  end

  function self:remove(id)
    for index = #self.icons, 1, -1 do
      if self.icons[index].id == id then
        table.remove(self.icons, index)
      end
    end
    self:save()
  end

  function self:move(id, x, y)
    for _, icon in ipairs(self.icons) do
      if icon.id == id then
        icon.x = math.max(1, x)
        icon.y = math.max(1, y)
        self:save()
        return true
      end
    end
    return false
  end

  function self:at(x, y)
    for _, icon in ipairs(self.icons) do
      local width = math.max(8, #icon.label)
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
