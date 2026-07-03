# ShadowOS Bericht: Setup, Touch, Sprache, Sperre und Desktop

Stand: 2026-06-10

## Ergebnis

Die Entwicklungsrunde wurde umgesetzt und mit CraftOS-PC getestet.

Backup vor Aenderungen:

- `data/backups/dev_round_setup_touch_20260610_021457`

Neu gebauter Installer:

- `dist/shadowos_startup_installer.lua`
- `outputs/shadowos_startup_installer.lua`
- Groesse: `333181` Bytes
- SHA256: `EF8ED997649F5EF4951291D4A557C4D5E92F7EF59FEAA6C9072F5C1711C70E5C`

## Geaenderte Dateien

- `README.md`
- `ShadowOS_ProjectAnalysis_And_Roadmap.md`
- `apps/app_manager.lua`
- `apps/calculator.lua`
- `apps/chat.lua`
- `apps/notes.lua`
- `apps/printer.lua`
- `apps/settings.lua`
- `apps/terminal.lua`
- `data/lang/de.lua`
- `data/lang/en.lua`
- `data/settings.cfg`
- `dist/shadowos_startup_installer.lua`
- `outputs/shadowos_startup_installer.lua`
- `lib/shadow_api.lua`
- `system/desktop.lua`
- `system/desktop_icons.lua`
- `system/kernel.lua`
- `system/language_manager.lua`
- `system/on_screen_keyboard.lua`
- `system/screensaver_manager.lua`
- `system/settings.lua`
- `tests/craftos/installer_computer_setup_smoke.lua`
- `tests/craftos/installer_monitor_choice_smoke.lua`
- `tests/craftos/language_apps_smoke.lua`
- `tests/craftos/setup_touch_round_smoke.lua`
- `tools/build_full_installer.py`
- `tools/project_validator.py`

Entfernt in der damaligen Runde:

- die dritte Sprachdatei
- ein veralteter Sprach-/App-Testbericht

## Entfernte Sprachkomponenten

- Sprachmanager unterstuetzt nur noch `de` und `en`.
- Sprachdateien existieren nur noch fuer Deutsch und Englisch.
- Einstellungen zeigen keine dritte Sprache mehr an.
- Ueberholte Sonderlogik fuer Anzeigeoptionen wurde entfernt.
- Hinweise und Dokumentationsstellen zur entfernten Sprache wurden aus aktiven Dateien entfernt.
- Aktiver Suchlauf gegen Code, Tests, Dokumentation und Installer-Artefakte war ohne Treffer. Ausgenommen ist nur das bewusst erhaltene Backup.

## Installer und Setup-Wizard

Der Installer bleibt zweistufig:

1. Anzeigeziel auswaehlen: Computer, Monitor oder alle Monitore.
2. Ersteinrichtung mit Sprache, Theme, Wallpaper, UI-Skalierung, Hostname, Benutzername, Anzeigename, Passwortoption, Passwort, Boot-/Shutdown-Optionen, Soundoptionen, Bildschirmschoner und Desktop-Icons.

Die gewaehlten Einstellungen werden nach der Installation in `data/settings.cfg`, `data/monitor_layout.cfg` und `data/desktop_icons.cfg` gespeichert.

Fix in dieser Runde:

- Wenn ein Monitor vorhanden ist, aber `0 = Computer` gewaehlt wird, wird jetzt explizit `terminal = "desktop"` gespeichert.
- Die Desktop-Icon-Auswahl im Setup filtert jetzt korrekt. Vorher wurden nicht gewaehlte Icons trotzdem geschrieben.
- `tools/build_full_installer.py` schreibt jetzt `dist` und `outputs` synchron, damit keine veraltete Installer-Kopie zurueckbleibt.

## Bildschirmtastatur-Analyse

Bewertung: realistisch und zuverlaessig genug fuer ShadowOS, wenn sie modular und schlicht bleibt.

- `monitor_touch` liefert Monitorseite sowie `x/y`-Koordinaten und ist fuer Buttons und virtuelle Tasten nutzbar.
- Textfelder koennen sinnvoll befuellt werden, wenn ShadowOS selbst Fokus und Eingabepuffer verwaltet.
- Sonderzeichen sind moeglich, sollten aber auf CC:Tweaked-taugliche ASCII-Zeichen begrenzt bleiben.
- Mehrere Monitore funktionieren fuer gespiegelte Ausgabe; getrennte Arbeitsflaechen brauchen spaeter pro Monitor eigene Fokus-/Fensterzustandsdaten.
- Performance bleibt stabil, solange die Tastatur nur bei Bedarf zeichnet und nicht dauerhaft mit hoher Frequenz animiert.

