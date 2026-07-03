# ShadowOS Phase 4 - ShadowOS Statistics

Datum: 2026-06-13

Status: Phase 4 umgesetzt und getestet. Keine Arbeiten an Phase 5 begonnen.

## Backup und Snapshot

- Backup vor Beginn: `data/backups/phase4_statistics_20260613_065308`
- Snapshot vor Beginn: `data/snapshots/phase4_statistics_20260613_065308.json`
- Gesicherte Dateien: 167

## Umgesetzt

- Neue App `ShadowOS Statistics`.
- Neuer Manager `system/statistics_manager.lua`.
- Persistente Statistikdatei `data/statistics.cfg` fuer:
  - Installationsdatum
  - Boot-Zaehler
  - Neustart-Zaehler
  - letzter Start
  - letzter Shutdown
- Allgemeine Informationen:
  - ShadowOS-Version
  - Installationsdatum
  - letztes Update
  - Anzahl Apps
  - Anzahl Dateien
  - Anzahl Themes
  - Anzahl Wallpaper
  - Anzahl Spiele
  - Anzahl Sprachen
- Systeminformationen:
  - Uptime
  - Starts
  - Neustarts
  - letzter Start
  - letzter Shutdown
  - Crash Reports
  - Log-Dateien
  - Backups
  - Snapshots
- Speicherinformationen:
  - Gesamtspeicher
  - belegter Speicher
  - freier Speicher
  - Belegung in Prozent
- Speicherwarnungen:
  - ueber 80 Prozent: gelb
  - ueber 90 Prozent: rot
- Speicheranalyse nach wichtigen Ordnern.
- Neue Einstellung: `Taskleisten-Speicheranzeige`.
- Taskleistenanzeige bei aktivierter Option: `DISK xx%`.
- Statistics-App ist im App-Manager registriert und startbar.
- Statistics-App funktioniert mit Computer- und Monitor-Eingaben.
- Update- und Installer-Build nehmen die neuen Dateien auf.

## Taskleistenanalyse

Die drei Striche `---` links neben Datum/Uhrzeit sind kein reines Deko-Element.

Aktuelle Funktion:

- `NET`, wenn Netzwerk aktiv ist.
- `---`, wenn Netzwerk offline ist.

Die Anzeige wurde deshalb nicht entfernt. Die neue Speicheranzeige wird bei aktivierter Option zusaetzlich eingeblendet:

- Beispiel: `--- DISK 20% 01.01.2000 6:22`

## Entwicklermodus Analyse

Aktueller Zweck:

- Der Entwicklermodus existiert als Setting `developer_mode`.
- Er kann in den Einstellungen ein- und ausgeschaltet werden.
- `system/developer_tools.lua` liefert Diagnoseinformationen.
- `apps/dev_tools.lua` zeigt Status, Events, Prozesse, Backups, Crash Reports und Monitore.
- `lib/shadow_api.lua` stellt Developer-Status und Eventliste bereit.

Aktuelle Funktionen:

- Anzeige, ob Developer Mode aktiv ist.
- Anzeige von Safe Mode, Redraw-Statistiken und Performancewerten.
- Anzeige von Events, Prozessen, Monitoren, Backups und Crash Reports.

Bewertung:

- Der Entwicklermodus ist teilweise implementiert.
- Er ist aktuell eher ein Diagnose-Schalter als ein echtes Rechte- oder Freischaltsystem.
- Menuepunkte werden dadurch noch nicht konsequent verborgen oder freigeschaltet.

Empfehlungen fuer spaeter:

- Log Viewer
- Crash Viewer
- Speicheranalyse-Detailansicht
- Update-Diagnose
- Debug-Menue
- Performance-Monitor
- ShadowNet-Diagnose

## Speicheranalyse

Aktuelle groesste Speicherbereiche im Projekt:

| Bereich | Dateien | Bytes |
| --- | ---: | ---: |
| `data/backups` | 1836 | 7643316 |
| `data/snapshots` | 11 | 5303897 |
| `system` | 38 | 185779 |
| `apps` | 35 | 109071 |
| `data/logs` | 8 | 39177 |
| `data/themes` | 4 | 1527 |
| `data/wallpapers` | 3 | 907 |
| `data/paint` | 3 | 505 |
| `data/notes` | 1 | 1 |

Bewertung:

- Backups und Snapshots sind klar die groessten Speicherverbraucher.
- Es wurde keine automatische Bereinigung implementiert, wie gefordert.
- Die Statistics-App nutzt Yield-Punkte und einen kurzen Cache, damit grosse Backup-Ordner keine CraftOS-Laufzeitfehler verursachen.

## Geaenderte Dateien

