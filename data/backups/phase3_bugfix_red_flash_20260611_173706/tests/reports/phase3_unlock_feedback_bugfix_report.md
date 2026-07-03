# ShadowOS Phase 3 Bugfix-Bericht: Entsperren und Passwort-Feedback

Datum: 2026-06-11

Status: Phase-3-Bugfix abgeschlossen. Phase 3 bleibt bis zur manuellen Freigabe des Benutzers nicht freigegeben. Phase 4 wurde nicht begonnen.

## Backup und Snapshot

- Backup erstellt: `data/backups/phase3_bugfix_unlock_feedback_20260611_171744`
- Snapshot erstellt: `data/snapshots/phase3_bugfix_unlock_feedback_20260611_171744.json`
- Snapshot-Dateien: 9293

## Ursache des Bugs

Der Sperrbildschirm verglich das eingegebene Passwort direkt mit dem gespeicherten Wert. Dadurch konnten unsichtbare Steuerzeichen oder fuehrende/nachgestellte Leerzeichen aus Speicherung oder Eingabe den Vergleich verhindern, obwohl die sichtbare Eingabe korrekt war.

Zusaetzlich gab es bisher keinen eigenen Fehlerzustand fuer fehlgeschlagene Entsperrversuche. Ein falsches Passwort blieb deshalb zwar gesperrt, zeigte aber keine klare Rueckmeldung an.

Der Screensaver-Uebergang wurde erneut geprueft. Touch-, Maus- oder Tastatureingaben beenden den Screensaver zuerst und fuehren danach in den Sperrbildschirm. Das eigentliche Entsperren erfolgt erst im naechsten Eingabeschritt.

## Geaenderte Dateien

- `system/kernel.lua`
  - Passwort-Normalisierung ergaenzt.
  - Entsperrvergleich fuer Tastatur- und Bildschirmtastatur-Eingaben vereinheitlicht.
  - Fehlerzustand fuer falsches Passwort ergaenzt.
  - Kurzzeitige rote Flash-Rueckmeldung ergaenzt.
  - Lock-Status, Screensaver-Status und Unlock-State werden beim Entsperren sauber zurueckgesetzt.
  - Systeminfo um sichtbare Lock-Feedback-Zustaende erweitert.
- `data/lang/de.lua`
  - Text `lock.wrong_password = "Passwort falsch"` ergaenzt.
- `data/lang/en.lua`
  - Text `lock.wrong_password = "Wrong password"` ergaenzt.
- `tests/craftos/phase3_smoke.lua`
  - Tests fuer falsches Passwort, rotes Feedback, deutsche/englische Fehlermeldung, korrektes Passwort, Monitor-Entsperren, Bildschirmtastatur und Timeout-Verhalten erweitert.

## Build-Artefakte

- Installer: `dist/shadowos_startup_installer.lua`
  - Groesse: 364458 Bytes
  - SHA256: `60CA8AF1B96F85085121DEF050186CD61CE92A9DEFDB3A1D2858C1B4FB766085`
- Update-Datei: `dist/shadowos_update.lua`
  - Groesse: 336141 Bytes
  - SHA256: `7F14DD7DAA6CF80BD9AE3D1985E55B75E0B67F68A6BC3FC90D05307CC63D67E4`

Identische Kopien wurden auch nach `outputs/` geschrieben.

## Testergebnisse

Alle folgenden CraftOS-PC-Tests liefen erfolgreich:

- `tests/craftos/phase3_smoke.lua`: OK
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- `tests/craftos/display_animation_smoke.lua`: OK
- `tests/craftos/installer_touch_controls_smoke.lua`: OK
- `tests/craftos/installer_monitor_choice_smoke.lua`: OK
- `tests/craftos/installer_computer_setup_smoke.lua`: OK
- `tests/craftos/installer_update_repair_smoke.lua`: OK
- `tests/craftos/update_package_smoke.lua`: OK
- `tests/craftos/language_apps_smoke.lua`: OK
- `tests/craftos/storage_resilience_smoke.lua`: OK
- `tests/craftos/phase2_desktop_editor_smoke.lua`: OK
- `tests/craftos/phase2_smoke.lua`: OK
- `tests/craftos/manual_acceptance.lua`: OK

Zusaetzliche Pruefungen:

- Projekt-Validator: OK (`PHASE6_VALIDATOR_OK`, 117 Dateien, 21 Ordner)
- Keine neuen Crash-Reports gefunden.
- Keine laufenden CraftOS-PC-Prozesse nach den Tests.

## Gepruefte Phase-3-Punkte

- Passwort setzen: OK
- Falsches Passwort bleibt gesperrt: OK
- Sichtbare Meldung bei falschem Passwort: OK
- Deutsche Meldung: `Passwort falsch`: OK
- Englische Meldung: `Wrong password`: OK
- Roter Kurz-Flash bei falschem Passwort: OK
- Richtiges Passwort entsperrt: OK
- Entsperren mit Bildschirmtastatur: OK
- Entsperren auf Monitor via Touch: OK
- Screensaver verlassen: OK
- Uebergang Screensaver zu Sperrbildschirm: OK
- Timeout `Nie`: OK
- Timeout `1 Minute`: OK
- Timeout `5 Minuten` wartet korrekt: OK
- Timeout startet nicht waehrend Eingabe: OK
- Timeout startet nicht waehrend App-Interaktion: OK
- Update-Datei weiterhin gueltig: OK

## Bekannte Einschraenkungen

- Der rote Flash ist bewusst sehr kurz und wird nur fuer den unmittelbaren Fehlversuch angezeigt.
- Der automatisierte Test simuliert mehrere Monitor-Szenarien mit Fake-Monitoren. Der manuelle Ingame-Test auf echten CC:Tweaked-Monitoren bleibt fuer die finale Abnahme wichtig.
- Der erste Klick oder Touch bei aktivem Screensaver beendet nur den Screensaver. Danach erscheint der Sperrbildschirm; die Entsperraktion erfolgt anschliessend.

## Empfehlung

Die gemeldeten Phase-3-Bugs sind behoben und automatisiert getestet. Empfehlung: neues Update-Paket oder neuen Installer in der echten Minecraft-/CC:Tweaked-Welt testen, besonders:

- Falsches Passwort mit sichtbarer Meldung.
- Richtiges Passwort ueber Bildschirmtastatur.
- Screensaver durch Monitor-Touch verlassen.
- Danach korrekt entsperren.

Keine automatische Fortsetzung. Naechster Roadmap-Schritt nach manueller Freigabe von Phase 3 waere weiterhin Phase 4 - ShadowOS Statistics.
