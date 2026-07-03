# ShadowOS Phase 3 Nachtrag: Update-Paket-Pruefung App-Manager-Fixes

Datum: 2026-06-11

Status: Nachpruefung der Phase-3-Bugfixrunde abgeschlossen. Phase 4 wurde nicht begonnen.

## Ergebnis

Die lokal aktuelle Datei `dist/shadowos_update.lua` enthaelt die Phase-3-Bugfixes fuer:

- `apps/app_manager.lua`
- `system/kernel.lua`

Die Dateien werden beim Update nicht bewusst ausgelassen. Beide Pfade sind nicht in der Preserve-Liste und werden vom Update-Payload geschrieben.

## Gepruefte Inhalte im Update-Paket

In `dist/shadowos_update.lua` vorhanden:

- `apps/app_manager.lua`
  - enthaelt `function self:first_visible(max_rows)`
  - enthaelt die Scroll-/Sichtbereichslogik fuer laengere App-Listen
- `system/kernel.lua`
  - enthaelt den Lock-Flash-Timer
  - enthaelt den entfernten globalen Desktop-Notification-Pfad fuer `Passwort falsch`

## Preserve-/Auslassliste

Bewusst erhalten und nicht ueberschrieben werden unter anderem:

- `data/settings.cfg`
- `data/desktop_icons.cfg`
- `data/desktop_layout.cfg`
- `data/app_state.cfg`
- `data/contacts.cfg`
- `data/chat_history.cfg`
- `data/logs/`
- `data/backups/`
- `data/snapshots/`
- zukuenftige ShadowNet-/Netzwerk-/Shared-Daten

Wichtig: Diese Daten koennen Desktop-Sichtbarkeit und Benutzerlayout erhalten, aber sie ueberschreiben nicht den Code von `apps/app_manager.lua` oder `system/kernel.lua`.

## Altstand-Update-Test

Getestet wurde:

1. Alte Installation aus Backup `data/backups/phase3_bugfix_apps_unlock_clean_20260611_174555` vorbereitet.
2. Aktuelle `dist/shadowos_update.lua` als `/shadowos_update.lua` in den simulierten CraftOS-Computer kopiert.
3. Update ausgefuehrt.
4. Danach geprueft:
   - `apps/app_manager.lua` wurde aktualisiert.
   - `system/kernel.lua` wurde aktualisiert.
   - `terminal` ist registriert.
   - `calculator` ist registriert.
   - `games` ist registriert.
   - Alle drei Apps sind im App-Manager auffindbar.
   - Alle drei Apps koennen ueber den App-Manager auf dem Desktop ein-/ausgeblendet werden.

Testergebnis:

- `tests/craftos/update_phase3_appmanager_smoke.lua`: OK
- `tests/craftos/update_package_smoke.lua`: OK
- `tests/craftos/phase3_smoke.lua`: OK
- `tests/craftos/setup_touch_round_smoke.lua`: OK
- Projekt-Validator: OK
- Keine Crash-Reports gefunden.
- Keine laufenden CraftOS-PC-Prozesse nach Testende.

## Bewertung der bisher verwendeten Update-Datei

Die lokal aktuelle Update-Datei ist nicht fehlerhaft. Sie enthaelt die Fixes und aktualisiert eine bestehende Installation korrekt.

Wenn ingame weiterhin `Spiele`, `Rechner` und `Terminal` fehlen, ist sehr wahrscheinlich eine dieser Ursachen zutreffend:

- Es wurde eine aeltere `shadowos_update.lua` verwendet.
- Die Datei wurde aus einem anderen Pfad kopiert als `dist/shadowos_update.lua`.
- Das Update wurde nicht im Root der echten ShadowOS-Installation ausgefuehrt.
- Auf dem Computer existieren mehrere ShadowOS-Kopien und aktualisiert wurde die falsche Kopie.
- Die App-Liste ist lang; auf kleinen Monitoren muss die App per Suche/Kategorie/Auswahl sichtbar gemacht werden. Der aktuelle App-Manager kann sie danach anzeigen und anklicken.

## Aktuelle Artefakte

- Update-Datei: `dist/shadowos_update.lua`
  - Groesse: 337450 Bytes
  - SHA256: `4EACF30CFCB9C8AAF94F1B467EEE163287D464EBB3718F1FCAA85673898B6196`
- Kopie: `outputs/shadowos_update.lua`
  - Groesse: 337450 Bytes
  - SHA256: `4EACF30CFCB9C8AAF94F1B467EEE163287D464EBB3718F1FCAA85673898B6196`
- Installer: `dist/shadowos_startup_installer.lua`
  - Groesse: 365744 Bytes
  - SHA256: `A654ECA10D6BB996A52CEB8F7CAB1FD4B9FAA233324110188AA57FED37172612`

## Nutzungshinweis

Fuer eine bestehende Installation:

1. `dist/shadowos_update.lua` auf den Computer kopieren.
2. Datei im Root der bestehenden ShadowOS-Installation ablegen, z. B. `/shadowos_update.lua`.
3. Dort ausfuehren:

```text
shadowos_update.lua
```

Wenn ShadowOS in einem Unterordner installiert wurde, muss die Update-Datei in genau diesem Ordner liegen und von dort gestartet werden.

## Abschluss

Die Phase-3-App-Manager-Fixes sind im aktuellen Update-Paket enthalten und wurden erfolgreich gegen einen Altstand getestet. Es wurde keine Roadmap-Phase gestartet.
