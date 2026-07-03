local shadowpaint_pro = {}

function shadowpaint_pro.create(api)
  local self = {
    message = api.t("placeholder.future", "Zukunftsprojekt vorbereitet."),
  }

  function self:render(rect)
    local theme = api.getTheme()
    term.setBackgroundColor(theme.window)
    term.setTextColor(theme.accent)
    term.setCursorPos(rect.x, rect.y)
    term.write(string.sub(api.t("app.shadowpaint_pro.name", "ShadowPaint Pro"), 1, rect.w))
    term.setTextColor(theme.text)
    term.setCursorPos(rect.x, rect.y + 2)
    term.write(string.sub("Geplant: Auswahl, Ebenen, Fuellung, Filter.", 1, rect.w))
    term.setTextColor(theme.muted)
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.write(string.sub(self.message, 1, rect.w))
  end

  function self:handle_event()
    return false
  end

  return self
end

return shadowpaint_pro
