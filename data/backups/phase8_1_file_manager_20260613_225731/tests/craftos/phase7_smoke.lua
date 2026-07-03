local native = term.current()
local cleanup_files = {}

local function find_root()
  local candidates = {
    "shadowos",
    "",
  }
  for _, root in ipairs(candidates) do
    if fs.exists(fs.combine(root, "system/kernel.lua")) then
      return root
    end
  end
  error("ShadowOS-Projektwurzel nicht gefunden.", 0)
end

local function read_file(path)
  if not fs.exists(path) or fs.isDir(path) then
    return nil
  end
  local handle = fs.open(path, "r")
  if not handle then
    return nil
  end
  local content = handle.readAll()
  handle.close()
  return content
end

local function write_file(path, content)
  local dir = fs.getDir(path)
  if dir and dir ~= "" and dir ~= "." and not fs.exists(dir) then
    fs.makeDir(dir)
  end
  local handle = fs.open(path, "w")
  if not handle then
    error("Datei konnte nicht geschrieben werden: " .. tostring(path), 0)
  end
  handle.write(content or "")
  handle.close()
end

local function remember_file(path)
  cleanup_files[path] = {
    exists = fs.exists(path),
    content = read_file(path),
  }
end

local function restore()
  term.redirect(native)
  for path, entry in pairs(cleanup_files) do
    if entry.exists then
      write_file(path, entry.content or "")
    elseif fs.exists(path) then
      fs.delete(path)
    end
  end
end

local function check(name, condition)
  if not condition then
    restore()
    error("FEHLER: " .. name, 0)
  end
  print("OK: " .. name)
end

local function boot(root)
  local kernel = dofile(fs.combine(root, "system/kernel.lua"))
  return kernel.boot({
    root = root,
    test_mode = true,
  })
end

local function has_item(list, id)
  for _, item in ipairs(list or {}) do
    if item.id == id or item.shadownet_id == id then
      return true, item
    end
  end
  return false, nil
end

local function run()
  local root = find_root()
  local paths = {
    fs.combine(root, "data/contacts.cfg"),
    fs.combine(root, "data/shadownet/metadata.cfg"),
    fs.combine(root, "data/shadownet/profiles.cfg"),
    fs.combine(root, "data/shadownet/messages.cfg"),
    fs.combine(root, "data/shadownet/companies.cfg"),
    fs.combine(root, "data/shadownet/factions.cfg"),
    fs.combine(root, "data/shadownet/permissions.cfg"),
  }
  for _, path in ipairs(paths) do
    remember_file(path)
  end

  write_file(fs.combine(root, "data/contacts.cfg"), [[{
  local_contact = {
    id = "local_contact",
    name = "Kasi-PC",
    shadownet_id = "SN-1001",
    shadownet_name = "base-alpha",
    tags = {
      "Spieler",
    },
  },
}
]])

  write_file(fs.combine(root, "data/shadownet/profiles.cfg"), [[{
  {
    shadownet_id = "SN-1002",
    shadownet_name = "beta-node",
    display_name = "Beta Node",
    username = "beta",
    company = "ShadowCorp",
    faction = "Basis",
    status = "active",
    tags = "Analyse; Test",
  },
}
]])

  local osys = boot(root)
  check("ShadowNet-Manager geladen", osys.shadownet ~= nil)
  check("ShadowNet-API vorhanden", type(shadow.getShadowNetSummary) == "function")

  local summary = shadow.getShadowNetSummary()
  check("ShadowNet bleibt lokal", summary.network_enabled == false)
  check("ShadowNet-ID-Format vorhanden", summary.id_format == "SN-%04d")
  check("ShadowNet Datenpfade vorhanden", type(summary.data_files) == "table" and summary.data_files.profiles == "data/shadownet/profiles.cfg")
  check("Kontakt-Verknuepfung erkannt", summary.contact_link_count == 1)
  check("Profilmigration erkannt", summary.profile_count == 1)

  local models = shadow.getShadowNetModels()
  check("Profilmodell vorhanden", type(models.profile) == "table" and models.profile.shadownet_id == "SN-1001")
  check("Nachrichtenmodell vorhanden", type(models.message) == "table" and models.message.status == "unread")
  check("Firmenmodell vorhanden", type(models.company) == "table")
  check("Fraktionsmodell vorhanden", type(models.faction) == "table")
  check("Berechtigungsmodell vorhanden", type(models.permissions.roles.administrator) == "table")

  local profile = shadow.saveShadowNetProfile({
    shadownet_id = "SN-1003",
    shadownet_name = "gamma-node",
    display_name = "Gamma Node",
    username = "gamma",
    description = "Lokales Testprofil",
    company = "ShadowCorp",
    faction = "Explorer",
    location = "Spawn",
    status = "active",
    role = "user",
    tags = { "Spieler", "Analyse" },
    contact = {
      contact_id = "local_contact",
      hostname = "gamma",
      phone = "42",
      email = "gamma@shadow.local",
    },
  })
  check("Profil speicherbar", profile ~= nil and profile.id == "SN-1003")

  local company = shadow.saveShadowNetCompany({
    id = "shadowcorp",
    name = "ShadowCorp",
    description = "Testfirma",
    owner = "SN-1003",
    members = { "SN-1001", "SN-1003" },
    tags = { "Firma" },
  })
  check("Firma speicherbar", company ~= nil and company.id == "shadowcorp")

  local faction = shadow.saveShadowNetFaction({
    id = "explorer",
    name = "Explorer",
    description = "Testfraktion",
    members = { "SN-1003" },
    ranks = { "Leader", "Member" },
    tags = { "Fraktion" },
  })
  check("Fraktion speicherbar", faction ~= nil and faction.id == "explorer")

  local message = shadow.saveShadowNetMessage({
    id = "msg-local-1",
    sender = "SN-1001",
    recipient = "SN-1003",
    subject = "Hallo",
    text = "Nur lokales Modell",
    status = "read",
  })
  check("Nachrichtenmodell speicherbar", message ~= nil and message.status == "read")

  local has_profile = has_item(shadow.listShadowNetProfiles(), "SN-1003")
  check("Profil listbar", has_profile)
  check("Firma listbar", has_item(shadow.listShadowNetCompanies(), "shadowcorp"))
  check("Fraktion listbar", has_item(shadow.listShadowNetFactions(), "explorer"))
  check("Nachricht listbar", has_item(shadow.listShadowNetMessages(), "msg-local-1"))

  local permissions = shadow.getShadowNetPermissions()
  check("Rolle Benutzer vorhanden", type(permissions.roles.user) == "table")
  check("Rolle Moderator vorhanden", type(permissions.roles.moderator) == "table")
  check("Rolle Administrator vorhanden", type(permissions.roles.administrator) == "table")

  if osys.statistics then
    osys.statistics.cache = nil
  end
  local stats = shadow.getStatistics()
  check("Statistics ShadowNet-Profile", stats.shadownet_profile_count == 2)
  check("Statistics Firmen", stats.shadownet_company_count == 1)
  check("Statistics Fraktionen", stats.shadownet_faction_count == 1)

  local info = shadow.getSystemInfo()
  check("ShadowNet startet kein Netzwerk", info.network.active ~= true)
  check("ShadowNet-Dateien geschrieben", fs.exists(fs.combine(root, "data/shadownet/permissions.cfg")))

  local rebooted = boot(root)
  check("Persistenz nach Neustart", #shadow.listShadowNetProfiles() == 2 and rebooted.shadownet:summary().company_count == 1)

  restore()
  print("PHASE7_SHADOWNET_INFRA_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE7_SHADOWNET_INFRA_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
