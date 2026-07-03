# ShadowOS Update-Paket

Das eigenstaendige Update-Paket heisst:

- `shadowos_update.lua`

Es ist fuer bestehende ShadowOS-Installationen gedacht. Fuer eine Erstinstallation bleibt der Vollinstaller `shadowos_startup_installer.lua` zustaendig.

## Speicherort

Im Projekt wird das Paket erzeugt unter:

- `dist/shadowos_update.lua`
- `outputs/shadowos_update.lua`

In Minecraft/CC:Tweaked kopierst du die Datei auf den ShadowOS-Computer, am einfachsten in das Hauptverzeichnis der bestehenden ShadowOS-Installation.

## Ausfuehren

Auf dem Computer:

```lua
shadowos_update.lua
```

Wenn die Datei anders heisst oder in einem Unterordner liegt, entsprechend den Pfad ausfuehren, zum Beispiel:

```lua
updates/shadowos_update.lua
```

## Verhalten

Das Paket:

- erkennt eine bestehende ShadowOS-Installation
- zeigt alte und neue Version an
- erstellt Snapshot und Backup
- aktualisiert Systemdateien, Apps, Libs, Dokumentation und Ressourcen
- migriert Einstellungen
- schreibt `data/update_manifest.cfg`
- schreibt einen Update-Report nach `data/logs`

## Erhaltene Daten

Garantiert erhalten bleiben:

- Sprache
- Theme
- Wallpaper
- Hostname
- Benutzername
- Passwort
- Desktop-Layout
- App-Sichtbarkeit
- Notizen
- Kontakte
- Logs
- Changelog-Daten
- Statistik-Daten
- zukuenftige ShadowNet-Daten

## Rollback

Vor dem Update legt das Paket ein Backup unter `data/backups` an.

Der genaue Backup-Pfad wird am Ende angezeigt und im Update-Report gespeichert.

Rollback-Befehl:

```lua
shadowos_update.lua rollback data/backups/<backup-ordner>
```

Beispiel:

```lua
shadowos_update.lua rollback data/backups/update_1234567890
```

Danach ShadowOS neu starten.
