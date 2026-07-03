local terminal = {}

local function display_path(path)
  if not path or path == "" then
    return "/"
  end
  return "/" .. path
end

local function normalize_path(cwd, input)
  input = input or ""
  if input == "" then
    return cwd or ""
  end
  if string.sub(input, 1, 1) == "/" then
    input = string.sub(input, 2)
    return fs.combine("", input)
  end
  return fs.combine(cwd or "", input)
end

local function split_words(line)
  local result = {}
  for word in string.gmatch(line or "", "%S+") do
    table.insert(result, word)
  end
  return result
end

function terminal.create(api)
  local self = {
    cwd = "",
    input = "",
    lines = {
      "ShadowOS Terminal",
      "Tippe 'help' fuer Befehle.",
    },
  }

  function self:add(line)
    table.insert(self.lines, tostring(line or ""))
    if #self.lines > 100 then
      table.remove(self.lines, 1)
    end
  end

  function self:run_command(line)
    self:add("> " .. line)
    local args = split_words(line)
    local command = args[1]

    if not command then
      return
    end

    if command == "help" then
      self:add("help clear pwd cd ls cat apps open settings files chat")
      self:add("network contacts ping dm packages install remove")
      self:add("plugins backup backups crashes safe recovery dev perf monitors monitor")
      self:add("sysinfo whoami hostname theme lang mcday paint printer appmanager")
      self:add("log exit reboot shutdown")
    elseif command == "clear" then
      self.lines = {}
    elseif command == "pwd" then
      self:add(display_path(self.cwd))
    elseif command == "cd" then
      local target = normalize_path(self.cwd, args[2] or "")
      if fs.exists(target) and fs.isDir(target) then
        self.cwd = target
      else
        self:add("Ordner nicht gefunden.")
      end
    elseif command == "ls" then
      local target = normalize_path(self.cwd, args[2] or "")
      if fs.exists(target) and fs.isDir(target) then
        local items = fs.list(target)
        table.sort(items)
        if #items == 0 then
          self:add("(leer)")
        end
        for _, item in ipairs(items) do
          local path = fs.combine(target, item)
          if fs.isDir(path) then
            self:add(item .. "/")
          else
            self:add(item)
          end
        end
      else
        self:add("Ordner nicht gefunden.")
      end
    elseif command == "cat" then
      local target = normalize_path(self.cwd, args[2] or "")
      if fs.exists(target) and not fs.isDir(target) then
        local handle = fs.open(target, "r")
        if handle then
          local content = handle.readAll() or ""
          handle.close()
          for text in string.gmatch(content .. "\n", "([^\n]*)\n") do
            self:add(text)
          end
        end
      else
        self:add("Datei nicht gefunden.")
      end
    elseif command == "apps" then
      for _, app in ipairs(api.listInstalledApps()) do
        local state = app.active and "aktiv" or "inaktiv"
        self:add(app.id .. " - " .. app.name .. " [" .. state .. "]")
      end
    elseif command == "open" then
      if args[2] then
        api.launchApp(args[2])
      else
        self:add("Nutzung: open <app-id>")
      end
    elseif command == "settings" then
      api.launchApp("settings")
    elseif command == "files" then
      api.launchApp("files")
    elseif command == "chat" then
      api.launchApp("chat")
    elseif command == "notes" then
      api.launchApp("notes")
    elseif command == "calc" then
      api.launchApp("calculator")
    elseif command == "games" then
      api.launchApp("games")
    elseif command == "paint" then
      api.launchApp("paint")
    elseif command == "printer" then
      api.launchApp("printer")
    elseif command == "appmanager" or command == "app-manager" then
      api.launchApp("appmanager")
    elseif command == "network" then
      local action = args[2] or "status"
      if action == "start" then
        local ok, err = api.startNetwork()
        self:add(ok and "Netzwerk gestartet." or tostring(err))
      elseif action == "stop" then
        api.stopNetwork()
        self:add("Netzwerk gestoppt.")
      elseif action == "discover" then
        local ok, err = api.discoverNetwork()
        self:add(ok and "Discovery gesendet." or tostring(err))
      else
        local status = api.getNetworkStatus()
        self:add(status.active and ("online " .. tostring(status.modem_side)) or ("offline " .. tostring(status.last_error or "")))
      end
    elseif command == "contacts" then
      local contacts = api.listContacts()
      if #contacts == 0 then
        self:add("Keine Kontakte.")
      end
      for _, contact in ipairs(contacts) do
        self:add(tostring(contact.id) .. " " .. tostring(contact.nickname) .. " " .. tostring(contact.status))
      end
    elseif command == "ping" then
      if args[2] then
        local ok, err = api.pingContact(args[2])
        self:add(ok and "Ping gesendet." or tostring(err))
      else
        self:add("Nutzung: ping <computer-id>")
      end
    elseif command == "dm" then
      if args[2] and args[3] then
        local body = string.sub(line, #command + #args[2] + 3)
        local ok, err = api.sendDirectMessage(args[2], body)
        self:add(ok and "Direktnachricht gesendet." or ("Lokal gespeichert: " .. tostring(err)))
      else
        self:add("Nutzung: dm <id> <text>")
      end
    elseif command == "packages" then
      for _, package in ipairs(api.listStorePackages()) do
        local state = package.installed and "installiert" or "verfuegbar"
        self:add(package.id .. " - " .. package.name .. " [" .. state .. "]")
      end
    elseif command == "install" then
      if args[2] then
        local ok, err = api.installPackage(args[2])
        self:add(ok and ("Installiert: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: install <package-id>")
      end
    elseif command == "remove" then
      if args[2] then
        local ok, err = api.removePackage(args[2])
        self:add(ok and ("Entfernt: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: remove <package-id>")
      end
    elseif command == "enable" then
      if args[2] then
        local ok, err = api.enableApp(args[2])
        self:add(ok and ("App aktiviert: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: enable <app-id>")
      end
    elseif command == "disable" then
      if args[2] then
        local ok, err = api.disableApp(args[2])
        self:add(ok and ("App deaktiviert: " .. args[2]) or tostring(err))
      else
        self:add("Nutzung: disable <app-id>")
      end
    elseif command == "plugins" then
      for _, plugin in ipairs(api.listPlugins()) do
        local state = plugin.active and "aktiv" or "inaktiv"
        self:add(plugin.id .. " - " .. plugin.name .. " [" .. state .. "]")
      end
    elseif command == "backup" then
      local path = api.createBackup(args[2] or "terminal")
      self:add(path and ("Backup erstellt: " .. path) or "Backup fehlgeschlagen.")
    elseif command == "backups" then
      for _, backup in ipairs(api.listBackups()) do
        self:add(backup.name)
      end
    elseif command == "crashes" then
      for _, crash in ipairs(api.listCrashReports()) do
        self:add(crash.name)
      end
    elseif command == "safe" then
      if args[2] == "on" then
        api.enterSafeMode("terminal")
        self:add("Safe Mode fuer naechsten Start aktiviert.")
      elseif args[2] == "off" then
        api.exitSafeMode()
        self:add("Safe Mode deaktiviert.")
      else
        self:add("Safe Mode: " .. tostring(api.isSafeMode()))
      end
    elseif command == "recovery" then
      for _, option in ipairs(api.listRecoveryOptions()) do
        self:add(option)
      end
    elseif command == "dev" then
      local status = api.getDeveloperStatus()
      self:add("Dev Mode: " .. tostring(status.enabled) .. " Redraws: " .. tostring(status.redraw.draw_count))
    elseif command == "sysinfo" then
      local info = api.getSystemInfo()
      local net = info.network or {}
      self:add("ShadowOS: " .. tostring(info.version) .. " Kanal: " .. tostring(info.update_channel))
      self:add("ID: " .. tostring(info.computer_id or "?") .. " Host: " .. tostring(info.hostname or ""))
      self:add("Uptime: " .. string.format("%.1fs", info.uptime or 0))
      self:add("Speicher frei/gesamt: " .. tostring(info.free_space) .. "/" .. tostring(info.capacity))
      self:add("Prozesse: " .. tostring(#info.processes) .. " Fenster: " .. tostring(#info.windows))
      self:add("Netzwerk: " .. (net.active and "online" or "offline") .. " Rednet: " .. tostring(info.rednet))
      self:add("Speaker: " .. tostring(info.speaker_found) .. " Monitor: " .. tostring(info.monitor_found))
      self:add("Sprache: " .. tostring(info.language) .. " UI: " .. tostring(info.ui_scale) .. " Font: " .. tostring(info.font_style))
      self:add("MC-Datum: " .. tostring(info.minecraft_date_text) .. " Drucker: " .. tostring(info.printer_found))
    elseif command == "perf" then
      local stats = api.getPerformanceStats()
      self:add("Events: " .. tostring(stats.event_count) .. " Draws: " .. tostring(stats.draw_count))
      self:add("Letzter Draw: " .. string.format("%.4f", stats.last_draw_duration))
      self:add("Grund: " .. tostring(stats.last_draw_reason))
    elseif command == "monitors" then
      for _, display in ipairs(api.listMonitors()) do
        local size = ""
        if display.width and display.height then
          size = " " .. tostring(display.width) .. "x" .. tostring(display.height)
        end
        self:add(display.id .. " " .. display.kind .. " " .. display.role .. size)
      end
    elseif command == "monitor" then
      if args[2] and args[3] then
        local ok, err = api.assignMonitor(args[2], args[3])
        self:add(ok and "Monitor-Rolle gespeichert." or tostring(err))
      else
        self:add("Nutzung: monitor <display-id> <rolle>")
      end
    elseif command == "whoami" then
      self:add(tostring(api.getSetting("username")))
    elseif command == "hostname" then
      self:add(tostring(api.getSetting("hostname")))
    elseif command == "theme" then
      if args[2] then
        local ok, err = api.setTheme(args[2])
        self:add(ok and ("Theme gesetzt: " .. args[2]) or tostring(err))
      else
        self:add(tostring(api.getThemeId()))
      end
    elseif command == "lang" then
      if args[2] then
        local ok, err = api.setLanguage(args[2])
        self:add(ok and ("Sprache gesetzt: " .. args[2]) or tostring(err))
      else
        self:add("Sprache: " .. tostring(api.getLanguage()))
        for _, language in ipairs(api.listLanguages()) do
          self:add(language.id .. " - " .. language.name)
        end
      end
    elseif command == "mcday" then
      if args[2] then
        local value = api.setMinecraftDay(tonumber(args[2]) or 0)
        local date = api.getMinecraftDate()
        self:add("MC-Tag: " .. tostring(value) .. " -> " .. tostring(date.text))
      else
        local date = api.getMinecraftDate()
        self:add("MC-Tag: " .. tostring(date.day_index) .. " -> " .. tostring(date.text))
      end
    elseif command == "log" then
      local msg = string.sub(line, 5)
      api.log(msg)
      self:add("Log geschrieben.")
    elseif command == "reboot" then
      api.reboot()
    elseif command == "shutdown" then
      api.shutdown()
    elseif command == "exit" then
      api.exitShadowOS()
    else
      self:add("Unbekannter Befehl: " .. command)
    end
  end

  function self:render(rect)
    local theme = api.getTheme()
    local start = math.max(1, #self.lines - rect.h + 2)
    local y = rect.y
    for index = start, #self.lines do
      term.setCursorPos(rect.x, y)
      term.setTextColor(theme.text)
      term.setBackgroundColor(theme.window)
      term.write(string.sub(self.lines[index], 1, rect.w))
      y = y + 1
      if y >= rect.y + rect.h then
        break
      end
    end

    local prompt = display_path(self.cwd) .. "> " .. self.input
    term.setCursorPos(rect.x, rect.y + rect.h - 1)
    term.setTextColor(theme.accent)
    term.setBackgroundColor(theme.window)
    term.write(string.sub(prompt, 1, rect.w))
    term.setCursorBlink(true)
    term.setCursorPos(math.min(rect.x + #prompt, rect.x + rect.w - 1), rect.y + rect.h - 1)
  end

  function self:handle_event(event, rect)
    if event[1] == "char" then
      self.input = self.input .. event[2]
      return true
    end

    if event[1] == "key" then
      if event[2] == keys.backspace then
        self.input = string.sub(self.input, 1, -2)
        return true
      elseif event[2] == keys.enter then
        local line = self.input
        self.input = ""
        self:run_command(line)
        return true
      end
    elseif event[1] == "mouse_click" and rect and event[4] == rect.y + rect.h - 1 and api.openKeyboard then
      local ok, value = api.openKeyboard("Terminal", self.input)
      if ok then
        self.input = ""
        self:run_command(value or "")
      end
      return true
    end

    return false
  end

  return self
end

return terminal
