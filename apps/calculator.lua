local calculator = {}

local function tokenize(input)
  local tokens = {}
  local index = 1
  while index <= #input do
    local char = string.sub(input, index, index)
    if string.match(char, "%s") then
      index = index + 1
    elseif string.match(char, "[%d%.]") then
      local start = index
      index = index + 1
      while index <= #input and string.match(string.sub(input, index, index), "[%d%.]") do
        index = index + 1
      end
      table.insert(tokens, {
        kind = "number",
        value = tonumber(string.sub(input, start, index - 1)),
      })
    elseif string.find("+-*/()", char, 1, true) then
      table.insert(tokens, {
        kind = char,
      })
      index = index + 1
    else
      return nil, "Ungueltiges Zeichen: " .. char
    end
  end
  return tokens
end

local function evaluate(input)
  local tokens, err = tokenize(input)
  if not tokens then
    return nil, err
  end
  local position = 1

  local parse_expr
  local parse_term
  local parse_factor

  local function current()
    return tokens[position]
  end

  local function consume(kind)
    if current() and current().kind == kind then
      position = position + 1
      return true
    end
    return false
  end

  function parse_factor()
    local token = current()
    if not token then
      return nil, "Zahl erwartet."
    end
    if consume("+") then
      return parse_factor()
    end
    if consume("-") then
      local value, factor_err = parse_factor()
      if value == nil then
        return nil, factor_err
      end
      return -value
    end
    if token.kind == "number" then
      position = position + 1
      if token.value == nil then
        return nil, "Ungueltige Zahl."
      end
      return token.value
    end
    if consume("(") then
      local value, expr_err = parse_expr()
      if value == nil then
        return nil, expr_err
      end
      if not consume(")") then
        return nil, "Schliessende Klammer fehlt."
      end
      return value
    end
    return nil, "Zahl oder Klammer erwartet."
  end

  function parse_term()
    local value, factor_err = parse_factor()
    if value == nil then
      return nil, factor_err
    end
    while current() and (current().kind == "*" or current().kind == "/") do
      local op = current().kind
      position = position + 1
      local rhs, rhs_err = parse_factor()
      if rhs == nil then
        return nil, rhs_err
      end
      if op == "*" then
        value = value * rhs
      else
        if rhs == 0 then
          return nil, "Division durch 0."
        end
        value = value / rhs
      end
    end
    return value
  end

  function parse_expr()
    local value, term_err = parse_term()
    if value == nil then
      return nil, term_err
    end
    while current() and (current().kind == "+" or current().kind == "-") do
      local op = current().kind
      position = position + 1
      local rhs, rhs_err = parse_term()
      if rhs == nil then
        return nil, rhs_err
      end
      if op == "+" then
        value = value + rhs
      else
        value = value - rhs
      end
    end
    return value
  end

  local value, parse_err = parse_expr()
  if value == nil then
    return nil, parse_err
  end
  if position <= #tokens then
    return nil, "Unerwarteter Ausdruck."
  end
  return value
end

function calculator.create(api)
  local self = {
    input = "",
    result = "",
    message = "Grundrechenarten: + - * / und Klammern.",
  }

  function self:calculate()
    local value, err = evaluate(self.input)
    if value == nil then
      self.result = "Fehler: " .. tostring(err)
    else
      self.result = tostring(value)
    end
    return true
  end

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub("Rechner", 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Eingabe: " .. self.input, 1, rect.w))
    term.setCursorPos(rect.x, rect.y + 4)
    term.write(string.sub("Ergebnis: " .. self.result, 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 2)
    term.write(string.sub("Enter berechnet, C loescht, Backspace korrigiert", 1, rect.w))
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event(event, rect)
    if event[1] == "char" then
      local char = event[2]
      if string.find("0123456789.+-*/() ", char, 1, true) then
        self.input = self.input .. char
        return true
      end
      self.message = "Zeichen nicht erlaubt."
      return true
    elseif event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        return self:calculate()
      elseif event[2] == keys.c then
        self.input = ""
        self.result = ""
        self.message = "Geloescht."
        return true
      end
    elseif event[1] == "mouse_click" and rect and event[4] == rect.y + 2 and api.openKeyboard then
      local ok, value = api.openKeyboard("Rechner", self.input)
      if ok then
        self.input = value or ""
        return self:calculate()
      end
      return true
    end
    return false
  end

  return self
end

return calculator
