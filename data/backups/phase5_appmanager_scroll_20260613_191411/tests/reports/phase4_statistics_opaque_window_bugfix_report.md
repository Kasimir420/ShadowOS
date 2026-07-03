# ShadowOS Phase 4 Bugfix - Statistics-Fenster deckend

Datum: 2026-06-13

Status: Phase-4-Nachbesserung abgeschlossen. Phase 5 wurde nicht begonnen.

## Backup und Snapshot

- Backup vor Aenderungen: `data/backups/phase4_bugfix_statistics_opaque_20260613_072142`
- Snapshot vor Aenderungen: `data/snapshots/phase4_bugfix_statistics_opaque_20260613_072142.json`
- Gesicherte Dateien: 99

## Ursache

Der vorherige Flacker-Fix hatte fuer die Statistics-App `skip_window_clear = true` aktiviert.

Das war richtig, um das separate Leeren des Fensterinhalts durch den Window-Manager zu vermeiden. Allerdings zeichnet ShadowOS vor jedem Fenster-Redraw zuerst Desktop, Wallpaper und Icons neu. Wenn Statistics anschliessend unveraenderte Zeilen nicht erneut schrieb, blieb an diesen Stellen der Desktop sichtbar. Dadurch wirkte das Fenster transparent.

## Fix

- `apps/statistics.lua` zeichnet jetzt bei jedem Render alle sichtbaren Fensterzeilen.
- Jede Zeile wird auf volle Fensterbreite gepolstert und mit `theme.window` als Hintergrund geschrieben.
- Es gibt weiterhin kein separates Clear-then-Text fuer Statistics, damit der vorherige Flacker-Fix nicht komplett zurueckgedreht wird.
- Die App fuellt nun auch die vorher ausgelassene Zeile vor der Status-/Hilfszeile.
- Der Smoke-Test prueft jetzt explizit, dass die Fensterflaeche vollstaendig gefuellt wird.
- Der Smoke-Test prueft zusaetzlich mehrfaches Oeffnen und Schliessen der Statistics-App.

## Geaenderte Dateien

- `apps/statistics.lua`
- `tests/craftos/phase4_statistics_smoke.lua`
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
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- `tests/craftos/installer_touch_controls_smoke.lua`: OK
- `tests/craftos/installer_monitor_choice_smoke.lua`: OK

Gepruefte Punkte:

- Statistics startet auf Computer.
- Statistics startet auf simuliertem Monitor.
- Touch-Eingaben funktionieren.
- Fensterflaeche wird vollstaendig gefuellt.
- Desktop-Icons und Wallpaper koennen innerhalb des Statistics-Fensters nicht durchscheinen.
- Mehrfaches Oeffnen und Schliessen funktioniert.
- Update-Paket enthaelt den Fix.
- Installer enthaelt den Fix.
- Keine neuen Crash Reports.
- Keine laufenden CraftOS-PC-Prozesse nach Testabschluss.

## Artefakte

Installer:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 388510 Bytes
- SHA256: `4FCCA234DAAED1D90EF1F129BFE62D3BC0E6F836E165E6E53F123A3D2F257174`

Update-Datei:

- Datei: `dist/shadowos_update.lua`
- Groesse: 360128 Bytes
- SHA256: `53324D6C6F839CA814CC11A9A20B6548F9C7CB78F92C42800C62A78796C4017D`

## Bekannte Einschraenkungen

- Headless-Tests koennen keine echte visuelle Transparenz bewerten. Sie pruefen die technische Ursache: Jede Fensterzeile wird vollstaendig mit Fensterhintergrund geschrieben.
- Die endgueltige Sichtpruefung auf dem echten CC:Tweaked-Monitor bleibt sinnvoll.

## Abschluss

Der zusaetzliche Phase-4-Bug wurde behoben.

Phase 4 bleibt der aktuelle Arbeitsstand. Phase 5 wurde nicht gestartet.

Naechster geplanter Schritt laut Roadmap bleibt:

- Phase 5 - Changelog-System

Keine automatische Fortsetzung. Es wird auf Freigabe gewartet.
