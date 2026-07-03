# ShadowOS Phase 2 Bugfix-Bericht: Layout laden und Icon-Abstaende

Datum: 2026-06-11

## Status

Phase 2 ist weiterhin in Bearbeitung und wurde nicht automatisch freigegeben.

Phase 3 wurde nicht begonnen.

## Backup und Snapshot

- Backup: `data/backups/phase2_bugfix_layout_spacing_20260611_084704`
- Snapshot: `data/snapshots/phase2_bugfix_layout_spacing_20260611_084704.json`
- Snapshot-Dateien: 161

## Behobene Probleme

### Problem 1 - Layout laden

Ursache:

- `Layout speichern` hat bisher nur die laufende Datei `data/desktop_icons.cfg` erneut geschrieben.
- Beim anschliessenden Verschieben wurde dieselbe Datei wieder aktualisiert.
- `Layout laden` konnte dadurch keinen aelteren gespeicherten Stand wiederherstellen.

Fix:

- Neuer separater Layout-Speicher: `data/desktop_layout.cfg`.
- `Layout speichern` schreibt jetzt einen echten Wiederherstellungspunkt.
- `Layout laden` stellt diesen Stand wieder her und schreibt ihn danach in `data/desktop_icons.cfg`.
- Desktop-Konfigurationen wie automatische Sortierung, Icon-Abstand und Edit-Modus werden mitgespeichert.
- Die neue Layout-Datei wird bei Installer-/Update-Backups, Snapshots und Preserve-Regeln beruecksichtigt.

### Problem 2 - Icon-Abstaende

Ursache:

- Die Abstandsstufe hatte nur einen schwachen Effekt auf den Spaltenversatz.
- Der vertikale Reihenabstand blieb praktisch unveraendert.

Fix:

- `Klein`, `Normal` und `Gross` beeinflussen jetzt sichtbar:
  - vertikalen Reihenabstand
  - horizontalen Spaltenabstand
- Der Desktop wird nach Aenderung der Abstandsstufe weiterhin direkt neu angeordnet, wenn automatische Sortierung aktiv ist.

## Geaenderte Dateien

- `system/desktop_icons.lua`
- `lib/shadow_api.lua`
- `apps/settings.lua`
- `tests/craftos/phase2_desktop_editor_smoke.lua`
- `docs/desktop_editor.md`
- `tools/build_full_installer.py`
- `tools/build_update_package.py`
- `dist/shadowos_startup_installer.lua`
- `outputs/shadowos_startup_installer.lua`
- `dist/shadowos_update.lua`
- `outputs/shadowos_update.lua`

## Neue Dateien

- `tests/reports/phase2_layout_spacing_bugfix_report.md`

Hinweis: `data/desktop_layout.cfg` ist eine benutzerspezifische Laufzeitdatei und wird erst durch `Layout speichern` erzeugt.

## Entfernte Dateien

Keine Dateien entfernt.

## Build

Vollinstaller:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 354974 Bytes
- SHA256: `748F76B07713C5E4D6F974663B23BEA53A9ACD42AC026E222E9AE110D37F7A7D`

Update-Paket:

- Datei: `dist/shadowos_update.lua`
- Groesse: 326728 Bytes
- SHA256: `71A66F2AD684F15E6001A118D31A5CBFCB901B039D3D67491FF45ECD88DFA3B4`
- Ergebnis: Update-Datei funktioniert weiterhin.

## Tests

CraftOS-PC-Tests erfolgreich:

- `phase2_desktop_editor_smoke.lua` -> `PHASE2_DESKTOP_EDITOR_OK`
- `phase2_smoke.lua` -> `PHASE2_SMOKE_OK`
- `setup_touch_round_smoke.lua` -> `SETUP_TOUCH_ROUND_SMOKE_OK`
- `installer_touch_controls_smoke.lua` -> `INSTALLER_TOUCH_CONTROLS_OK`
- `installer_monitor_choice_smoke.lua` -> `INSTALLER_MONITOR_CHOICE_OK`
- `installer_computer_setup_smoke.lua` -> `INSTALLER_COMPUTER_SETUP_OK`
- `installer_update_repair_smoke.lua` -> `INSTALLER_UPDATE_REPAIR_OK`
- `update_package_smoke.lua` -> `UPDATE_PACKAGE_SMOKE_OK`
- `language_apps_smoke.lua` -> `LANGUAGE_APPS_SMOKE_OK`
- `storage_resilience_smoke.lua` -> `STORAGE_RESILIENCE_SMOKE_OK`
- `manual_acceptance.lua` -> `MANUAL_ACCEPTANCE_OK`

Gezielte Phase-2-Pruefungen:

- Layout speichern erzeugt `data/desktop_layout.cfg`.
- Nach erneutem Verschieben stellt `Layout laden` die gespeicherte Position wieder her.
- Gespeicherte Positionen bleiben nach Neustart erhalten.
- Kleine und grosse Icon-Abstaende erzeugen sichtbar unterschiedliche Positionen.
- Monitor-/Touch-Smoke bleibt gruen.
- Update-System-Smoke bleibt gruen.

Validator:

- `PHASE6_VALIDATOR_OK`
- Gepruefte Dateien: 116
- Gepruefte Ordner: 21

Zusatzpruefung:

- Keine Crashreports gefunden.
- Keine laufenden CraftOS-PC-Prozesse nach Testabschluss.

## Bekannte Einschraenkungen

- Mehrere Desktop-Monitore werden weiterhin gespiegelt. Die aktuelle Phase-2-Korrektur aendert daran nichts.
- Monitor-Touch nutzt weiterhin das stabile Zweitouch-Verhalten: Icon antippen, Zielposition antippen.
- `data/desktop_layout.cfg` existiert erst, nachdem der Benutzer mindestens einmal `Layout speichern` ausgefuehrt hat.

## Empfehlung

Die beiden gemeldeten Phase-2-Probleme sind behoben und die Regressionstests sind gruen.

Empfehlung: Phase 2 kann erneut manuell getestet und danach abgenommen werden.

## Roadmap

- Phase 2 ist korrigiert, aber wartet weiterhin auf Benutzerfreigabe.
- Naechster geplanter Schritt nach Freigabe: Phase 3 - Sperrbildschirm & Bildschirmschoner.
- Keine automatische Fortsetzung.
- Es wird auf Freigabe des Benutzers gewartet.
