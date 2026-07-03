local snake = {}

local dirs = {
  up = { x = 0, y = -1 },
  down = { x = 0, y = 1 },
  left = { x = -1, y = 0 },
  right = { x = 1, y = 0 },
}

local function same(a, b)
  return a.x == b.x and a.y == b.y
end

function snake.create(api)
  local self = {
    board_w = 20,
    board_h = 10,
    direction = "right",
    next_direction = "right",
    body = {},
    food = { x = 8, y = 5 },
    score = 0,
    game_over = false,
    timer = nil,
  }

  function self:on_snake(x, y)
    for _, segment in ipairs(self.body) do
      if segment.x == x and segment.y == y then
        return true
      end
    end
    return false
  end

  function self:place_food()
    for _ = 1, 200 do
      local x = math.random(1, self.board_w)
      local y = math.random(1, self.board_h)
      if not self:on_snake(x, y) then
        self.food = { x = x, y = y }
        return
      end
    end
    self.food = { x = 1, y = 1 }
  end

  function self:reset()
    self.direction = "right"
    self.next_direction = "right"
    self.body = {
      { x = 5, y = 5 },
      { x = 4, y = 5 },
      { x = 3, y = 5 },
    }
    self.score = 0
    self.game_over = false
    self:place_food()
    self.timer = os.startTimer(0.25)
  end

  function self:step()
    if self.game_over then
      return
    end
    local current = dirs[self.direction]
    local wanted = dirs[self.next_direction]
    if not same({ x = current.x + wanted.x, y = current.y + wanted.y }, { x = 0, y = 0 }) then
      self.direction = self.next_direction
    end

    local dir = dirs[self.direction]
    local head = self.body[1]
    local next_head = { x = head.x + dir.x, y = head.y + dir.y }
    if next_head.x < 1 or next_head.x > self.board_w or next_head.y < 1 or next_head.y > self.board_h or self:on_snake(next_head.x, next_head.y) then
      self.game_over = true
      return
    end
    table.insert(self.body, 1, next_head)
    if next_head.x == self.food.x and next_head.y == self.food.y then
      self.score = self.score + 1
      self:place_food()
    else
      table.remove(self.body)
    end
  end

  function self:draw_cell(x, y, color)
    term.setBackgroundColor(color)
    term.setCursorPos(x, y)
    term.write(" ")
  end

  function self:render(rect)
    local theme = api.getTheme()
    self.board_w = math.max(8, math.min(24, rect.w - 2))
    self.board_h = math.max(6, math.min(14, rect.h - 4))
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("snake.title", "Snake") .. " - " .. api.t("snake.score", "Punkte") .. ": " .. tostring(self.score), 1, rect.w))

    local ox = rect.x
    local oy = rect.y + 2
    for y = 1, self.board_h do
      for x = 1, self.board_w do
        self:draw_cell(ox + x - 1, oy + y - 1, colors.gray)
      end
    end
    self:draw_cell(ox + self.food.x - 1, oy + self.food.y - 1, colors.red)
    for index, segment in ipairs(self.body) do
      local color = index == 1 and colors.lime or colors.green
      if segment.x <= self.board_w and segment.y <= self.board_h then
        self:draw_cell(ox + segment.x - 1, oy + segment.y - 1, color)
      end
    end

    term.setBackgroundColor(theme.window)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(self.game_over and theme.error or theme.muted)
    local message = self.game_over and api.t("snake.game_over", "Game Over - R/Enter fuer Neustart") or "WASD/Pfeile steuern"
    term.write(string.sub(message, 1, rect.w))
  end

  function self:handle_event(event)
    if event[1] == "timer" and event[2] == self.timer then
      self:step()
      self.timer = os.startTimer(0.25)
      return true
    elseif event[1] == "key" then
      local key = event[2]
      if key == keys.up or key == keys.w then
        self.next_direction = "up"
        return true
      elseif key == keys.down or key == keys.s then
        self.next_direction = "down"
        return true
      elseif key == keys.left or key == keys.a then
        self.next_direction = "left"
        return true
      elseif key == keys.right or key == keys.d then
        self.next_direction = "right"
        return true
      elseif key == keys.r or key == keys.enter then
        self:reset()
        return true
      end
    end
    return false
  end

  self:reset()
  return self
end

return snake
