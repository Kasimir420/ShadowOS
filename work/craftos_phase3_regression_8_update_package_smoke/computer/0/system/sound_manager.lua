local sound_manager = {}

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

function sound_manager.init(settings, logger)
  local self = {
    settings = settings,
    logger = logger,
    speakers = {},
  }

  function self:scan()
    local speakers = {}
    if peripheral and peripheral.getNames and peripheral.getType and peripheral.wrap then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_kind, kind = pcall(peripheral.getType, name)
        if ok_kind and has_type(kind, "speaker") then
          local ok_wrap, wrapped = pcall(peripheral.wrap, name)
          if ok_wrap and wrapped then
            table.insert(speakers, {
              id = name,
              device = wrapped,
            })
          end
        end
      end
    end
    table.sort(speakers, function(a, b)
      return a.id < b.id
    end)
    self.speakers = speakers
    return self:list()
  end

  function self:list()
    local result = {}
    for _, speaker in ipairs(self.speakers) do
      table.insert(result, {
        id = speaker.id,
      })
    end
    return result
  end

  function self:available()
    if #self.speakers == 0 then
      self:scan()
    end
    return #self.speakers > 0
  end

  function self:volume()
    return clamp(self.settings:get("system_sound_volume"), 0, 3)
  end

  function self:play_note(instrument, pitch)
    if not self:available() then
      return false, "Kein Speaker gefunden."
    end
    local volume = self:volume()
    local played = false
    for _, speaker in ipairs(self.speakers) do
      if speaker.device and speaker.device.playNote then
        local ok = pcall(speaker.device.playNote, instrument, volume, pitch)
        played = played or ok
      elseif speaker.device and speaker.device.playSound then
        local ok = pcall(speaker.device.playSound, "minecraft:block.note_block.pling", volume, 1)
        played = played or ok
      end
    end
    return played
  end

  function self:play(name)
    name = tostring(name or "")
    if name == "boot" then
      if self.settings:get("boot_sound") == false then
        return false, "Boot-Sound deaktiviert."
      end
      self:play_note("bell", 12)
      sleep(0.05)
      return self:play_note("bell", 16)
    elseif name == "shutdown" then
      if self.settings:get("shutdown_sound") == false then
        return false, "Shutdown-Sound deaktiviert."
      end
      self:play_note("bass", 8)
      sleep(0.05)
      return self:play_note("bass", 5)
    elseif name == "lock" then
      if self.settings:get("lock_sound") == false then
        return false, "Lock-Sound deaktiviert."
      end
      return self:play_note("bass", 10)
    elseif name == "unlock" then
      if self.settings:get("unlock_sound") == false then
        return false, "Unlock-Sound deaktiviert."
      end
      return self:play_note("bell", 15)
    elseif name == "print" then
      self:play_note("hat", 12)
      sleep(0.03)
      return self:play_note("bell", 17)
    end
    return false, "Unbekannter Sound."
  end

  function self:boot()
    local ok, err = self:play("boot")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Boot-Sound: " .. tostring(err))
    end
    return ok, err
  end

  function self:shutdown()
    local ok, err = self:play("shutdown")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Shutdown-Sound: " .. tostring(err))
    end
    return ok, err
  end

  function self:lock()
    local ok, err = self:play("lock")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Lock-Sound: " .. tostring(err))
    end
    return ok, err
  end

  function self:unlock()
    local ok, err = self:play("unlock")
    if not ok and self.logger and err ~= "Kein Speaker gefunden." then
      self.logger:info("Unlock-Sound: " .. tostring(err))
    end
    return ok, err
  end

  self:scan()
  return self
end

return sound_manager
