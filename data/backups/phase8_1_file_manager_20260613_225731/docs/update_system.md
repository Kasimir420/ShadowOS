# ShadowOS Update-System

Das Update-System ist eine separate Infrastruktur-Komponente des Installers.

Zusaetzlich gibt es ein eigenstaendiges Update-Paket:

- `dist/shadowos_update.lua`
- `outputs/shadowos_update.lua`

Dieses Paket ist fuer bestehende Installationen gedacht und fuehrt kein Ersteinrichtungs-Setup aus. Details stehen in `docs/update_package.md`.

## Modi

Wenn ShadowOS noch nicht installiert ist, startet der Installer eine normale Neuinstallation.

Wenn ShadowOS bereits installiert ist, bietet der Installer drei Optionen:

- ShadowOS aktualisieren
- ShadowOS reparieren
- ShadowOS neu installieren

## Update

Der Update-Modus aktualisiert Systemdateien, Apps, Bibliotheken, Sprachdateien, Themes und weitere verwaltete Laufzeitdateien.

Benutzerdaten bleiben erhalten:

- Sprache
- Theme
- Wallpaper
- Hostname
- Benutzername
- Passwort
- Desktop-Layout
- App-Sichtbarkeit
- Kontakte
- Notizen
- Logs
- Changelog-Daten
- Statistik-Daten
- zukuenftige ShadowNet-Daten

## Reparatur

Der Reparaturmodus schreibt verwaltete Systemdateien erneut.

Damit koennen fehlende Dateien wiederhergestellt und beschaedigte Dateien ersetzt werden. Einstellungen und Benutzerdaten bleiben erhalten.

## Backup und Snapshot

Vor Update, Reparatur oder Neuinstallation einer bestehenden Installation werden erstellt:

- ein Snapshot unter `data/snapshots`
- ein Backup unter `data/backups`

Bei Fehlern nennt der Installer den Backup-Pfad, damit eine Wiederherstellung moeglich bleibt.

## Migration

Beim Update werden vorhandene Einstellungen migriert:

- bekannte Werte werden uebernommen
- fehlende Werte werden mit Defaults ergaenzt
- die Versionsnummer wird auf die neue ShadowOS-Version gesetzt
- entfernte Konfigurationswerte werden bereinigt

## Manifest

Der Installer schreibt `data/update_manifest.cfg`.

Dieses Manifest dient dazu, bei spaeteren Updates geaenderte, neue und entfernte verwaltete Dateien zu erkennen.
