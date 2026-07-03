# ShadowOS Manueller Abnahmetest

Ausgefuehrt in CraftOS-PC im Testmodus.

## 1. Bootscreen / Bootsequenz

Status: OK

Hinweis: ShadowOS besitzt aktuell keinen separaten animierten Splash-Screen. Die Bootsequenz startet den Kernel direkt und zeigt danach den Desktop.

```text
ShadowOS Boot startet.
Kernel geladen: ShadowOS
Version: 0.1.1
Desktop bereit: true
```

## 2. Desktop

Status: OK

```text

 ShadowOS
 Alpha 1.1

 [>]         [+]         [G]
 Terminal    Pakete      Spiele

 [#]         [D]         [A]
 Dateien     Dev Tools   App-Manager

 [*]         [N]
 EinstellungeNotizen

 [@]         [=]
 Chat        Rechner

 Bereit

[Start]                        --- 01.01.2000 6:00
```

## 3. Startmenue

Status: OK

```text

 ShadowOS
 Alpha 1.1

 [>]         [+]         [G]
 Terminal    Pakete      Spiele

 [#]         [D]         [A]
 Dateien     Dev Tools   App-Manager

 [*]         [N]
 ShadowOS Start
 Einstellungen
 App-Manager
 PC sperren
 ShadowOS verlassen
 Neu starten
 Herunterfahren
[Start]                        --- 01.01.2000 6:00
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

[Start]  Terminal              --- 01.01.2000 6:00
```

## 5. Settings geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |T+ Einstellungen                          -^-_-x+
 | |Sprache: Deutsch                              |
 | |UI-Skalierung: Normal                         |
 | |Minecraft-Tag: 0 (+1)                         |
 | |Minecraft-Datum: 01.01.2000                   |
 | |Benutzer: user                                |
 | |Hostname: shadowos                            |
 | |Nickname: Shadow                              |
 | |Theme: ShadowOS Dark                          |
 | |Wallpaper: data/wallpapers/shadowos.nfp       |
 | |Netzwerk-Autostart: false                     |
 | |Modem:                                        |
 |/|Entwickler-Modus: false                       |
 +-|Boot-Animation: true                          |
   |Klick auf Eintrag, Pfeile zum Scrollen.       |
[Start]  Terminal   Einstellung--- 01.01.2000 6:00
```

## 6. Datei-Manager geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |T+ Einstellungen                          -^-_-x+
 | |Sprache: Deutsch                              |
 | |U+ Dateien                                -^-_~
 | |M|Pfad: /
 | |M|>[D] rom
 | |B| [D] shadowos
 | |H|
 | |N|
 | |T|
 | |W|
 | |N|
 | |M|
 |/|E|
 +-|B|
   |K|
[Start]  Terminal   Einstellung--- 01.01.2000 6:00
```

## 7. Chat-App geoeffnet

Status: OK

```text

 + Terminal                               -^-_-x+
 |ShadowOS Terminal                             |
 |T+ Einstellungen                          -^-_-x+
 | |Sprache: Deutsch                              |
 | |U+ Dateien                                -^-_~
 | |M|Pfad: /
 | |M|>+ Chat                                   -^~
 | |B| |Raum #global | offline
 | |H| |Kontakte: 0
 | |N| |------------------------
 | |T| |
 | |W| |
 | |N| |
 | |M| |
 |/|E| |
 +-|B| |
   |K| |
[Start]  Terminal   Einstellung--- 01.01.2000 6:00
```

## 8. Fenster minimiert und geschlossen

Status: OK

```text

 ShadowOS
 Alpha 1.1

 [>]         [+]         [G]
 Term+ Dateien                                -^-_~
     |Pfad: /
 [#] |>+ Chat                                   -^~
 Date| |Raum #global | offline
     | |Kontakte: 0
 [*] | |------------------------
 Eins| |
     | |
 [@] | |
 Chat| |
     | |
 Bere| |
     | |
[Start]  Terminal   Dateien   C--- 01.01.2000 6:00
```

## 9. Neustart getestet

Status: OK

```text

 ShadowOS
 Alpha 1.1

 [>]         [+]         [G]
 Terminal    Pakete      Spiele

 [#]         [D]         [A]
 Dateien     Dev Tools   App-Manager

 [*]         [N]
 EinstellungeNotizen

 [@]         [=]
 Chat        Rechner

 Bereit

[Start]                        --- 01.01.2000 6:00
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
