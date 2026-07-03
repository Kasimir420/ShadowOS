local wallpaper_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function wallpaper_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    dir = combine(root or "", "data/wallpapers"),
    cached_path = nil,
    cached_image = nil,
  }

  function self:ensure_dir()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.dir) then
      fs.makeDir(self.dir)
    end
  end

  function self:list()
    self:ensure_dir()
    local result = {}
    for _, file_name in ipairs(fs.list(self.dir)) do
      if string.sub(file_name, -4) == ".nfp" then
        table.insert(result, file_name)
      end
    end
    table.sort(result)
    return result
  end

  function self:get_path()
    local configured = self.settings:get("wallpaper")
    if configured and configured ~= "" then
      local full_path = combine(self.root, configured)
      if fs.exists(full_path) then
        return full_path
      end
    end

    local wallpapers = self:list()
    if wallpapers[1] then
      return fs.combine(self.dir, wallpapers[1])
    end
    return nil
  end

  function self:set(path)
    if not path or path == "" then
      self.settings:set("wallpaper", "")
      self.cached_path = nil
      self.cached_image = nil
      return true
    end

    local full_path = combine(self.root, path)
    if not fs.exists(full_path) then
      return false, "Wallpaper nicht gefunden."
    end
    if string.sub(path, -4) ~= ".nfp" then
      return false, "Nur .nfp-Wallpaper werden unterstuetzt."
    end
    self.settings:set("wallpaper", path)
    self.cached_path = nil
    self.cached_image = nil
    return true
  end

  function self:save_current(name)
    local source = self:get_path()
    if not source or not fs.exists(source) then
      return false, "Kein aktuelles Wallpaper gefunden."
    end
    self:ensure_dir()
    name = tostring(name or "")
    name = string.gsub(name, "[^%w%._%-]", "_")
    if name == "" then
      name = "saved_wallpaper"
    end
    if string.sub(name, -4) ~= ".nfp" then
      name = name .. ".nfp"
    end
    local target = fs.combine(self.dir, name)
    local index = 1
    while fs.exists(target) do
      target = fs.combine(self.dir, string.sub(name, 1, -5) .. "_" .. tostring(index) .. ".nfp")
      index = index + 1
    end
    local input = fs.open(source, "r")
    if not input then
      return false, "Wallpaper konnte nicht gelesen werden."
    end
    local content = input.readAll() or ""
    input.close()
    local output = fs.open(target, "w")
    if not output then
      return false, "Wallpaper konnte nicht gespeichert werden."
    end
    output.write(content)
    output.close()
    return true, "data/wallpapers/" .. fs.getName(target)
  end

  function self:load_image()
    local path = self:get_path()
    if not path then
      self.cached_path = nil
      self.cached_image = nil
      return nil
    end
    if path == self.cached_path and self.cached_image then
      return self.cached_image
    end
    local ok, image = pcall(paintutils.loadImage, path)
    if ok and image then
      self.cached_path = path
      self.cached_image = image
      return image
    end
    if self.logger then
      self.logger:error("Wallpaper konnte nicht geladen werden: " .. tostring(path))
    end
    return nil
  end

  function self:draw(theme)
    local width, height = term.getSize()
    term.setBackgroundColor(theme.background or colors.black)
    term.setTextColor(theme.desktop_text or colors.lightGray)
    term.clear()

    local image = self:load_image()
    if image then
      local img_height = #image
      local img_width = 0
      if image[1] then
        img_width = #image[1]
      end
      local x = math.max(1, math.floor((width - img_width) / 2) + 1)
      local y = math.max(1, math.floor((height - 1 - img_height) / 2) + 1)
      paintutils.drawImage(image, x, y)
    end
  end

  self:ensure_dir()
  return self
end

return wallpaper_manager
