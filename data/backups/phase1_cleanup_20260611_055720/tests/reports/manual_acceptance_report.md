# ShadowOS Manueller Abnahmetest

Ausgefuehrt in CraftOS-PC im Testmodus.

## 1. Bootscreen / Bootsequenz

Status: OK

Hinweis: ShadowOS besitzt aktuell keinen separaten animierten Splash-Screen. Die Bootsequenz startet den Kernel direkt und zeigt danach den Desktop.

```text
ShadowOS Boot startet.
Kernel geladen: ShadowOS
Version: 0.1.0
Desktop bereit: true
```

## 2. Desktop

Status: OK

```text

 ShadowOS
 Phase 6 Polish

 [>]         [@]
 Terminal    Chat

 [#]         [+]
 Dateien     Pakete

 [*]         [D]
 Setup       Dev




 Bereit

[Start]                                   --- 6:00
```

## 3. Startmenue

Status: OK

```text

 ShadowOS
 Phase 6 Polish

 [>]         [@]
 Terminal    Chat

 [#]         [+]
 ShadowOS Start
 1. Chat
 2. Dateien
 3. Dev Tools
 4. Einstellungen
 5. Pakete
 6. Terminal

 R. Neustart
 S. Herunterfahren
[Start]                                   --- 6:00
```

## 4. Terminal geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |Tippe 'help' fuer Befehle.                    |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |                                              |
 |/>                                            |
 +----------------------------------------------+

[Start]  Terminal                         --- 6:00
```

## 5. Settings geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |T+ Einstellungen                          -^-_-x+
 | |Benutzer: user                                |
 | |Hostname: shadowos                            |
 | |Nickname: Shadow                              |
 | |Theme: ShadowOS Dark                          |
 | |Wallpaper: data/wallpapers/shadowos.nfp       |
 | |Sprache: de                                   |
 | |Netzwerk-Autostart: false                     |
 | |Modem:                                        |
 | |Entwickler-Modus: false                       |
 | |Safe Mode: false                              |
 | |Displays: 1                                   |
 |/|                                              |
 +-|                                              |
   |Klick auf Theme, Wallpaper oder Entwickler-Mod|
[Start]  Terminal   Einstellungen         --- 6:00
```

## 6. Datei-Manager geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |T+ Einstellungen                          -^-_-x+
 | |Benutzer: user                                |
 | |H+ Dateien                                -^-_~
 | |N|Pfad: /
 | |T|[D] rom
 | |W|[D] shadowos
 | |S|
 | |N|
 | |M|
 | |E|
 | |S|
 | |D|
 |/| |
 +-| |
   |K|
[Start]  Terminal   Einstellungen         --- 6:00
```

## 7. Chat-App geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |T+ Einstellungen                          -^-_-x+
 | |Benutzer: user                                |
 | |H+ Dateien                                -^-_~
 | |N|Pfad: /
 | |T|[+ Chat                                   -^~
 | |W|[|Raum #global | offline
 | |S| |Kontakte: 0
 | |N| |------------------------
 | |M| |
 | |E| |
 | |S| |
 | |D| |
 |/| | |
 +-| | |
   |K| |
[Start]  Terminal   Einstellungen         --- 6:00
```

## 8. Fenster minimiert und geschlossen

Status: OK

```text

 ShadowOS
 Phase 6 Polish

 [>]         [@]
 Term+ Dateien                                -^-_~
     |Pfad: /
 [#] |[+ Chat                                   -^~
 Date|[|Raum #global | offline
     | |Kontakte: 0
 [*] | |------------------------
 Setu| |
     | |
     | |
     | |
     | |
 Bere| |
     | |
[Start]  Terminal   Dateien   Chat        --- 6:00
```

## 9. Neustart getestet

Status: OK

```text

 ShadowOS
 Phase 6 Polish

 [>]         [@]
 Terminal    Chat

 [#]         [+]
 Dateien     Pakete

 [*]         [D]
 Setup       Dev




 Bereit

[Start]                                   --- 6:00
```

## 10. Logs und Crash Reports

Status: OK

```text
boot.log: true
system.log: true
apps.log: true
errors.log: true
Crash Reports: 0
```
