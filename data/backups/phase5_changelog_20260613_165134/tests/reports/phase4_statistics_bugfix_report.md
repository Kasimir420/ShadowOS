# ShadowOS Phase 4 Bugfix - Statistics Render und Zeitbasis

Datum: 2026-06-13

Status: Phase-4-Nachbesserung abgeschlossen. Phase 5 wurde nicht begonnen.

## Backup und Snapshot

- Backup vor Aenderungen: `data/backups/phase4_bugfix_statistics_time_render_20260613_071243`
- Snapshot vor Aenderungen: `data/snapshots/phase4_bugfix_statistics_time_render_20260613_071243.json`
- Gesicherte Dateien: 124

## Bug 1 - Statistics-App flackert

Ursache:

- Der Window-Manager hat bei jedem Redraw den kompletten Fensterinhalt geleert.
- Die Statistics-App hat danach ebenfalls den kompletten sichtbaren Bereich neu geschrieben.
- Durch den Auto-Redraw-Takt konnte dadurch auf Computer und Monitor ein kurzes sichtbares Flackern entstehen.

Fix:

- `system/window_manager.lua` erlaubt jetzt Apps mit `skip_window_clear = true`, ihren Inhalt selbst stabil zu verwalten.
- `apps/statistics.lua` nutzt diesen stabilen Renderpfad.
- Die Statistics-App schreibt nur noch Zeilen neu, deren Inhalt oder Farbe sich geaendert hat.
- Schwere Statistikwerte werden gecacht, dynamische Werte wie Uptime und Speicherstatus bleiben aktuell.

Hinweis:

- Der Headless-Test kann sichtbares Flackern nicht optisch beweisen, prueft aber den neuen stabilen Renderpfad.
- Die manuelle Sichtpruefung auf echtem Monitor bleibt fuer die finale Abnahme sinnvoll.

## Bug 2 - Reales Datum in Statistics

Ursache:

- `system/statistics_manager.lua` verwendete `os.date`.
- Dadurch wurden reale Host-Datum/Zeit-Werte in `installed_at`, `last_boot` und weiteren Statistikfeldern gespeichert.

Fix:

- Statistics nutzt nun die ShadowOS-Zeitbasis:
  - `system/minecraft_date.lua` fuer das ShadowOS/Minecraft-Datum
  - `textutils.formatTime(os.time(), true)` fuer die CraftOS-Zeit
- Alte reale Zeitwerte werden bei der naechsten Statistikladung auf `time_basis = "shadowos"` migriert.
- `shadowos_update.lua` und der Vollinstaller migrieren `data/statistics.cfg` ebenfalls auf die ShadowOS-Zeitbasis.
- `last_update` wird bei Updates als ShadowOS-Zeit gespeichert.

## Uptime

- Uptime wird weiter ueber den normalen Auto-Redraw-Takt aktualisiert.
- Standard ist etwa 1 Sekunde.
- Das ist bewusst so gehalten, damit Statistics auf Computern und Monitoren ruhig bleibt und keine unnoetigen Vollscans ausloest.
- Schwere Werte wie Dateianzahl und Ordneranalyse werden gecacht; Uptime und Speicherstatus werden beim Rendern aktualisiert.

## Geaenderte Dateien

- `apps/statistics.lua`
- `system/statistics_manager.lua`
- `system/window_manager.lua`
- `tools/build_full_installer.py`
- `tools/build_update_package.py`
- `tests/craftos/phase4_statistics_smoke.lua`
- `tests/craftos/update_package_smoke.lua`
- `tests/craftos/installer_update_repair_smoke.lua`
- `data/statistics.cfg`
- `dist/shadowos_startup_installer.lua`
- `dist/shadowos_update.lua`
- `outputs/shadowos_startup_installer.lua`
- `outputs/shadowos_update.lua`

## Tests

Build und Validierung:

- `py tools/project_validator.py`: OK
- `py tools/build_full_installer.py`: OK
- `py tools/build_update_package.py`: OK

CraftOS-PC:

- `tests/craftos/phase4_statistics_smoke.lua`: OK
- `tests/craftos/update_package_smoke.lua`: OK
- `tests/craftos/installer_update_repair_smoke.lua`: OK
- `tests/craftos/phase4_smoke.lua`: OK
- `tests/craftos/phase3_smoke.lua`: OK
- `tests/craftos/phase2_desktop_editor_smoke.lua`: OK
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- `tests/craftos/installer_touch_controls_smoke.lua`: OK
- `tests/craftos/installer_monitor_choice_smoke.lua`: OK
- `tests/craftos/installer_computer_setup_smoke.lua`: OK

Gepruefte Punkte:

- Statistics-App startet auf Computer.
- Statistics-App startet mit simulierten Monitoren.
- Touch-Eingaben funktionieren.
- Stabiler Renderpfad ist aktiv.
- Renderzeilen werden gecacht.
- Installationsdatum nutzt ShadowOS-Zeit.
- Letzter Start nutzt ShadowOS-Zeit.
- Letzter Shutdown nutzt ShadowOS-Zeit.
- Letztes Update nutzt keine Host-Zeit.
- Update-Paket migriert `data/statistics.cfg` auf `time_basis = "shadowos"`.
- Vollinstaller/Reparaturpfad migriert `data/statistics.cfg` auf `time_basis = "shadowos"`.
- Keine neuen Crash Reports.
- Keine laufenden CraftOS-PC-Prozesse nach Testabschluss.

## Artefakte

Installer:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 388555 Bytes
- SHA256: `854DCEB8C4210FCA587FAD219BAA496251C52C4775497FBD87B2679C30B93507`
- Kopie in `outputs/`: identisch

Update-Datei:

- Datei: `dist/shadowos_update.lua`
- Groesse: 360172 Bytes
- SHA256: `1C7BF8D0608E9884A75165E40FFCD74A8CAC25F0104A4E889156347B5E38F6CE`
- Kopie in `outputs/`: identisch

## Bekannte Einschraenkungen

- Headless-Smoke-Tests koennen Flackern nicht visuell beurteilen; sie pruefen die technische Ursache und den stabilen Renderpfad.
- Die Uptime aktualisiert sich im Standardtakt von ShadowOS, nicht mehrfach pro Sekunde.
- Sehr grosse Backup-/Snapshot-Bestaende werden weiterhin analysiert, aber durch Cache und Yield-Punkte entschärft.

## Abschluss

Die beiden gemeldeten Phase-4-Probleme wurden behoben.

Phase 4 kann nach manueller Nachpruefung als vollstaendig abgeschlossen betrachtet werden.

Naechster geplanter Schritt laut Roadmap bleibt:

- Phase 5 - Changelog-System

Keine automatische Fortsetzung. Es wird auf Freigabe gewartet.
