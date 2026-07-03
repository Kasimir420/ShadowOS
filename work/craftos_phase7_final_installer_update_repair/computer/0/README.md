# ShadowOS

ShadowOS ist ein Desktop-Betriebssystem fuer ComputerCraft / CC:Tweaked Advanced Computers.

Aktuelle interne Version: `ShadowOS Alpha 1.1` (`0.1.1`).

## Installation

Kopiere den Projektinhalt auf einen Advanced Computer oder mounte den Projektordner in CraftOS-PC.

Pastebin-Installation fuer Minecraft / CC:Tweaked:

```text
pastebin get <code> startup
reboot
```

Der Pastebin-Code muss auf den Inhalt von `/dist/shadowos_startup_installer.lua` zeigen. Der Installer erstellt ShadowOS vollstaendig lokal und ersetzt sich danach durch den normalen Autostart. Wenn Monitore angeschlossen sind, erkennt der Installer sie automatisch und fragt, ob das Setup auf dem Computer-Terminal, auf einem Monitor oder auf allen Monitoren angezeigt werden soll. Ausgewaehlte Monitore werden dauerhaft als ShadowOS-Desktop-Ziel in `/data/monitor_layout.cfg` gespeichert.

Bei einer bestehenden ShadowOS-Installation unterscheidet der Installer zwischen Aktualisieren, Reparieren und Neuinstallieren. Update und Reparatur erhalten Benutzerdaten wie Sprache, Theme, Wallpaper, Hostname, Benutzername, Passwort, Desktop-Layout, Kontakte, Notizen, Logs, Statistik-, Changelog- und zukuenftige ShadowNet-Daten. Vor Update/Reparatur wird ein Snapshot und ein Backup erstellt. Details stehen in `/docs/update_system.md`.

Fuer bestehende Installationen gibt es zusaetzlich das eigenstaendige Update-Paket `/dist/shadowos_update.lua`. Es kann auf einen ShadowOS-Computer kopiert und dort direkt ausgefuehrt werden, ohne die Ersteinrichtung erneut zu starten. Details stehen in `/docs/update_package.md`.

Wichtige Startdateien:

```text
/startup.lua
/boot.lua
```

## Start

In CraftOS-PC kann Phase 1 ueber den Bootloader gestartet werden:

```text
boot.lua
```

Fuer lokale Tests wird CraftOS-PC mit einem projektinternen Datenverzeichnis gestartet.

## Bedienung

Das MVP enthaelt:

```text
Desktop
Taskleiste
Startmenue
Fenster-System
Terminal
Dateimanager
Einstellungen
Chat-Basis
Logging
```

## Desktop-Editor

Der Desktop kann ueber `Einstellungen -> Desktop-Einstellungen` angepasst werden. Icons lassen sich frei verschieben, Layouts speichern/laden, zuruecksetzen und automatisch sortieren. Details stehen in `/docs/desktop_editor.md`.

Phase 2 ergaenzt:

```text
Themes
Wallpaper
Desktop-Icons
Benachrichtigungen
bessere Fenster
Redraw-System
```

Phase 3 ergaenzt:

```text
Netzwerk-Manager
Modem-Erkennung
Paketvalidierung
Discovery
Ping
Kontakte
Direktnachrichten
Gruppenchat
Chatverlauf
Online-Status
```

Phase 4 ergaenzt:

```text
App-Metadaten
App-Aktivierung und Deaktivierung
Package Manager
lokaler App Store
Plugin-System
vorbereitete Rechte-Struktur
```

Phase 5 ergaenzt:

```text
Crash Reports
Backups
Snapshots vor kritischen Aktionen
Safe Mode
Recovery-Optionen
Entwicklerwerkzeuge
```

Phase 6 ergaenzt:

```text
Performance-Diagnose
Multi-Monitor-Vorbereitung
automatische Peripheral-Erkennung
Monitor- und Druckererkennung in Einstellungen
Monitor-Layout-Datei
Resize-Stabilisierung fuer Fenster
Dev-Tools-Polish
finale Regressionstests
```

Das Startmenue oeffnet Apps. Fenster koennen fokussiert, minimiert und geschlossen werden.
Desktop-Icons starten Apps direkt. Die Einstellungen-App kann Theme und Wallpaper wechseln.
Die Chat-App unterstuetzt `/contacts`, `/discover`, `/net`, `/to <id> <text>` und `/g <raum> <text>`.
Die Paket-App verwaltet lokale Store-Pakete, installierte Apps und Plugins.
Die Dev-Tools-App zeigt Diagnoseinformationen zu Safe Mode, Backups, Crash Reports, Events und Prozessen.
Performance- und Monitorstatus sind ueber Dev Tools, Terminal und die ShadowOS-API abrufbar.
In den Einstellungen kann ueber `Displays` oder `Peripherie` die Geraeteansicht geoeffnet werden. Angeschlossene Monitore, Drucker und weitere Peripherals werden automatisch erkannt; Monitorrollen koennen per Klick gewechselt werden.
Uhrzeit, Minecraft-Datum und Status werden automatisch neu gezeichnet. Boot-Animation, Shutdown-Animation und Auto-Redraw-Intervall sind in den Einstellungen hinterlegt.

