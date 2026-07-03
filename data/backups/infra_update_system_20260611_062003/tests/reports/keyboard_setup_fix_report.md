# ShadowOS Bericht: Bildschirmtastatur und Setup-Weiter-Button

Datum: 2026-06-11

## Anlass

Nach dem Ingame-Test wurden zwei Fehler gemeldet:

- Bildschirmtastatur: Touch-Zuordnung war um etwa eine Taste verschoben, z. B. A erzeugte S.
- Setup-Wizard: Der Weiter-Button war teilweise nicht klickbar.

## Ursache

- Die Bildschirmtastatur im Installer wurde optisch ab X=3 gezeichnet, das Mapping rechnete aber mit X=2. Dadurch entstand die Verschiebung.
- In Texteingabe-Schritten des Setup-Wizards wurden die von `draw_setup()` erzeugten Button-Boxen nicht ausgewertet. Der untere Weiter-Button konnte dadurch nicht zuverlässig reagieren.
- Auf kleinen Monitoren konnten Auswahlzeilen und Button-Zeile nah beieinander liegen. Die Eingabelogik behandelte teilweise Listen-/Icon-Zeilen vor den Setup-Buttons.

## Umsetzung

- `system/on_screen_keyboard.lua`
  - `Keyboard:key_at(...)` als testbare Mapping-Methode ergänzt.
  - Eingabelogik nutzt jetzt dieselbe Mapping-Methode.

- `tools/build_full_installer.py`
  - Tolerante Setup-Button-Erkennung ergänzt.
  - Setup-Buttons werden vor Listen-/Icon-/Keyboard-Elementen geprüft.
  - Installer-Tastatur-Offset auf die gezeichnete Position angepasst.
  - Kompaktes Monitor-Layout für Texteingabe-Schritte stabilisiert.

- `tests/craftos/setup_touch_round_smoke.lua`
  - Direkte Mapping-Tests für A und S ergänzt.

- `tests/craftos/installer_touch_controls_smoke.lua`
  - Neuer End-to-End-Test für Monitor-Touch im Installer.
  - Prüft: Weiter-Button, Touch-Tastatur-A-Mapping, Setup-Speicherung und Monitor-Ziel.

- `tools/project_validator.py`
  - Neuer Installer-Touch-Test in Pflichtdateien aufgenommen.

## Build

- Installer neu gebaut:
  - `dist/shadowos_startup_installer.lua`
  - `outputs/shadowos_startup_installer.lua`
- Installer-Größe: 333457 Bytes
- SHA256: `97C3A7323AE32368EE850262128D0F030D7E082BF12042AC475A0EA607AE0CF3`

## Tests

CraftOS-PC 2.8.3.0 wurde verwendet.

Erfolgreich:

- `setup_touch_round_smoke.lua` -> `SETUP_TOUCH_ROUND_SMOKE_OK`
- `installer_touch_controls_smoke.lua` -> `INSTALLER_TOUCH_CONTROLS_OK`
- `installer_monitor_choice_smoke.lua` -> `INSTALLER_MONITOR_CHOICE_OK`
- `installer_computer_setup_smoke.lua` -> `INSTALLER_COMPUTER_SETUP_OK`
- `language_apps_smoke.lua` -> `LANGUAGE_APPS_SMOKE_OK`
- `storage_resilience_smoke.lua` -> `STORAGE_RESILIENCE_SMOKE_OK`

Validator:

- `PHASE6_VALIDATOR_OK`
- Gepruefte Dateien: 109
- Gepruefte Ordner: 20

## Ergebnis

- Bildschirmtastatur-Mapping ist korrigiert.
- A-Taste erzeugt A, S-Taste erzeugt S.
- Weiter-Button wird in Setup-Schritten zuverlässig erkannt.
- Setup-Wizard funktioniert im Computer-Setup und Monitor-Setup.
- Mehrfachmonitor-Auswahl bleibt testbar und erfolgreich.
- Keine neuen Crash-Reports gefunden.

## Offene Punkte

- Der echte Ingame-Test auf verschiedenen Monitorgrößen bleibt die finale Abnahme, weil CC:Tweaked-Monitor-Touch und CraftOS-PC-Smokes nicht jede reale Monitoranordnung vollständig simulieren können.

## Empfehlung

Zur Abnahme empfohlen.
