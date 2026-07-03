local ui = {}

function ui.set_colors(fg, bg)
  if bg then
    term.setBackgroundColor(bg)
  end
  if fg then
    term.setTextColor(fg)
  end
end

function ui.pad(text, width)
  text = tostring(text or "")
  if width and #text > width then
    if width <= 1 then
      return string.sub(text, 1, width)
    end
    return string.sub(text, 1, width - 1) .. "~"
  end
  if not width then
    return text
  end
  return text .. string.rep(" ", math.max(0, width - #text))
end

function ui.write_at(x, y, text, width, fg, bg)
  local max_w, max_h = term.getSize()
  if y < 1 or y > max_h or x > max_w then
    return
  end
  if x < 1 then
    local trim = 2 - x
    text = string.sub(tostring(text or ""), trim)
    x = 1
  end
  if width then
    width = math.min(width, max_w - x + 1)
    if width <= 0 then
      return
    end
    text = ui.pad(text, width)
  end
  ui.set_colors(fg, bg)
  term.setCursorPos(x, y)
  term.write(text)
end

function ui.clear_rect(x, y, width, height, bg)
  if width <= 0 or height <= 0 then
    return
  end
  ui.set_colors(colors.white, bg or colors.black)
  for row = 0, height - 1 do
    ui.write_at(x, y + row, "", width, colors.white, bg or colors.black)
  end
end

function ui.frame(x, y, width, height, title, focused, theme)
  if width < 4 or height < 3 then
    return
  end

  theme = theme or {}
  local border = focused and (theme.border or colors.cyan) or (theme.border_inactive or colors.gray)
  local title_bg = focused and (theme.title or colors.blue) or (theme.title_inactive or colors.gray)
  local title_fg = theme.text or colors.white
  local body_bg = theme.window or colors.black
  local inactive_bg = theme.window_inactive or colors.gray

  ui.write_at(x, y, "+" .. string.rep("-", width - 2) .. "+", width, title_fg, title_bg)
  for row = 1, height - 2 do
    ui.write_at(x, y + row, "|", 1, border, body_bg)
    ui.write_at(x + width - 1, y + row, "|", 1, border, body_bg)
  end
  ui.write_at(x, y + height - 1, "+" .. string.rep("-", width - 2) .. "+", width, border, body_bg)

  local label = " " .. tostring(title or "Fenster") .. " "
  ui.write_at(x + 1, y, label, math.max(1, width - 8), title_fg, title_bg)
  ui.write_at(x + width - 6, y, "^", 1, title_fg, focused and title_bg or inactive_bg)
  ui.write_at(x + width - 4, y, "_", 1, title_fg, focused and title_bg or inactive_bg)
  ui.write_at(x + width - 2, y, "x", 1, title_fg, focused and title_bg or inactive_bg)
end

return ui
