local minecraft_date = {}

local month_lengths = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function is_leap(year)
  if year % 400 == 0 then
    return true
  end
  if year % 100 == 0 then
    return false
  end
  return year % 4 == 0
end

local function days_in_year(year)
  return is_leap(year) and 366 or 365
end

local function days_in_month(year, month)
  if month == 2 and is_leap(year) then
    return 29
  end
  return month_lengths[month]
end

local function clamp_day(value)
  value = math.floor(tonumber(value) or 0)
  if value < 0 then
    value = 0
  end
  return value
end

function minecraft_date.init(settings)
  local self = {
    settings = settings,
  }

  function self:day()
    return clamp_day(self.settings:get("minecraft_day"))
  end

  function self:set_day(day)
    local value = clamp_day(day)
    self.settings:set("minecraft_day", value)
    return value
  end

  function self:date_for_day(day)
    local remaining = clamp_day(day)
    local year = 2000
    while remaining >= days_in_year(year) do
      remaining = remaining - days_in_year(year)
      year = year + 1
    end

    local month = 1
    while remaining >= days_in_month(year, month) do
      remaining = remaining - days_in_month(year, month)
      month = month + 1
    end

    return {
      day_index = clamp_day(day),
      year = year,
      month = month,
      day = remaining + 1,
    }
  end

  function self:current()
    return self:date_for_day(self:day())
  end

  function self:format(day)
    local date = day ~= nil and self:date_for_day(day) or self:current()
    return string.format("%02d.%02d.%04d", date.day, date.month, date.year)
  end

  return self
end

return minecraft_date
