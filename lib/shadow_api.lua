local shadow_api = {}

function shadow_api.create(kernel)
  local api = {}

  local function arrange_desktop_if_needed()
    if kernel.settings:get("desktop_auto_arrange") ~= false then
      local width, height = term.getSize()
      kernel.desktop_icons:arrange(width, height, kernel.settings:get("desktop_icon_spacing"))
    end
  end

  local function safe_snapshot(reason, paths)
    if not kernel.backups or not kernel.backups.snapshot then
      return nil, "Backup-System nicht verfuegbar."
    end
    local ok, path_or_err, err = pcall(function()
      return kernel.backups:snapshot(reason, paths)
    end)
    if ok then
      return path_or_err, err
    end
    if kernel.logger and kernel.logger.error then
      pcall(function()
        kernel.logger:error("Snapshot uebersprungen: " .. tostring(path_or_err))
      end)
    end
    return nil, tostring(path_or_err)
  end

  local function invalidate_statistics()
    if kernel.statistics then
      kernel.statistics.cache = nil
      kernel.statistics.cache_at = 0
    end
  end

  function api.log(message)
    kernel.logger:info(message)
  end

  function api.notify(message)
    kernel.notifications:add(message)
    kernel.redraw:mark("notification")
    kernel.bus:broadcast("notification:new", {
      message = message,
    })
  end

  function api.openWindow(app_id)
    return kernel:launch_app(app_id)
  end

  function api.closeWindow(window_id)
    return kernel.window_manager:close(window_id)
  end

  function api.getTheme()
    return kernel.theme:current()
  end

  function api.getThemeId()
    return kernel.settings:get("theme")
  end

  function api.listThemes()
    return kernel.theme:list()
  end

  function api.setTheme(theme_id)
    safe_snapshot("theme_change")
    local ok, err = kernel.theme:set(theme_id)
    if ok then
      kernel.redraw:mark("theme")
    end
    return ok, err
  end

  function api.nextTheme()
    return api.setTheme(kernel.theme:next_id())
  end

  function api.getWallpaper()
    return kernel.settings:get("wallpaper")
  end

  function api.listWallpapers()
    return kernel.wallpaper:list()
  end

  function api.setWallpaper(path)
    safe_snapshot("wallpaper_change")
    local ok, err = kernel.wallpaper:set(path)
    if ok then
      kernel.redraw:mark("wallpaper")
    end
    return ok, err
  end

  function api.resetWallpaper()
    return api.setWallpaper("data/wallpapers/shadowos.nfp")
  end

  function api.saveCurrentWallpaper(name)
    local ok, path_or_err = kernel.wallpaper:save_current(name)
    if ok then
      kernel.redraw:mark("wallpaper_saved")
    end
    return ok, path_or_err
  end

  function api.t(key, fallback)
    return kernel.language:t(key, fallback)
  end

  function api.getLanguage()
    return kernel.language:current()
  end

  function api.listLanguages()
    return kernel.language:list()
  end

  function api.setLanguage(language_id)
    local ok, err = kernel.language:set(language_id)
    if ok then
      kernel.redraw:mark("language")
      kernel.bus:broadcast("language:changed", {
        language = language_id,
      })
    end
    return ok, err
  end

  function api.getSystemInfo()
    return kernel:system_info()
  end

  function api.getStatistics()
    if kernel.statistics and kernel.statistics.collect then
      return kernel.statistics:collect()
    end
    return {}
  end

  function api.getStorageInfo()
    if kernel.statistics and kernel.statistics.storage then
      return kernel.statistics:storage()
    end
    return {}
  end

  function api.getChangelogSummary()
    if kernel.changelog and kernel.changelog.summary then
      return kernel.changelog:summary()
    end
    return {}
  end

  function api.listChangelogReleases()
    if kernel.changelog and kernel.changelog.releases then
      return kernel.changelog:releases()
    end
    return {}
  end

  function api.listUpdateHistory()
    if kernel.changelog and kernel.changelog.updates then
      return kernel.changelog:updates()
    end
    return {}
  end

  function api.hasPendingWhatsNew()
    return kernel.changelog and kernel.changelog.has_pending_whats_new and kernel.changelog:has_pending_whats_new() or false
  end

  function api.acknowledgeWhatsNew()
    if kernel.changelog and kernel.changelog.acknowledge_whats_new then
      return kernel.changelog:acknowledge_whats_new()
    end
    return false
  end

  function api.getStorageWarning(percent)
    if kernel.statistics and kernel.statistics.warning_for_percent then
      return kernel.statistics:warning_for_percent(percent)
    end
    return nil
  end

  function api.previewBootAnimation()
    if kernel.animations and kernel.animations.boot then
      kernel.animations:boot(kernel.name, kernel.settings:get("boot_animation_duration"))
      kernel.redraw:mark("boot_preview")
      return true
    end
    return false
  end

  function api.playSystemSound(name)
    return kernel.sounds:play(name)
  end

  function api.listDesktopIcons()
    return kernel.desktop_icons:list()
  end

  function api.isAppOnDesktop(app_id)
    return kernel.desktop_icons:has(app_id)
  end

  function api.showAppOnDesktop(app_id)
    local app = kernel.app_manager:get(app_id)
    local ok = kernel.desktop_icons:show_app(app)
    if ok then
      arrange_desktop_if_needed()
      kernel.redraw:mark("desktop_icon")
    end
    return ok
  end

  function api.hideAppFromDesktop(app_id)
    local ok = kernel.desktop_icons:remove(app_id)
    if ok then
      arrange_desktop_if_needed()
      kernel.redraw:mark("desktop_icon")
    end
    return ok
  end

  function api.moveDesktopIcon(id, x, y)
    local width, height = term.getSize()
    local ok = kernel.desktop_icons:move(id, x, y, width, height)
    if ok then
      kernel.redraw:mark("desktop_icon")
    end
    return ok
  end

  function api.saveDesktopLayout()
    local ok = kernel.desktop_icons:save_layout({
      desktop_auto_arrange = kernel.settings:get("desktop_auto_arrange"),
      desktop_icon_spacing = kernel.settings:get("desktop_icon_spacing"),
      desktop_edit_mode = kernel.settings:get("desktop_edit_mode"),
    })
    if ok then
      kernel.redraw:mark("desktop_save")
    end
    return ok
  end

  function api.loadDesktopLayout()
    local ok, config_or_err = kernel.desktop_icons:load_layout()
    if ok and type(config_or_err) == "table" then
      if config_or_err.desktop_auto_arrange ~= nil then
        kernel.settings:set("desktop_auto_arrange", config_or_err.desktop_auto_arrange)
      end
      if config_or_err.desktop_icon_spacing ~= nil then
        kernel.settings:set("desktop_icon_spacing", config_or_err.desktop_icon_spacing)
      end
      if config_or_err.desktop_edit_mode ~= nil then
        kernel.settings:set("desktop_edit_mode", config_or_err.desktop_edit_mode)
      end
    end
    if ok then
      kernel.redraw:mark("desktop_load")
    end
    return ok, config_or_err
  end

  function api.arrangeDesktopIcons()
    local width, height = term.getSize()
    local ok = kernel.desktop_icons:arrange(width, height, kernel.settings:get("desktop_icon_spacing"))
    kernel.redraw:mark("desktop_arrange")
    return ok
  end

  function api.resetDesktopIcons()
    local ok = kernel.desktop_icons:reset()
    arrange_desktop_if_needed()
    kernel.redraw:mark("desktop_reset")
    return ok
  end

  function api.listNotifications()
    return kernel.notifications:list_history()
  end

  function api.getRedrawStats()
    return kernel.redraw:stats()
  end

  function api.getPerformanceStats()
    return kernel.performance:stats()
  end

  function api.listMonitors()
    return kernel.monitors:list()
  end

  function api.listPeripherals(kind)
    return kernel.peripherals:list(kind)
  end

  function api.listPrinters()
    return kernel.printers:list()
  end

  function api.refreshPrinters()
    return kernel.printers:scan()
  end

  function api.getPrinterStatus()
    return kernel.printers:status()
  end

  function api.setDefaultPrinter(printer_id)
    local ok, err = kernel.printers:set_default(printer_id)
    kernel.redraw:mark("printer")
    return ok, err
  end

  function api.printText(text, title, printer_id)
    local ok, err = kernel.printers:print_text(text, title, printer_id)
    kernel.redraw:mark("printer")
    return ok, err
  end

  function api.printFile(path, printer_id)
    local ok, err = kernel.printers:print_file(path, printer_id)
    kernel.redraw:mark("printer")
    return ok, err
  end

  function api.listSpeakers()
    return kernel.sounds:list()
  end

  function api.refreshPeripherals()
    kernel.peripherals:refresh()
    kernel.monitors:refresh()
    kernel.sounds:scan()
    kernel.printers:scan()
    return kernel.peripherals:list()
  end

  function api.getPeripheralSummary()
    return kernel.peripherals:summary()
  end

  function api.refreshMonitors()
    return kernel.monitors:refresh()
  end

  function api.assignMonitor(display_id, role)
    return kernel.monitors:assign(display_id, role)
  end

  function api.nextMonitorRole(display_id)
    return kernel.monitors:next_role(display_id)
  end

  function api.getMonitorLayout()
    return kernel.monitors:layout()
  end

  function api.getSettings()
    return kernel.settings:all()
  end

  function api.getSetting(key)
    return kernel.settings:get(key)
  end

  function api.setSetting(key, value)
    kernel.settings:set(key, value)
    kernel.redraw:mark("settings")
  end

  function api.listScreensavers()
    return kernel.screensavers:list()
  end

  function api.getScreensaver()
    return kernel.screensavers:current()
  end

  function api.setScreensaver(id)
    local ok, err = kernel.screensavers:set(id)
    kernel.redraw:mark("screensaver")
    return ok, err
  end

  function api.toggleScreensaver()
    local value = kernel.screensavers:toggle()
    kernel.redraw:mark("screensaver")
    return value
  end

  function api.previewScreensaver()
    if kernel.screensavers then
      kernel.screensavers:draw("Vorschau")
      kernel.redraw:mark("screensaver_preview")
      return true
    end
    return false
  end

  function api.lock()
    return kernel:request_lock()
  end

  function api.openKeyboard(title, initial)
    if kernel.keyboard and kernel.keyboard.input then
      return kernel.keyboard:input(title, initial)
    end
    return false, initial
  end

  function api.sendNetwork(target, payload)
    return kernel.network:send(target, "direct_message", payload)
  end

  function api.getNetworkStatus()
    return kernel.network:status()
  end

  function api.startNetwork(side)
    local ok, err = kernel.network:start(side)
    kernel.redraw:mark("network_start")
    return ok, err
  end

  function api.stopNetwork()
    kernel.network:stop()
    kernel.redraw:mark("network_stop")
  end

  function api.discoverNetwork()
    return kernel.network:discover()
  end

  function api.pingContact(contact_id)
    return kernel.network:ping(tonumber(contact_id))
  end

  function api.listContacts()
    return kernel.contacts:list()
  end

  function api.searchContacts(query)
    return kernel.contacts:search(query)
  end

  function api.getContact(contact_id)
    return kernel.contacts:get(contact_id)
  end

  function api.createContact(profile)
    local contact, err = kernel.contacts:create(profile)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("contact_create")
    return contact, err
  end

  function api.updateContact(contact_id, profile)
    local contact, err = kernel.contacts:save_contact(contact_id, profile)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("contact_update")
    return contact, err
  end

  function api.deleteContact(contact_id)
    local ok, err = kernel.contacts:delete(contact_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("contact_delete")
    return ok, err
  end

  function api.listContactTags()
    return kernel.contacts:tags()
  end

  function api.getShadowNetSummary()
    return kernel.shadownet and kernel.shadownet:summary() or {}
  end

  function api.getShadowNetModels()
    return kernel.shadownet and kernel.shadownet:models() or {}
  end

  function api.listShadowNetProfiles()
    return kernel.shadownet and kernel.shadownet:list("profiles") or {}
  end

  function api.listShadowNetCompanies()
    return kernel.shadownet and kernel.shadownet:list("companies") or {}
  end

  function api.getShadowNetCompany(company_id)
    return kernel.shadownet and kernel.shadownet:get("companies", company_id) or nil
  end

  function api.listShadowNetFactions()
    return kernel.shadownet and kernel.shadownet:list("factions") or {}
  end

  function api.getShadowNetFaction(faction_id)
    return kernel.shadownet and kernel.shadownet:get("factions", faction_id) or nil
  end

  function api.listShadowNetMessages()
    return kernel.shadownet and kernel.shadownet:list("messages") or {}
  end

  function api.getShadowNetMessage(message_id)
    return kernel.shadownet and kernel.shadownet:get("messages", message_id) or nil
  end

  function api.getShadowNetPermissions()
    return kernel.shadownet and kernel.shadownet:permissions() or {}
  end

  function api.getShadowNetCompanyRoles()
    local models = api.getShadowNetModels()
    return models.company_roles or {}
  end

  function api.getShadowNetFactionRanks()
    local models = api.getShadowNetModels()
    return models.faction_ranks or {}
  end

  local function save_shadownet(kind, payload)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local item, err = kernel.shadownet:upsert(kind, payload)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_" .. tostring(kind))
    return item, err
  end

  function api.saveShadowNetProfile(profile)
    return save_shadownet("profiles", profile)
  end

  function api.saveShadowNetCompany(company)
    return save_shadownet("companies", company)
  end

  function api.saveShadowNetFaction(faction)
    return save_shadownet("factions", faction)
  end

  function api.saveShadowNetMessage(message)
    return save_shadownet("messages", message)
  end

  function api.deleteShadowNetMessage(message_id)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local ok, err = kernel.shadownet:delete("messages", message_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_messages")
    return ok, err
  end

  function api.deleteShadowNetCompany(company_id)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local ok, err = kernel.shadownet:delete("companies", company_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_companies")
    return ok, err
  end

  function api.deleteShadowNetFaction(faction_id)
    if not kernel.shadownet then
      return false, "ShadowNet-Infrastruktur nicht geladen."
    end
    local ok, err = kernel.shadownet:delete("factions", faction_id)
    if kernel.statistics then
      kernel.statistics.cache = nil
    end
    kernel.redraw:mark("shadownet_factions")
    return ok, err
  end

  function api.sendDirectMessage(contact_id, text)
    local ok, err = kernel.network:send_direct(tonumber(contact_id), text)
    kernel.redraw:mark("chat_send")
    return ok, err
  end

  function api.sendGroupMessage(room, text)
    local ok, err = kernel.network:send_group(room, text)
    kernel.redraw:mark("chat_send")
    return ok, err
  end

  function api.getDirectChatHistory(contact_id)
    return kernel.chat_history:list_direct(contact_id)
  end

  function api.getGroupChatHistory(room)
    return kernel.chat_history:list_group(room)
  end

  function api.getAllChatHistory()
    return kernel.chat_history:all()
  end

  function api.listInstalledApps()
    return kernel.app_manager:list(true)
  end

  function api.searchApps(query, category, include_disabled)
    return kernel.app_manager:search(query, category, include_disabled ~= false)
  end

  function api.listAppCategories()
    return kernel.app_manager:categories()
  end

  function api.getAppMetadata(app_id)
    return kernel.app_manager:get(app_id)
  end

  function api.enableApp(app_id)
    local ok, err = kernel.app_manager:enable(app_id)
    if ok then
      arrange_desktop_if_needed()
    end
    kernel.redraw:mark("app_state")
    return ok, err
  end

  function api.disableApp(app_id)
    local ok, err = kernel.app_manager:disable(app_id)
    if ok then
      kernel.desktop_icons:remove(app_id)
      arrange_desktop_if_needed()
    end
    kernel.redraw:mark("app_state")
    return ok, err
  end

  function api.hasPermission(app_id, permission)
    return kernel.app_manager:has_permission(app_id, permission)
  end

  function api.listKnownPermissions()
    return kernel.permissions:list_known()
  end

  function api.listStorePackages()
    return kernel.package_manager:list_store()
  end

  function api.listInstalledPackages()
    return kernel.package_manager:list_installed()
  end

  function api.installPackage(package_id)
    safe_snapshot("package_install_" .. tostring(package_id))
    local ok, err = kernel.package_manager:install(package_id)
    kernel.redraw:mark("package_install")
    if ok then
      api.notify("Package installiert: " .. tostring(package_id))
    end
    return ok, err
  end

  function api.removePackage(package_id)
    safe_snapshot("package_remove_" .. tostring(package_id))
    local ok, err = kernel.package_manager:remove(package_id)
    kernel.redraw:mark("package_remove")
    if ok then
      api.notify("Package entfernt: " .. tostring(package_id))
    end
    return ok, err
  end

  function api.listPlugins()
    return kernel.plugins:list()
  end

  function api.enablePlugin(plugin_id)
    safe_snapshot("plugin_enable_" .. tostring(plugin_id))
    local ok, err = kernel.plugins:enable(plugin_id)
    kernel.redraw:mark("plugin_enable")
    return ok, err
  end

  function api.disablePlugin(plugin_id)
    safe_snapshot("plugin_disable_" .. tostring(plugin_id))
    local ok, err = kernel.plugins:disable(plugin_id)
    kernel.redraw:mark("plugin_disable")
    return ok, err
  end

  function api.listPluginCommands()
    return kernel.plugins:list_commands()
  end

  function api.listPluginWidgets()
    return kernel.plugins:list_widgets()
  end

  function api.createBackup(reason)
    return kernel.backups:create("backup", reason or "manuell")
  end

  function api.createSnapshot(reason)
    return safe_snapshot(reason or "manuell")
  end

  function api.listBackups()
    return kernel.backups:list()
  end

  function api.restoreBackup(path)
    return kernel.backups:restore(path)
  end

  function api.deleteBackup(path)
    return kernel.backups:delete(path)
  end

  function api.listCrashReports()
    return kernel.crashes:list()
  end

  function api.createCrashReport(context)
    return kernel.crashes:create(context)
  end

  function api.deleteCrashReport(path)
    return kernel.crashes:delete(path)
  end

  function api.enterSafeMode(reason)
    return kernel.recovery:enter_safe_mode(reason)
  end

  function api.exitSafeMode()
    return kernel.recovery:exit_safe_mode()
  end

  function api.isSafeMode()
    return kernel.safe_mode == true or kernel.recovery:is_safe_mode()
  end

  function api.listRecoveryOptions()
    return kernel.recovery:options()
  end

  function api.resetSettingsForRecovery()
    return kernel.recovery:reset_settings()
  end

  function api.getDeveloperStatus()
    return kernel.developer:status()
  end

  function api.listRecentEvents()
    return kernel.developer:list_events()
  end

  function api.isDeveloperMode()
    return kernel.developer and kernel.developer.enabled and kernel.developer:enabled() or false
  end

  function api.getDeveloperOverview()
    if kernel.developer and kernel.developer.overview and kernel.developer:enabled() then
      return kernel.developer:overview()
    end
    return {}
  end

  function api.listDeveloperLogs(query)
    if kernel.developer and kernel.developer.list_logs and kernel.developer:enabled() then
      return kernel.developer:list_logs(query)
    end
    return {}
  end

  function api.readDeveloperLog(path)
    if kernel.developer and kernel.developer.read_log and kernel.developer:enabled() then
      return kernel.developer:read_log(path)
    end
    return nil, "Entwicklermodus ist deaktiviert."
  end

  function api.deleteDeveloperLog(path)
    if kernel.developer and kernel.developer.delete_log and kernel.developer:enabled() then
      return kernel.developer:delete_log(path)
    end
    return false, "Entwicklermodus ist deaktiviert."
  end

  function api.listDeveloperCrashReports()
    if kernel.developer and kernel.developer.list_crash_reports and kernel.developer:enabled() then
      return kernel.developer:list_crash_reports()
    end
    return {}
  end

  function api.readDeveloperCrashReport(path)
    if kernel.developer and kernel.developer.read_crash_report and kernel.developer:enabled() then
      return kernel.developer:read_crash_report(path)
    end
    return nil, "Entwicklermodus ist deaktiviert."
  end

  function api.getDeveloperPerformance()
    if kernel.developer and kernel.developer.performance and kernel.developer:enabled() then
      return kernel.developer:performance()
    end
    return {}
  end

  function api.getDeveloperShadowNetDiagnostics()
    if kernel.developer and kernel.developer.shadownet_diagnostics and kernel.developer:enabled() then
      return kernel.developer:shadownet_diagnostics()
    end
    return { ok = false, issues = {}, summary = {} }
  end

  function api.getDeveloperDatabaseCheck()
    if kernel.developer and kernel.developer.database_check and kernel.developer:enabled() then
      return kernel.developer:database_check()
    end
    return { ok = false, checks = {}, issue_count = 0 }
  end

  function api.openFile(path)
    kernel.bus:broadcast("file:open", {
      path = path,
    })
    api.notify("Datei angefordert: " .. tostring(path))
  end

  function api.invalidateStatistics()
    invalidate_statistics()
    return true
  end

  function api.createFolder(path)
    path = tostring(path or "")
    if path == "" then
      return false, "Ordnername fehlt."
    end
    local full_path = kernel:path(path)
    if fs.exists(full_path) then
      return false, "Pfad existiert bereits."
    end
    local ok, err = pcall(fs.makeDir, full_path)
    if not ok then
      return false, tostring(err)
    end
    invalidate_statistics()
    kernel.redraw:mark("files")
    return true
  end

  function api.renamePath(source, target)
    source = tostring(source or "")
    target = tostring(target or "")
    if source == "" or target == "" then
      return false, "Pfad fehlt."
    end
    local full_source = kernel:path(source)
    local full_target = kernel:path(target)
    if not fs.exists(full_source) then
      return false, "Quelle nicht gefunden."
    end
    if fs.exists(full_target) then
      return false, "Ziel existiert bereits."
    end
    local ok, err = pcall(fs.move, full_source, full_target)
    if not ok then
      return false, tostring(err)
    end
    invalidate_statistics()
    kernel.redraw:mark("files")
    return true
  end

  function api.launchApp(app_id)
    return kernel:launch_app(app_id)
  end

  function api.listApps()
    return kernel:list_apps()
  end

  function api.getMinecraftDate(day)
    if day ~= nil then
      local date = kernel.minecraft_date:date_for_day(day)
      date.text = kernel.minecraft_date:format(day)
      return date
    end
    local date = kernel.minecraft_date:current()
    date.text = kernel.minecraft_date:format()
    return date
  end

  function api.setMinecraftDay(day)
    local value = kernel.minecraft_date:set_day(day)
    kernel.redraw:mark("minecraft_date")
    return value
  end

  function api.listProcesses()
    return kernel.process_manager:list()
  end

  function api.getRoot()
    return kernel.root
  end

  function api.path(path)
    return kernel:path(path)
  end

  function api.shutdown()
    kernel:request_shutdown()
  end

  function api.reboot()
    kernel:request_reboot()
  end

  function api.exitShadowOS()
    kernel:request_exit_shell()
  end

  function api.moveToTrash(path)
    local ok, err = kernel.trash:move(path)
    if ok then
      invalidate_statistics()
    end
    kernel.redraw:mark("trash")
    return ok, err
  end

  function api.listTrash()
    return kernel.trash:list()
  end

  function api.restoreTrash(path)
    local ok, err = kernel.trash:restore(path)
    if ok then
      invalidate_statistics()
    end
    kernel.redraw:mark("trash")
    return ok, err
  end

  function api.emptyTrash()
    local ok, err = kernel.trash:empty()
    if ok then
      invalidate_statistics()
    end
    kernel.redraw:mark("trash")
    return ok, err
  end

  return api
end

return shadow_api
