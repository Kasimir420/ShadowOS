# ShadowOS Phase 5 - App-Manager Scroll-Bugfix

Stand: 2026-06-13 19:23:00 +02:00

## Status

Der App-Manager-Scrollbug wurde behoben und getestet.

Phase 6 wurde nicht gestartet.

## Backup und Snapshot

- Backup: `data/backups/phase5_appmanager_scroll_20260613_191411`
- Snapshot: `data/snapshots/phase5_appmanager_scroll_20260613_191411.json`

Hinweis: Ein erster Backup-Lauf wurde verworfen, weil ein sehr tief verschachtelter alter Testarbeitsordner in `work/` zu einem Pfadproblem fuehrte. Das dabei entstandene Teilbackup wurde entfernt. Das gueltige Backup wurde anschliessend ohne `work/`, `data/backups/` und `data/snapshots/` erstellt.

## Ursache

Der App-Manager hatte keinen eigenen Scroll-Offset. Die sichtbare Liste wurde nur aus der aktuell ausgewaehlten App und der Fensterhoehe berechnet. Dadurch konnten laengere App-Listen nach dem Einbau der Changelog-App besonders per Monitor/Touch nicht verlaesslich bis zum Ende erreicht werden.

Zusätzlich fehlte direktes Handling fuer:

- `mouse_scroll`
- PageUp/PageDown/Home/End
- Touch-Scrollbereich im Fenster
- Maximaler Scroll-Offset auf Basis der sichtbaren Zeilen

## Aenderungen

- `apps/app_manager.lua`
  - eigener `scroll`-Status hinzugefuegt
  - `visible_rows`, `max_scroll`, `clamp_scroll`, `ensure_selected_visible`, `scroll_by` ergaenzt
  - Mausrad-Scrollen ergaenzt
  - PageUp/PageDown/Home/End ergaenzt
  - rechter Touch-Scrollbereich ergaenzt
  - Such- und Kategorie-Wechsel setzen Scroll sauber zurueck

- `tests/craftos/phase5_appmanager_scroll_smoke.lua`
  - neuer Regressionstest fuer vollstaendige App-Liste
  - prueft erste und letzte App
  - prueft Changelog und Statistics
  - prueft Mausrad, Tastatur und Touch-Scrollbereich
  - prueft Computer- und Monitorpfad inklusive `monitor_touch`

- `tests/craftos/update_package_smoke.lua`
  - prueft jetzt explizit, dass der App-Manager-Scroll-Fix nach einem Update enthalten ist

- `tools/project_validator.py`
  - neuer Regressionstest in die Pflichtdateien aufgenommen

## Tests

Bestanden:

- `py tools/project_validator.py`
- `tests/craftos/phase5_appmanager_scroll_smoke.lua`
- `tests/craftos/phase5_smoke.lua`
- `tests/craftos/update_package_smoke.lua`
- `tests/craftos/phase3_smoke.lua`
- `tests/craftos/setup_touch_round_smoke.lua`
- `tests/craftos/phase4_statistics_smoke.lua`

Geprueft wurde:

- komplette App-Liste erreichbar
- erste App erreichbar
- letzte App erreichbar
- Changelog-App erreichbar
- Statistics-App erreichbar
- Scrollen nach oben und unten
- Mausrad-Scrollen
- Tastatur-Scrollen
- Touch-Scrollbereich
- Monitor-Touch ueber Kernel-Eventpfad
- Update-Paket enthaelt den Fix

## Artefakte

Installer:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 413838 Bytes
- SHA256: `05403C9418171F7311C554F0E35F879A339DA514080609FE98C5BCDB3C70D408`

Update-Paket:

- Datei: `dist/shadowos_update.lua`
- Groesse: 384970 Bytes
- SHA256: `441F1CC124A02FCEC1FEB15CD35A1E257116478BB35EAD9A05C70BC654A14CBD`

## Bekannte Einschraenkungen

- Touch-Scrollen im App-Manager erfolgt ueber den rechten Fensterrand als Scrollbereich. Ein echtes Drag-Scrollen der Liste ist weiterhin nicht implementiert.

## Empfehlung

Phase 5 kann nach diesem Bugfix erneut manuell abgenommen werden.

Naechster geplanter Schritt laut Roadmap bleibt:

- Phase 6 - Kontakte-System

Keine automatische Fortsetzung.