Umgesetzt:

- Neues Modul `system/on_screen_keyboard.lua`.
- Buchstaben, Zahlen, `.`, `-`, `_`, Leerzeichen, Backspace, OK und Abbrechen.
- Verschiebung ueber Titelzeile und Positionsbegrenzung.
- API-Zugriff ueber `shadow.openKeyboard(...)`.
- Eingebunden in Terminal, Chat, Notes, Printer, Calculator und App-Manager-Suche.
- Installer nutzt eigene klickbare Setup-Auswahl und Tastatur-Logik fuer Textschritte.

## PC Sperren und Bildschirmschoner

Umgesetzt:

- Startmenue enthaelt `PC sperren`.
- Kernel besitzt Lock-State und verdeckt Desktop/Fenster im gesperrten Zustand.
- Entsperren ohne Passwort per Klick/Taste.
- Entsperren mit Passwort per Tastatur oder Bildschirmtastatur.
- Neuer `system/screensaver_manager.lua`.
- Bildschirmschoner: `Matrix-Rain`, `Starfield`, `ShadowOS Logo`.
- Einstellungen koennen Bildschirmschoner aktivieren/deaktivieren, wechseln und eine Vorschau anzeigen.

## App-Manager und Desktop-Verwaltung

Bugfix:

- Klick auf eine App im App-Manager startet jetzt die korrekt angeklickte App.
- Der App-Manager oeffnet sich nicht mehr erneut, wenn eine andere App ausgewaehlt wurde.

Erweiterung:

- Checkbox links neben Apps steuert Desktop-Sichtbarkeit.
- Desktop wird nach Aenderungen sofort aktualisiert.
- Icons koennen automatisch neu angeordnet werden.
- Einstellungen enthalten `Desktop-Einstellungen` mit Auto-Sortierung, Icon-Abstand, Neu-Anordnung, Reset und schrittweiser Icon-Verschiebung.

## Testergebnisse

CraftOS-PC:

- `CraftOS-PC_console.exe` Version `2.8.3.0`

Erfolgreiche Marker:

- `PHASE6_VALIDATOR_OK`
- `LANGUAGE_APPS_SMOKE_OK`
- `SETUP_TOUCH_ROUND_SMOKE_OK`
- `INSTALLER_MONITOR_CHOICE_OK`
- `INSTALLER_COMPUTER_SETUP_OK`
- `STORAGE_RESILIENCE_SMOKE_OK`

Geprueft:

- Deutsch/Englisch funktionieren.
- Entfernte Sprache ist aus aktivem Code, Tests, Dokumentation und Installer-Artefakten entfernt.
- Setup-Wizard speichert Werte.
- Setup auf Monitor funktioniert.
- Setup auf Computer funktioniert.
- Monitor-Auswahl wird persistent gespeichert.
- Bildschirmtastatur-Modul funktioniert und ist verschiebbar.
- PC sperren und Entsperren funktioniert.
- Bildschirmschoner sind setzbar und renderbar.
- App-Manager startet die ausgewaehlte App korrekt.
- Desktop-Checkboxen im App-Manager funktionieren.
- Desktop-Icons werden automatisch angeordnet.
- Logger-/Speicherresilienz bleibt stabil; `Out of space` fuehrt nicht zum Crash.
- Keine neuen Crash-Reports im Projekt.
- Keine laufenden CraftOS-PC-Prozesse nach Abschluss.

## Risiken und offene Punkte

- Mehrere Monitore werden weiterhin gespiegelt und noch nicht als getrennte Arbeitsflaechen verwaltet.
- Die Bildschirmtastatur ist funktional, aber noch kein vollwertiges Layout-System mit Shift-/Symbolseiten.
- Automatischer Bildschirmschoner nach Inaktivitaet ist vorbereitet, aber noch nicht aktiviert.
- Desktop-Icon-Freiverschiebung ist in den Einstellungen schrittweise umgesetzt; echte Drag-and-drop-Bedienung kann spaeter folgen.
- Passwortspeicherung ist funktional, aber noch nicht gehasht. Fuer echte Sicherheitsanforderungen sollte spaeter Hashing eingefuehrt werden.

## Empfehlung zur Abnahme

Abnahme empfohlen.

Empfohlener manueller Ingame-Nachtest:

- Installer per Pastebin holen.
- Einmal Computer-Setup waehlen.
- Einmal Monitor-Setup waehlen.
- Bildschirmtastatur in Terminal/Chat/Notes pruefen.
- PC sperren und mit/ohne Passwort entsperren.
- App-Manager-Checkboxen fuer Desktop-Icons pruefen.
