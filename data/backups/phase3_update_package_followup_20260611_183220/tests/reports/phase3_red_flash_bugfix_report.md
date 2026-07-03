# ShadowOS Phase 3 Kurzbericht: Roter Fehlerhintergrund

Datum: 2026-06-11

Status: letzter Phase-3-Bugfix abgeschlossen. Phase 4 wurde nicht begonnen.

## Backup und Snapshot

- Backup: `data/backups/phase3_bugfix_red_flash_20260611_173706`
- Snapshot: `data/snapshots/phase3_bugfix_red_flash_20260611_173706.json`
- Snapshot-Dateien: 161

## Ursache

Der rote Fehlerzustand war zeitlich auf ca. 0,25 Sekunden begrenzt, aber nach Ablauf wurde kein eigener Redraw erzwungen. Dadurch konnte der zuletzt gezeichnete rote Frame sichtbar stehenbleiben, bis spaeter ein anderer Redraw ausgelöst wurde.

## Fix

- Der rote Flash besitzt jetzt einen eigenen Timer.
- Nach Ablauf wird `lock_flash_until` zurueckgesetzt.
- Der Sperrbildschirm wird sofort neu gezeichnet.
- Mehrere falsche Passwoerter hintereinander bekommen jeweils einen neuen Flash-Timer.
- Beim Sperren und Entsperren werden Flash-Timer und Flash-Zustand bereinigt.

## Geaenderte Dateien

- `system/kernel.lua`
- `tests/craftos/phase3_smoke.lua`

## Testergebnisse

Erfolgreich getestet:

- Falsches Passwort: OK
- Mehrfach falsches Passwort hintereinander: OK
- Roter Flash endet automatisch: OK
- Fehlermeldung bleibt kurz sichtbar: OK
- Richtiges Passwort danach: OK
- Computer-Modus: OK
- Monitor-Modus: OK
- Touch-Eingaben: OK
- Bildschirmtastatur: OK

CraftOS-PC-Tests:

- `tests/craftos/phase3_smoke.lua`: OK
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- `tests/craftos/installer_touch_controls_smoke.lua`: OK
- `tests/craftos/installer_monitor_choice_smoke.lua`: OK
- `tests/craftos/update_package_smoke.lua`: OK
- `tests/craftos/manual_acceptance.lua`: OK

Weitere Pruefungen:

- Projekt-Validator: OK
- Keine Crash-Reports gefunden.
- Keine laufenden CraftOS-PC-Prozesse nach Testende.

## Artefakte

- Installer: `dist/shadowos_startup_installer.lua`
  - Groesse: 365142 Bytes
  - SHA256: `E290796B593D0828DA8BB9B578EF66013029BD8AC1DC9E0525D648DCE1E52E89`
- Update-Datei: `dist/shadowos_update.lua`
  - Groesse: 336825 Bytes
  - SHA256: `89EB4DFC4160AF16F8DA06D1667FE8B7B761633B64D3CAC9C4247DFAD1443036`

## Abschluss

Der rote Fehlerhintergrund bleibt nicht mehr dauerhaft bestehen. Phase 3 kann nach manueller Abnahme als vollstaendig abgeschlossen betrachtet werden.
