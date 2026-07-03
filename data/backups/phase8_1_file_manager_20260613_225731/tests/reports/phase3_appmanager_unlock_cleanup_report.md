# ShadowOS Phase 3 Kurzbericht: App-Manager und Unlock-Cleanup

Datum: 2026-06-11

Status: Phase-3-Restfixes abgeschlossen. Phase 4 wurde nicht begonnen.

## Backup und Snapshot

- Backup: `data/backups/phase3_bugfix_apps_unlock_clean_20260611_174555`
- Snapshot: `data/snapshots/phase3_bugfix_apps_unlock_clean_20260611_174555.json`
- Snapshot-Dateien: 163

## Ursache

### Apps fehlen im App-Manager

Die Apps waren registriert und funktionierten, aber der App-Manager zeichnete nur die ersten sichtbaren Zeilen. Es gab keinen Scroll-Offset fuer spaetere Treffer in der sortierten Gesamtliste. Dadurch konnten Apps wie `games`, `calculator` und besonders `terminal` je nach Fensterhoehe oder Monitorhoehe aus dem sichtbaren Bereich fallen.

### "Passwort falsch" bleibt auf Desktop sichtbar

Der Lockscreen zeigte die Fehlermeldung lokal an, schrieb sie aber zusaetzlich als globale Desktop-Benachrichtigung. Nach erfolgreichem Entsperren war der Lockscreen-Status geloescht, die Desktop-Notification konnte aber noch sichtbar bleiben.

## Fix

- App-Manager zeigt jetzt einen scrollenden sichtbaren Bereich um die aktuelle Auswahl.
- Klicks auf sichtbare Zeilen werden korrekt auf den echten App-Index abgebildet.
- Standard-Apps `terminal`, `calculator` und `games` werden im App-Manager gefunden, angezeigt und koennen ueber die Desktop-Checkbox ein-/ausgeblendet werden.
- Falsche Passwortversuche erzeugen keine globale Desktop-Notification mehr.
- Unlock loescht Lock-Meldung, Flash-Zustand und Eingabepuffer; danach wird der Desktop sauber neu gezeichnet.
- Der Phase-3-Smoke-Test stellt Settings, Monitor-Layout und Desktop-Icons nach Testende wieder her.

## Geaenderte Dateien

- `apps/app_manager.lua`
- `system/kernel.lua`
- `tests/craftos/phase3_smoke.lua`
- `data/desktop_icons.cfg` nur in Format/Serialisierung beruehrt; Positionen/Inhalt entsprechen dem gesicherten Default.

## Testergebnisse

Erfolgreich getestet:

- Falsches Passwort zeigt Meldung.
- Korrektes Passwort danach entsperrt.
- Desktop ist nach Unlock sauber.
- Keine alte Meldung `Passwort falsch` auf dem Desktop.
- `calculator` sichtbar im App-Manager.
- `terminal` sichtbar im App-Manager.
- `games` sichtbar im App-Manager.
- Ein-/Ausblenden ueber App-Manager funktioniert.
- Desktop-Synchronisierung funktioniert.
- Computer-Modus funktioniert.
- Monitor-Modus funktioniert.
- Touch-Eingaben funktionieren.
- Bildschirmtastatur funktioniert.
- Keine neuen Crash-Reports.

CraftOS-PC-Regression:

- `tests/craftos/phase3_smoke.lua`: OK
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- `tests/craftos/installer_touch_controls_smoke.lua`: OK
- `tests/craftos/installer_monitor_choice_smoke.lua`: OK
- `tests/craftos/update_package_smoke.lua`: OK
- `tests/craftos/manual_acceptance.lua`: OK
- `tests/craftos/language_apps_smoke.lua`: OK
- `tests/craftos/phase2_desktop_editor_smoke.lua`: OK

Weitere Pruefungen:

- Projekt-Validator: OK
- Keine Crash-Reports gefunden.
- Keine laufenden CraftOS-PC-Prozesse nach Testende.

## Artefakte

- Installer: `dist/shadowos_startup_installer.lua`
  - Groesse: 365744 Bytes
  - SHA256: `A654ECA10D6BB996A52CEB8F7CAB1FD4B9FAA233324110188AA57FED37172612`
- Update-Datei: `dist/shadowos_update.lua`
  - Groesse: 337450 Bytes
  - SHA256: `4EACF30CFCB9C8AAF94F1B467EEE163287D464EBB3718F1FCAA85673898B6196`

## Bekannte Einschraenkungen

- Auf reinen Touch-Monitoren bleiben Suche und Kategorien die wichtigste Bedienung fuer lange App-Listen. Die neue Scroll-Logik stellt sicher, dass per Auswahl/Filter sichtbare Apps korrekt angezeigt und geklickt werden.

## Abschluss

Die gemeldeten Restpunkte sind behoben und getestet. Wenn im manuellen Test keine weiteren Probleme auftreten, kann Phase 3 als vollstaendig abgeschlossen betrachtet werden.