Aktuelle Erweiterungsrunde:

```text
Monitor-Fenster koennen per zweitem Monitor-Touch verschoben werden
Startmenue enthaelt ShadowOS verlassen fuer Rueckkehr zur CraftOS-Shell
Bootanimation mit einstellbarer Dauer und Vorschau
optionale Boot-/Shutdown-Sounds ueber Speaker
Spiele-Bereich als vorbereitete App und Ordnerstruktur
Notizen-App mit einzelnen Dateien unter /data/notes/
Papierkorb fuer Dateien unter /data/trash/
anklickbare Taskleisten-Uhr mit Systeminfo-Popup
sicherer Rechner fuer Grundrechenarten
Wallpaper-Auswahl in den Einstellungen
erweiterte Systeminformationen
vorbereiteter Update-Kanal stable/beta/developer
Sperrbildschirm mit Passwort-Unterstuetzung
Bildschirmschoner Matrix-Rain, Starfield und ShadowOS Logo
Bildschirmschoner-Timeout Nie/1/5/10/30 Minuten
Monitor-Touch-Unterstuetzung fuer Sperrbildschirm und Bildschirmschoner
```

Alpha 1.1 ergaenzt:

```text
Sprachsystem mit /data/lang/de.lua und /data/lang/en.lua
Spracheinstellung Deutsch/Englisch mit dauerhafter Speicherung
UI-Skalierung klein/normal/gross
Minecraft-Datum ab 01.01.2000 mit einstellbarem MC-Tag
vereinfachtes Startmenue mit Systemaktionen, Settings und App-Manager
App-Manager mit Suche, Kategorien, Filter und Desktop-Icon-Schalter
Snake als eigenstaendige Spiel-App unter /apps/games/snake.lua
Paint-App mit .nfp-Speichern, Laden und Als-Wallpaper-setzen
Drucker-App mit Erkennung, Standarddrucker, Text- und Dateidruck
erweitertes Wallpaper-System mit Auswahl, Vorschau und Standard-Wiederherstellung
Platzhalter fuer Browser, ShadowPaint Pro und Wallpaper-Plattform
```

## Entwicklung

Kernmodule liegen unter:

```text
/system
/lib
```

Apps liegen unter:

```text
/apps
```

Apps sollen ueber die oeffentliche ShadowOS-API arbeiten und nicht direkt auf Kernel-Interna zugreifen.

## Tests

Phase-1-Tests:

```text
/tools/project_validator.py
/tests/craftos/phase1_smoke.lua
```

Phase-2-Tests:

```text
/tests/craftos/phase2_smoke.lua
```

Phase-3-Tests:

```text
/tests/craftos/phase3_smoke.lua
```

Phase-4-Tests:

```text
/tests/craftos/phase4_smoke.lua
```

Phase-5-Tests:

```text
/tests/craftos/phase5_smoke.lua
```

Phase-6-Tests:

```text
/tests/craftos/phase6_smoke.lua
```

Display-/Installer-Erweiterungen:

```text
/tests/craftos/display_animation_smoke.lua
/tests/craftos/installer_monitor_choice_smoke.lua
/tests/craftos/installer_reboot_button_startup.lua
/tests/craftos/feature_round_smoke.lua
/tests/craftos/language_apps_smoke.lua
/tests/craftos/setup_touch_round_smoke.lua
```

## Bekannte Einschraenkungen

Recovery und Backups arbeiten lokal mit definierten Dateien und App-Zustand, aber noch nicht als vollstaendiges Systemabbild. Safe Mode reduziert Apps, Autostarts und Plugins, ersetzt aber keine harte Sandbox. Multi-Monitor erkennt Monitor-Peripherals und kann ShadowOS auf ausgewaehlte Desktop-Monitore ausgeben; mehrere Desktop-Monitore werden aktuell gespiegelt und noch nicht als getrennte Arbeitsflaechen betrieben. Monitor-Fensterdrag nutzt auf Monitoren eine Zweitouch-Bedienung: Titel antippen, Zielposition antippen. Drucker werden erkannt und koennen ueber die Drucker-App genutzt werden, benoetigen aber echte CC:Tweaked-Drucker mit Papier und Tinte. Netzwerkkommunikation benoetigt in echter Nutzung ein verfuegbares Modem. Das Rechte-System validiert Metadaten, setzt Rechte aber noch nicht hart zur Laufzeit durch.
