local native = term.current()
local cleanup_paths = {}
local remembered_files = {}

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
  remembered_files[path] = {
    exists = fs.exists(path),
    content = read_file(path),
  }
end

local function remember_cleanup(path)
  table.insert(cleanup_paths, path)
end

local function starts_with(value, prefix)
  return string.sub(tostring(value or ""), 1, #prefix) == prefix
end

local function cleanup_test_trash(root, prefix)
  local index_path = fs.combine(root, "data/trash/index.cfg")
  local content = read_file(index_path)
  if content then
    local ok, entries = pcall(textutils.unserialize, content)
    if ok and type(entries) == "table" then
      local kept = {}
      for _, entry in ipairs(entries) do
        if starts_with(entry.original_path, prefix) then
          if entry.trash_path and fs.exists(entry.trash_path) then
            fs.delete(entry.trash_path)
          end
        else
          table.insert(kept, entry)
        end
      end
      write_file(index_path, textutils.serialize(kept))
    end
  end
end

local function restore()
  term.redirect(native)
  local root = find_root()
  cleanup_test_trash(root, "data/tmp/phase8_1_file_manager")
  for index = #cleanup_paths, 1, -1 do
    local path = cleanup_paths[index]
    if fs.exists(path) then
      fs.delete(path)
    end
  end
  for path, entry in pairs(remembered_files) do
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

local function find_item(app, name)
  for index, item in ipairs(app:list_items()) do
    if item.name == name then
      return index, item
    end
  end
  return nil, nil
end

local function has_app(id)
  for _, app in ipairs(shadow.listInstalledApps()) do
    if app.id == id then
      return true
    end
  end
  return false
end

local function run()
  local root = find_root()
  local test_dir = fs.combine(root, "data/tmp/phase8_1_file_manager")
  remember_cleanup(test_dir)
  remember_file(fs.combine(root, "data/trash/index.cfg"))
  if fs.exists(test_dir) then
    fs.delete(test_dir)
  end

  local osys = boot(root)

  fs.makeDir(test_dir)
  fs.makeDir(fs.combine(test_dir, "unterordner"))
  write_file(fs.combine(test_dir, "alpha.txt"), "Hallo Dateimanager")
  for index = 1, 16 do
    write_file(fs.combine(test_dir, "file_" .. tostring(index) .. ".lua"), "return " .. tostring(index))
  end
  check("Testdaten angelegt", fs.exists(fs.combine(test_dir, "alpha.txt")) and fs.isDir(fs.combine(test_dir, "unterordner")))

  check("Dateimanager-App registriert", has_app("files"))
  check("Storage-API vorhanden", type(shadow.getStorageInfo) == "function")
  check("Testdaten nach Boot sichtbar", fs.exists(shadow.path(fs.combine("data/tmp", "phase8_1_file_manager"))))

  local win = osys:launch_app("files")
  check("Dateimanager startet", win ~= nil and win.app ~= nil)
  local rect = osys.window_manager:content_rect(win)
  win.app.path = fs.combine("data/tmp", "phase8_1_file_manager")
  win.app:render(rect)

  check("Dateien werden angezeigt", find_item(win.app, "alpha.txt") ~= nil)
  local folder_index, folder = find_item(win.app, "unterordner")
  check("Ordner werden angezeigt", folder_index ~= nil and folder.dir == true)
  local _, file = find_item(win.app, "alpha.txt")
  check("Dateigroesse vorhanden", type(file.size) == "number" and file.size > 0)
  check("Dateityp vorhanden", file.type == "Text")
  check("Speicherverbrauch sichtbar", string.find(win.app:storage_line(), "Speicher:", 1, true) ~= nil)

  local before_scroll = win.app.scroll
  check("Scrollen funktioniert", win.app:scroll_by(5, rect) == true and win.app.scroll > before_scroll)
  check("Mausrad-Scroll funktioniert", win.app:handle_event({ "mouse_scroll", -2 }, rect) == true)

  win.app.scroll = 0
  win.app.selected = folder_index
  check("Ordner oeffnen", win.app:open_selected() == true and string.find(win.app.path, "unterordner", 1, true) ~= nil)
  check("Zurueck zum Elternordner", win.app:go_parent() == true and win.app.path == fs.combine("data/tmp", "phase8_1_file_manager"))

  local open_index = find_item(win.app, "alpha.txt")
  win.app.selected = open_index
  check("Datei oeffnen", win.app:open_selected() == true and string.find(win.app.message, "Datei geoeffnet", 1, true) ~= nil)

  local keyboard_values = { "beta.txt" }
  osys.keyboard.input = function(_keyboard, _title, initial)
    return true, table.remove(keyboard_values, 1) or initial
  end
  win.app.selected = find_item(win.app, "alpha.txt")
  check("Datei umbenennen", win.app:rename_selected() == true and fs.exists(fs.combine(test_dir, "beta.txt")))

  keyboard_values = { "neuer_ordner" }
  check("Ordner erstellen", win.app:create_folder() == true and fs.isDir(fs.combine(test_dir, "neuer_ordner")))
  check("Statistics-Cache invalidiert", osys.statistics.cache == nil)

  win.app.selected = find_item(win.app, "beta.txt")
  check("Loeschen bestaetigen", win.app:delete_selected() == true and fs.exists(fs.combine(test_dir, "beta.txt")))
  check("Datei loeschen", win.app:delete_selected() == true and not fs.exists(fs.combine(test_dir, "beta.txt")))

  check("Papierkorb oeffnen", win.app:toggle_trash() == true and win.app.view == "trash")
  local trash_index = find_item(win.app, "beta.txt")
  win.app.selected = trash_index or 1
  check("Datei wiederherstellen", trash_index ~= nil and win.app:restore_selected() == true and fs.exists(fs.combine(test_dir, "beta.txt")))

  win.app.view = "files"
  win.app.path = fs.combine("data/tmp", "phase8_1_file_manager")
  win.app.selected = find_item(win.app, "neuer_ordner")
  win.app.scroll = 0
  win.app:render(rect)
  local handled_touch = win.app:handle_event({ "mouse_click", 1, rect.x + 4, rect.y + 3, "left" }, rect)
  check("Touch-Klick verarbeitet", handled_touch == true)

  local stats = shadow.getStatistics()
  check("Statistics-Integration liefert Dateizaehlung", tonumber(stats.file_count) and stats.file_count > 0)
  check("Statistics-Integration liefert Speicherwerte", type(stats.storage) == "table" and tostring(stats.storage.free_text or "") ~= "")

  restore()
  print("PHASE8_1_FILE_MANAGER_SMOKE_OK")
  os.shutdown()
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  restore()
  print("PHASE8_1_FILE_MANAGER_SMOKE_FAIL")
  print(tostring(err))
  os.shutdown()
end
