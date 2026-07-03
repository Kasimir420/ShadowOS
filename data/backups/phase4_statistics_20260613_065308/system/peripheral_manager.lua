local peripheral_manager = {}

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

local function normalize_types(kind)
  if type(kind) == "table" then
    local result = {}
    for _, item in ipairs(kind) do
      table.insert(result, tostring(item))
    end
    table.sort(result)
    return result
  end
  if kind == nil then
    return {}
  end
  return { tostring(kind) }
end

local function has_type(types, wanted)
  for _, kind in ipairs(types or {}) do
    if kind == wanted then
      return true
    end
  end
  return false
end

function peripheral_manager.init(logger)
  local self = {
    logger = logger,
    devices = {},
    last_scan = 0,
  }

  function self:scan()
    local devices = {}
    if peripheral and peripheral.getNames and peripheral.getType then
      for _, name in ipairs(peripheral.getNames()) do
        local ok_kind, kind = pcall(peripheral.getType, name)
        if ok_kind then
          local types = normalize_types(kind)
          local device = {
            id = name,
            name = name,
            type = types[1] or "unknown",
            types = types,
            available = true,
          }

          if has_type(types, "monitor") then
            local wrapped = peripheral.wrap(name)
            if wrapped and wrapped.getSize then
              local ok_size, width, height = pcall(wrapped.getSize)
              if ok_size then
                device.width = width
                device.height = height
              end
            end
          end

          table.insert(devices, device)
        elseif self.logger then
          self.logger:error("Peripheral konnte nicht gelesen werden: " .. tostring(name))
        end
      end
    end

    table.sort(devices, function(a, b)
      if a.type == b.type then
        return a.id < b.id
      end
      return a.type < b.type
    end)

    self.devices = devices
    self.last_scan = os.clock()
    return self:list()
  end

  function self:list(kind)
    local result = {}
    for _, device in ipairs(self.devices) do
      if not kind or has_type(device.types, kind) then
        table.insert(result, copy_table(device))
      end
    end
    return result
  end

  function self:refresh()
    return self:scan()
  end

  function self:summary()
    local counts = {}
    for _, device in ipairs(self.devices) do
      for _, kind in ipairs(device.types) do
        counts[kind] = (counts[kind] or 0) + 1
      end
    end
    return {
      total = #self.devices,
      counts = counts,
      last_scan = self.last_scan,
    }
  end

  self:scan()
  return self
end

return peripheral_manager
