local theme_manager = {}

local default_themes = {
  shadow_dark = {
    id = "shadow_dark",
    name = "ShadowOS Dark",
    background = colors.black,
    desktop_text = colors.lightGray,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.blue,
    title_inactive = colors.gray,
    border = colors.cyan,
    border_inactive = colors.gray,
    text = colors.lightGray,
    muted = colors.gray,
    accent = colors.cyan,
    taskbar = colors.gray,
    taskbar_active = colors.blue,
    menu = colors.gray,
    notification = colors.blue,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
  kali_inspired = {
    id = "kali_inspired",
    name = "Kali Inspired",
    background = colors.black,
    desktop_text = colors.lightBlue,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.cyan,
    title_inactive = colors.blue,
    border = colors.lightBlue,
    border_inactive = colors.gray,
    text = colors.white,
    muted = colors.lightGray,
    accent = colors.cyan,
    taskbar = colors.blue,
    taskbar_active = colors.cyan,
    menu = colors.blue,
    notification = colors.cyan,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
  matrix = {
    id = "matrix",
    name = "Matrix",
    background = colors.black,
    desktop_text = colors.lime,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.green,
    title_inactive = colors.gray,
    border = colors.lime,
    border_inactive = colors.green,
    text = colors.lime,
    muted = colors.green,
    accent = colors.lime,
    taskbar = colors.green,
    taskbar_active = colors.lime,
    menu = colors.green,
    notification = colors.green,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
  retro = {
    id = "retro",
    name = "Retro",
    background = colors.blue,
    desktop_text = colors.white,
    window = colors.black,
    window_inactive = colors.gray,
    title = colors.brown,
    title_inactive = colors.gray,
    border = colors.orange,
    border_inactive = colors.gray,
    text = colors.white,
    muted = colors.lightGray,
    accent = colors.orange,
    taskbar = colors.brown,
    taskbar_active = colors.orange,
    menu = colors.brown,
    notification = colors.orange,
    warning = colors.yellow,
    error = colors.red,
    success = colors.lime,
  },
}

local order = {
  "shadow_dark",
  "kali_inspired",
  "matrix",
  "retro",
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_table(source)
  local result = {}
  for key, value in pairs(source) do
    result[key] = value
  end
  return result
end

function theme_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    themes = {},
    order = order,
    dir = combine(root or "", "data/themes"),
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:write_default_files()
    self:ensure_dir()
    for id, theme in pairs(default_themes) do
      local path = fs.combine(self.dir, id .. ".cfg")
      if not fs.exists(path) then
        local handle = fs.open(path, "w")
        if handle then
          handle.write(textutils.serialize(theme))
          handle.close()
        end
      end
    end
  end

  function self:load()
    self.themes = {}
    for id, theme in pairs(default_themes) do
      self.themes[id] = copy_table(theme)
    end
    self:write_default_files()

    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".cfg" then
        local path = fs.combine(self.dir, file_name)
        local handle = fs.open(path, "r")
        if handle then
          local content = handle.readAll()
          handle.close()
          local ok, loaded = pcall(textutils.unserialize, content)
          if ok and type(loaded) == "table" and loaded.id then
            self.themes[loaded.id] = loaded
          elseif self.logger then
            self.logger:error("Theme ungueltig: " .. tostring(file_name))
          end
        end
      end
    end
  end

  function self:get(id)
    id = id or self.settings:get("theme")
    return self.themes[id] or self.themes.shadow_dark
  end

  function self:current()
    return self:get(self.settings:get("theme"))
  end

  function self:list()
    local result = {}
    for _, id in ipairs(self.order) do
      if self.themes[id] then
        table.insert(result, {
          id = id,
          name = self.themes[id].name or id,
        })
      end
    end
    return result
  end

  function self:next_id()
    local current = self.settings:get("theme")
    for index, id in ipairs(self.order) do
      if id == current then
        return self.order[index % #self.order + 1]
      end
    end
    return self.order[1]
  end

  function self:set(id)
    if not self.themes[id] then
      return false, "Theme nicht gefunden: " .. tostring(id)
    end
    self.settings:set("theme", id)
    if self.logger then
      self.logger:info("Theme gesetzt: " .. id)
    end
    return true
  end

  self:load()
  return self
end

return theme_manager
