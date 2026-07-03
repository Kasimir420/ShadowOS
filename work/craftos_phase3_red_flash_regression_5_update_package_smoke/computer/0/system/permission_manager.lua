local permission_manager = {}

local known = {
  filesystem = true,
  network = true,
  settings = true,
  notifications = true,
  shell = true,
  startup = true,
  system = true,
}

function permission_manager.init(logger)
  local self = {
    logger = logger,
    known = known,
  }

  function self:is_known(permission)
    return self.known[permission] == true
  end

  function self:validate(list)
    local result = {}
    local invalid = {}
    if type(list) ~= "table" then
      return result, invalid
    end
    for _, permission in ipairs(list) do
      if self:is_known(permission) then
        table.insert(result, permission)
      else
        table.insert(invalid, permission)
      end
    end
    return result, invalid
  end

  function self:has(app, permission)
    if type(app) ~= "table" or type(app.permissions) ~= "table" then
      return false
    end
    for _, item in ipairs(app.permissions) do
      if item == permission then
        return true
      end
    end
    return false
  end

  function self:list_known()
    local result = {}
    for permission in pairs(self.known) do
      table.insert(result, permission)
    end
    table.sort(result)
    return result
  end

  return self
end

return permission_manager
