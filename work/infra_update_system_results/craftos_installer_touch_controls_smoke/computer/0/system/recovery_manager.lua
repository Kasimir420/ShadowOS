local recovery_manager = {}

local function combine(root, path)
  if root and root ~= "" then
    return fs.combine(root, path)
  end
  return path
end

function recovery_manager.init(root, settings, backups, logger)
  local self = {
    root = root or "",
    settings = settings,
    backups = backups,
    logger = logger,
    path = combine(root or "", "data/recovery_state.cfg"),
    state = {
      safe_mode = false,
      last_action = "normal",
    },
  }

  function self:load()
    if not fs.exists(combine(self.root, "data")) then
      fs.makeDir(combine(self.root, "data"))
    end
    if not fs.exists(self.path) then
      self:save()
      return
    end
    local handle = fs.open(self.path, "r")
    if not handle then
      return
    end
    local content = handle.readAll()
    handle.close()
    local ok, loaded = pcall(textutils.unserialize, content)
    if ok and type(loaded) == "table" then
      self.state = loaded
      self.state.safe_mode = self.state.safe_mode == true
    end
  end

  function self:save()
    local handle = fs.open(self.path, "w")
    if handle then
      handle.write(textutils.serialize(self.state))
      handle.close()
    end
  end

  function self:is_safe_mode()
    return self.state.safe_mode == true
  end

  function self:enter_safe_mode(reason)
    self.state.safe_mode = true
    self.state.last_action = reason or "safe_mode"
    self:save()
    if self.logger then
      self.logger:boot("Safe Mode aktiviert: " .. tostring(reason or "manuell"))
    end
    return true
  end

  function self:exit_safe_mode()
    self.state.safe_mode = false
    self.state.last_action = "normal"
    self:save()
    if self.logger then
      self.logger:boot("Safe Mode deaktiviert.")
    end
    return true
  end

  function self:options()
    return {
      "Normal starten",
      "Safe Mode",
      "Terminal",
      "Logs",
      "Crash Reports",
      "Einstellungen zuruecksetzen",
      "Neustart",
      "Herunterfahren",
    }
  end

  function self:reset_settings()
    self.backups:snapshot("settings_reset", { "data/settings.cfg" })
    if fs.exists(combine(self.root, "data/settings.cfg")) then
      fs.delete(combine(self.root, "data/settings.cfg"))
    end
    if self.logger then
      self.logger:info("Einstellungen fuer Recovery zurueckgesetzt.")
    end
    return true
  end

  self:load()
  return self
end

return recovery_manager
