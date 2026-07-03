local window_manager = {}

local function clamp(value, min_value, max_value)
  if value < min_value then
    return min_value
  end
  if value > max_value then
    return max_value
  end
  return value
end

function window_manager.init(kernel)
  local ui = kernel:load("system/ui.lua")
  local self = {
    kernel = kernel,
    ui = ui,
    next_id = 1,
    windows = {},
    active_id = nil,
    dragging = nil,
  }

  function self:fit_rect(width, height)
    local screen_w, screen_h = term.getSize()
    local scale = self.kernel.settings:get("ui_scale")
    if scale == "small" then
      width = math.max(24, (width or 40) - 6)
      height = math.max(8, (height or 12) - 2)
    elseif scale == "large" then
      width = (width or 40) + 8
      height = (height or 12) + 3
    end
    width = math.min(width or 40, screen_w)
    height = math.min(height or 12, math.max(3, screen_h - 1))
    local offset = (#self.windows % 4) * 2
    local x = math.floor((screen_w - width) / 2) + 1 + offset
    local y = math.floor((screen_h - 1 - height) / 2) + 1 + offset
    return clamp(x, 1, screen_w), clamp(y, 1, screen_h), width, height
  end

  function self:open(config)
    local x, y, width, height = self:fit_rect(config.width, config.height)
    local pid = self.kernel.process_manager:start(config.title, config.app_id)
    local win = {
      id = self.next_id,
      title = config.title or "Fenster",
      app_id = config.app_id,
      app = config.app,
      process_id = pid,
      x = x,
      y = y,
      w = width,
      h = height,
      normal = { x = x, y = y, w = width, h = height },
      minimized = false,
      maximized = false,
    }
    self.next_id = self.next_id + 1
    table.insert(self.windows, win)
    self.active_id = win.id
    return win
  end

  function self:get(id)
    for _, win in ipairs(self.windows) do
      if win.id == id then
        return win
      end
    end
    return nil
  end

  function self:focus(id)
    if self:get(id) then
      self.active_id = id
      self.kernel.redraw:mark("window_focus")
    end
  end

  function self:close(id)
    for index, win in ipairs(self.windows) do
      if win.id == id then
        self.kernel.process_manager:stop(win.process_id)
        table.remove(self.windows, index)
        if self.active_id == id then
          self.active_id = self.windows[#self.windows] and self.windows[#self.windows].id or nil
        end
        self.kernel.redraw:mark("window_close")
        return true
      end
    end
    return false
  end

  function self:close_all()
    for index = #self.windows, 1, -1 do
      local win = self.windows[index]
      self.kernel.process_manager:stop(win.process_id)
      table.remove(self.windows, index)
    end
    self.active_id = nil
    self.dragging = nil
    self.kernel.redraw:mark("window_close_all")
    return true
  end

  function self:minimize(id)
    local win = self:get(id)
    if win then
      win.minimized = true
      if self.active_id == id then
        self.active_id = nil
      end
      self.kernel.redraw:mark("window_minimize")
      return true
    end
    return false
  end

  function self:restore(id)
    local win = self:get(id)
    if win then
      win.minimized = false
      self.active_id = id
      self.kernel.redraw:mark("window_restore")
      return true
    end
    return false
  end

  function self:toggle_maximize(id)
    local win = self:get(id)
    if not win then
      return false
    end
    local screen_w, screen_h = term.getSize()
    if win.maximized then
      win.x = win.normal.x
      win.y = win.normal.y
      win.w = win.normal.w
      win.h = win.normal.h
      win.maximized = false
    else
      win.normal = { x = win.x, y = win.y, w = win.w, h = win.h }
      win.x = 1
      win.y = 1
      win.w = screen_w
      win.h = math.max(3, screen_h - 1)
      win.maximized = true
    end
    self.active_id = id
    self.kernel.redraw:mark("window_maximize")
    return true
  end

  function self:handle_resize()
    local screen_w, screen_h = term.getSize()
    local max_h = math.max(3, screen_h - 1)
    for _, win in ipairs(self.windows) do
      if win.maximized then
        win.x = 1
        win.y = 1
        win.w = screen_w
        win.h = max_h
      else
        win.w = math.min(win.w, screen_w)
        win.h = math.min(win.h, max_h)
        win.normal.w = math.min(win.normal.w, screen_w)
        win.normal.h = math.min(win.normal.h, max_h)
        win.x = clamp(win.x, 1, math.max(1, screen_w - win.w + 1))
        win.y = clamp(win.y, 1, math.max(1, screen_h - win.h))
        win.normal.x = clamp(win.normal.x, 1, math.max(1, screen_w - win.normal.w + 1))
        win.normal.y = clamp(win.normal.y, 1, math.max(1, screen_h - win.normal.h))
      end
    end
    self.kernel.redraw:mark("term_resize")
  end

  function self:content_rect(win)
    return {
      x = win.x + 1,
      y = win.y + 1,
      w = win.w - 2,
      h = win.h - 2,
    }
  end

  function self:draw()
    for _, win in ipairs(self.windows) do
      if not win.minimized then
        local focused = win.id == self.active_id
        local theme = self.kernel.theme:current()
        self.ui.frame(win.x, win.y, win.w, win.h, win.title, focused, theme)
        local rect = self:content_rect(win)
        if not (win.app and win.app.skip_window_clear == true) then
          self.ui.clear_rect(rect.x, rect.y, rect.w, rect.h, theme.window or colors.black)
        end
        if win.app and win.app.render then
          local ok, err = xpcall(function()
            win.app:render(rect, self.kernel.api)
          end, debug.traceback)
          if not ok then
            self.kernel.process_manager:mark_crashed(win.process_id, err)
            self.kernel.crashes:create({
              module = "window_manager.render",
              app = win.app_id,
              error = err,
              stacktrace = err,
            })
            self.ui.write_at(rect.x, rect.y, "App-Fehler. Siehe Logs.", rect.w, colors.red, colors.black)
          end
        end
      end
    end
  end

  function self:window_at(x, y)
    for index = #self.windows, 1, -1 do
      local win = self.windows[index]
      if not win.minimized and x >= win.x and x < win.x + win.w and y >= win.y and y < win.y + win.h then
        return win
      end
    end
    return nil
  end

  function self:handle_event(event)
    local name = event[1]
    if name == "mouse_click" then
      self.dragging = nil
      local x = event[3]
      local y = event[4]
      local win = self:window_at(x, y)
      if win then
        self:focus(win.id)
        if y == win.y and x == win.x + win.w - 2 then
          self:close(win.id)
          return true
        end
        if y == win.y and x == win.x + win.w - 4 then
          self:minimize(win.id)
          return true
        end
        if y == win.y and x == win.x + win.w - 6 then
          self:toggle_maximize(win.id)
          return true
        end
        if y == win.y and x > win.x and x < win.x + win.w - 6 then
          self.dragging = {
            id = win.id,
            dx = x - win.x,
            dy = y - win.y,
            source = event[5] or "terminal",
          }
          return true
        end
      end
    elseif name == "mouse_drag" and self.dragging then
      local x = event[3]
      local y = event[4]
      local win = self:get(self.dragging.id)
      if win and not win.maximized then
        local screen_w, screen_h = term.getSize()
        win.x = clamp(x - self.dragging.dx, 1, math.max(1, screen_w - win.w + 1))
        win.y = clamp(y - self.dragging.dy, 1, math.max(1, screen_h - win.h))
        self.kernel.redraw:mark("window_drag")
        return true
      end
    elseif name == "mouse_up" then
      self.dragging = nil
    end

    local active = self.active_id and self:get(self.active_id)
    if active and not active.minimized and active.app and active.app.handle_event then
      local rect = self:content_rect(active)
      local ok, handled_or_err = xpcall(function()
        return active.app:handle_event(event, rect, self.kernel.api)
      end, debug.traceback)
      if ok then
        return handled_or_err and true or false
      end
      self.kernel.process_manager:mark_crashed(active.process_id, handled_or_err)
      self.kernel.crashes:create({
        module = "window_manager.handle_event",
        app = active.app_id,
        error = handled_or_err,
        stacktrace = handled_or_err,
      })
      return true
    end

    return false
  end

  function self:list()
    return self.windows
  end

  function self:has_dragging_from(source)
    return self.dragging ~= nil and self.dragging.source == (source or "terminal")
  end

  function self:release_drag()
    self.dragging = nil
  end

  return self
end

return window_manager
