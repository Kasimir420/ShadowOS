# ShadowOS Phase 4 - Statistics Uptime Live Bugfix

Stand: 2026-06-13 07:48:20 +02:00

## Status

Phase 4 wurde nur im Bereich `ShadowOS Statistics` nachgebessert.

Phase 5 wurde nicht gestartet.

## Ursache

Die Uptime wurde bisher nur durch normale UI-Aktionen zuverlässig neu gezeichnet.

Die Ursache bestand aus zwei Teilen:

- Die Statistics-App hatte keinen ausreichend robusten eigenen Live-Refresh-Pfad fuer die Uptime-Zeile.
- Der Statistics-Manager hat bei grossen Dateibaum-Scans intern mit einem gefilterten `os.pullEvent("shadowos_stats_yield")` ge-yieldet. Dabei konnten fremde Events, insbesondere Timer-Events, verschwinden. Dadurch konnte der Uptime-Timer verloren gehen.

Zusaetzlich war der erste Uptime-Teilupdate-Pfad noch zu teuer, weil er wieder vollstaendige Statistics-Daten abfragen konnte. Das haette alle 15 Sekunden erneut Dateizaehlung, Speicheranalyse und Ordnerscan ausloesen koennen.

## Aenderungen

Geaenderte Dateien:

- `apps/statistics.lua`
- `system/statistics_manager.lua`
- `tests/craftos/phase4_statistics_smoke.lua`
- `tests/craftos/phase4_statistics_uptime_live_smoke.lua`
- `tools/project_validator.py`

Neu:

- `tests/craftos/phase4_statistics_uptime_live_smoke.lua`
- `tests/reports/phase4_statistics_uptime_live_bugfix_report.md`

## Technischer Fix

- Die Statistics-App startet den Uptime-Timer nach dem Rendern und nach jedem Uptime-Tick neu.
- Der Uptime-Tick aktualisiert nur die sichtbare Uptime-Zeile.
- Der Uptime-Tick sammelt keine vollstaendigen Statistics-Daten mehr.
- Der Uptime-Tick gibt `false` zurueck, damit der Kernel keinen kompletten Redraw ausloest.
- Der Statistics-Manager legt fremde Events nach internen Yield-Punkten wieder in die Eventqueue zurueck.

## Testergebnisse

Bestanden:

- `py tools/project_validator.py`
- `py tools/build_full_installer.py`
- `py tools/build_update_package.py`
- `tests/craftos/phase4_statistics_uptime_live_smoke.lua`
- `tests/craftos/phase4_statistics_smoke.lua`
- `tests/craftos/phase4_smoke.lua`
- `tests/craftos/update_package_smoke.lua`
- `tests/craftos/installer_update_repair_smoke.lua`

Uptime-Livetest:

- Statistics-App gestartet
- Uptime-Zeile sichtbar
- 60 Uptime-Timer-Ticks verarbeitet
- Uptime-Zeile hat sich automatisch geaendert
- Kein Kernel-Full-Redraw durch Uptime-Ticks
- Monitor-Pfad mit Fake-Monitor geprueft

Crash Reports:

- Keine neuen Crash Reports gefunden.

## Artefakte

Installer:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 390296 Bytes
- SHA256: `DF7850131316B3B8AB42AA967EC520D5E25F9F9D09941160FF9F607941EC8543`

Update-Paket:

- Datei: `dist/shadowos_update.lua`
- Groesse: 361914 Bytes
- SHA256: `ACC8F30F5A94A88924D06163F37C959EB5CB3183881D60F017020FB005F2D79D`

## Bekannte Einschraenkungen

- Der automatisierte Monitor-Test nutzt einen Fake-Monitor. Der Codepfad fuer Monitor-Rendering und Timer-Handling wurde dadurch abgedeckt, ersetzt aber keine manuelle Ingame-Sichtpruefung.
- Die Uptime wird sekundenweise aktualisiert. Das ist absichtlich ruhig und vermeidet Flackern.

## Empfehlung

Der Phase-4-Uptime-Bugfix ist bereit fuer die manuelle Abnahme.

Nach erfolgreicher Abnahme bleibt laut Roadmap als naechster Schritt:

- Phase 5 - Changelog-System

Keine automatische Fortsetzung.
