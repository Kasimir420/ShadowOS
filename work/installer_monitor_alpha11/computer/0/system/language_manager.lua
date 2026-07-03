local language_manager = {}

local languages = {
  { id = "de", name = "Deutsch" },
  { id = "en", name = "English" },
  { id = "ru", name = "Русский" },
}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

local function copy_list(source)
  local result = {}
  for _, item in ipairs(source) do
    local copy = {}
    for key, value in pairs(item) do
      copy[key] = value
    end
    table.insert(result, copy)
  end
  return result
end

local function known(id)
  for _, language in ipairs(languages) do
    if language.id == id then
      return true
    end
  end
  return false
end

function language_manager.init(root, settings, logger)
  local self = {
    root = root or "",
    settings = settings,
    logger = logger,
    fallback_id = "de",
    current_id = settings:get("language") or "de",
    fallback = {},
    translations = {},
  }

  function self:load_file(id)
    local path = combine(self.root, fs.combine("data/lang", tostring(id) .. ".lua"))
    if not fs.exists(path) then
      if self.logger then
        self.logger:error("Sprachdatei fehlt: " .. tostring(path))
      end
      return {}
    end
    local ok, data = pcall(dofile, path)
    if ok and type(data) == "table" then
      return data
    end
    if self.logger then
      self.logger:error("Sprachdatei ungueltig: " .. tostring(path))
    end
    return {}
  end

  function self:reload()
    local id = self.settings:get("language") or self.fallback_id
    if not known(id) then
      id = self.fallback_id
      self.settings:set("language", id)
    end
    self.current_id = id
    self.fallback = self:load_file(self.fallback_id)
    self.translations = id == self.fallback_id and self.fallback or self:load_file(id)
    return true
  end

  function self:list()
    return copy_list(languages)
  end

  function self:current()
    return self.current_id
  end

  function self:set(id)
    if not known(id) then
      return false, "Sprache nicht verfuegbar."
    end
    self.settings:set("language", id)
    self:reload()
    return true
  end

  function self:t(key, fallback)
    local value = self.translations[key]
    if value == nil then
      value = self.fallback[key]
    end
    if value == nil then
      value = fallback
    end
    if value == nil then
      value = key
    end
    return tostring(value)
  end

  function self:app_name(app)
    if not app then
      return ""
    end
    return self:t("app." .. tostring(app.id) .. ".name", app.name or app.id)
  end

  function self:app_description(app)
    if not app then
      return ""
    end
    return self:t("app." .. tostring(app.id) .. ".description", app.description or "")
  end

  self:reload()
  return self
end

return language_manager