- `apps/settings.lua`
- `data/lang/de.lua`
- `data/lang/en.lua`
- `data/settings.cfg`
- `lib/shadow_api.lua`
- `system/desktop.lua`
- `system/kernel.lua`
- `system/settings.lua`
- `tools/build_full_installer.py`
- `tools/build_update_package.py`
- `tools/project_validator.py`
- `dist/shadowos_startup_installer.lua`
- `dist/shadowos_update.lua`
- `outputs/shadowos_startup_installer.lua`
- `outputs/shadowos_update.lua`

## Neue Dateien

- `apps/statistics.app`
- `apps/statistics.lua`
- `system/statistics_manager.lua`
- `tests/craftos/phase4_statistics_smoke.lua`
- `tests/reports/phase4_statistics_report.md`
- `data/statistics.cfg` wurde durch die CraftOS-Boot-Tests als Laufzeitdatei erzeugt.

## Tests

Build- und Validierungstests:

- `py tools/project_validator.py`: OK
- `py tools/build_full_installer.py`: OK
- `py tools/build_update_package.py`: OK

CraftOS-PC-Tests:

- `tests/craftos/phase4_statistics_smoke.lua`: OK
- `tests/craftos/update_package_smoke.lua`: OK
- `tests/craftos/installer_update_repair_smoke.lua`: OK
- `tests/craftos/phase3_smoke.lua`: OK
- `tests/craftos/phase2_desktop_editor_smoke.lua`: OK
- `tests/craftos/language_apps_smoke.lua`: OK
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- `tests/craftos/installer_touch_controls_smoke.lua`: OK
- `tests/craftos/installer_monitor_choice_smoke.lua`: OK
- `tests/craftos/installer_computer_setup_smoke.lua`: OK
- `tests/craftos/phase4_smoke.lua`: OK

Gepruefte Punkte:

- Statistics-App startet.
- Statistics-App rendert.
- Statistics-App ist im App-Manager sichtbar.
- Speicherwerte werden geliefert.
- Speicherwarnungen gelb/rot funktionieren.
- Backup- und Snapshot-Zaehler werden geliefert.
- Uptime und Boot-Zaehler funktionieren.
- Taskleisten-Speicheranzeige ist schaltbar.
- Taskleiste rendert mit Speicheranzeige.
- Computer-Modus funktioniert.
- Monitor-Modus wurde mit simulierten Mehrfachmonitoren getestet.
- Touch-Eingaben werden verarbeitet.
- Update-Paket enthaelt `apps/statistics.lua`.
- Update-Paket enthaelt `system/statistics_manager.lua`.
- Update-System-Kompatibilitaet getestet.
- Keine Crash Reports in `data/crashes` gefunden.
- Keine laufenden CraftOS-PC-Prozesse nach Testabschluss gefunden.

## Artefakte

Installer:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 385074 Bytes
- SHA256: `5248AC0EA0A7F808023EF938663A02124E13B023430883DBC6321EA5767F0FDB`
- Kopie: `outputs/shadowos_startup_installer.lua`
- Kopie identisch: ja

Update-Datei:

- Datei: `dist/shadowos_update.lua`
- Groesse: 356754 Bytes
- SHA256: `811EC48410E2220711C607382D928C8DA927F6F443A0DD23E2E0B15713E33C93`
- Kopie: `outputs/shadowos_update.lua`
- Kopie identisch: ja

## Bekannte Einschraenkungen

- `Letztes Update` ist `unbekannt`, solange auf einer Installation noch kein `data/update_manifest.cfg` existiert.
- Bei bestehenden Installationen ohne alte Statistikdatei wird `installed_at` beim ersten Start mit Phase 4 initialisiert.
- Die Monitor-Tests wurden in CraftOS-PC simuliert. Die finale Monitor-Abnahme in Minecraft/CC:Tweaked bleibt sinnvoll.
- Die Speicheranalyse ist bewusst lesend. Es findet keine automatische Bereinigung von Backups, Snapshots oder Logs statt.

## Empfehlungen

- Backups und Snapshots sollten in einer spaeteren Infrastruktur-Runde optional im UI sichtbar verwaltet werden.
- Developer Mode sollte spaeter klar zwischen Diagnoseanzeige und Freischaltung von Entwicklerwerkzeugen unterscheiden.
- Statistics kann spaeter als Grundlage fuer Performance-Monitor, Log Viewer und Update-Diagnose dienen.

## Roadmap

- Phase 1: abgeschlossen.
- Update-Infrastruktur: abgeschlossen.
- Phase 2: abgeschlossen.
- Phase 3: abgeschlossen und freigegeben.
- Phase 4: abgeschlossen.

Naechster geplanter Schritt laut Roadmap:

- Phase 5 - Changelog-System

Keine automatische Fortsetzung. Es wird auf ausdrueckliche Freigabe gewartet.
