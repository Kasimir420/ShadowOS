# ShadowOS Entwicklungsanalyse und Roadmap

Stand: 2026-06-11

## Aktueller Roadmap-Status

- Phase 1 - Aufraeumen: abgeschlossen.
- Separate Infrastruktur-Runde - Update-System: abgeschlossen.
- Phase 2 - Desktop-Editor: abgeschlossen.
- Phase 3 - Sperrbildschirm & Bildschirmschoner: abgeschlossen.
- Naechster geplanter Roadmap-Schritt: Phase 4 - ShadowOS Statistics.

Offen:

- Phase 4 - ShadowOS Statistics
- Phase 5 - Changelog-System
- Phase 6 - Kontakte
- Phase 7 - ShadowNet Analyse

## Zusammenfassung

ShadowOS laeuft aktuell als stabile Alpha-1.1-Basis mit Desktop, App-System, Installer, Monitor-/Peripherie-Erkennung, mehreren Apps und lokaler Testabdeckung in CraftOS-PC. Der wichtigste akute Stabilitaetsbefund ist der gemeldete Speicherfehler `system/logger.lua:47: Out of space`: Logger, Snapshots und temporaere Daten muessen gegen vollen Speicher abgesichert werden, bevor groessere Netzwerk- oder Update-Funktionen sinnvoll erweitert werden.

Die angehaengte Datei `ShadowOS_Statistics_And_Versioning.md` beschreibt eine Zielarchitektur fuer Versionsnummern, Changelog, Statistik-App, Projekt-Dashboard und Datenschutzoption. Diese Punkte sind bewertet, aber in dieser Runde nicht als Feature implementiert.

## Bereits umgesetzt

- Bootsystem mit `boot.lua` und `startup.lua`
- Kernel mit Modul-Ladesystem und zentraler Shadow-API
- Desktop mit Wallpaper, Icons, Panels und Taskleiste
- Startmenue mit App-Start und Systemaktionen
- Sperrbildschirm mit Passwort-Unterstuetzung
- Bildschirmschoner Matrix-Rain, Starfield und ShadowOS Logo inklusive Timeout
- Fenster-System mit Oeffnen, Schliessen, Minimieren, Wiederherstellen, Maximieren und Resize-Handling
- App-Manager mit App-Metadaten, Kategorien, Aktivierung und Desktop-Icon-Schalter
- Einstellungen-App mit Theme, Sprache, Peripherie, Sound, Animationen und Systemoptionen
- Dateimanager
- Terminal
- Chat-App mit lokaler Historie und Netzwerkvorbereitung
- Kontakte- und Chat-History-Manager
- Drucker-App und Drucker-Manager
- Paint-App mit NFP-Speichern, Laden und Wallpaper-Funktion
- Snake-Spiel und Games-App
- Notes-App
- Calculator-App
- Dev-Tools/System-Monitor-Bereich
- Mehrsprachigkeit mit Deutsch und Englisch
- UI-Skalierung als vorbereitete Oberflaechenoption
- Minecraft-Datum mit Anzeige in ShadowOS
- Wallpaper-System inklusive gespeicherter Wallpaper
- Theme-System mit mehreren Themes
- Notification Center
- Performance- und Redraw-Manager inklusive Auto-Redraw-Intervall
- Peripherie-Erkennung fuer Monitor, Drucker und Speaker
- Monitor-Manager mit persistenter Monitorrolle und Installer-Monitor-Auswahl
- Display-Manager fuer Computerterminal und Monitore
- Boot-Animation und Shutdown-Animation, in Settings abschaltbar
- System-Sounds fuer Boot/Shutdown
- Trash-System
- Permission-Manager als Grundstruktur
- Plugin-Manager mit Beispiel-Plugin-Metadaten
- Package Manager und lokaler App-Store-Grundbau
- Netzwerk-Manager als Basis fuer Rednet/Modem, Kontakte und Nachrichten
- Backup- und Snapshot-System
- Recovery- und Safe-Mode-Struktur
- Crash Reports
- Logs
- Vollinstaller fuer Pastebin-/Startup-Nutzung
- Installer mit Monitor-Erkennung, Monitor-Auswahl und Reboot-Button
- Manuelle/Ingame-Abnahme der ersten Installer-Variante erfolgreich

## Geplant, aber noch nicht voll umgesetzt

- Browser mit HTTP-Client, Verlauf, Favoriten, Downloads und internen Seiten
- ShadowPaint Pro mit Ebenen, Auswahlwerkzeugen, Fuellung, Filtern und erweiterter Bildbearbeitung
- Wallpaper-Plattform mit Katalog, Cache, Verteilung und spaeterer Community-Funktion
- ShadowNet als zentrales Netzwerk-Oekosystem
- ShadowNet Core mit Discovery, Hostnamen, Geraeteverwaltung, Netzwerkstatus und Paketvalidierung
- Device Scanner mit ID, Hostname, Version, Status und Online/Offline/Unbekannt
- ShadowNet Dashboard
- Kontakte-Erweiterung fuer ShadowNet-Identitaeten, Notizen und Anzeigenamen
- Dateifreigaben fuer `/public/` und `/shared/`
- Druckerfreigaben und Netzwerkdrucker
- Messenger, Broadcast-System und Gruppenchat
- Remote Desktop mit ausdruecklicher Zustimmung des Zielrechners
- Remote Shell mit ausdruecklicher Zustimmung des Zielrechners
- Netzwerkdiagnose und Netzwerkueberwachung
- Netzwerkserver, Dateiserver und Serverdienste
- Security Lab als Analyse- und Diagnosekategorie
- Security Dashboard
- Packet Viewer nur zur Analyse von ShadowNet-Paketen
- Protocol Analyzer nur fuer Anzeige und Statistik
- Network Map
- Zentrale Versionsdatei, zum Beispiel `system/version.lua` oder `data/version.cfg`
- Changelog-System und Changelog-App
- ShadowOS Statistics-App
- Projekt-Dashboard
- Roadmap-Ansicht
- Erweiterte "Ueber ShadowOS"-Seite
- Datenschutzoption fuer Nutzungsstatistiken
- Update Center als spaetere Bedienoberflaeche auf Basis des installerseitigen Update-/Repair-Systems
- Online-App-Store und Package-Repository
- Plugin-Laufzeitmodell mit staerkerer Sicherheitspruefung

## Abhaengigkeiten

- ShadowNet Core haengt ab von stabilem Netzwerk-Manager, Kontakten, Hostnamen, Paketvalidierung, Logging, Benachrichtigungen und klaren Sicherheitsregeln.
- Remote Desktop und Remote Shell haengen zusaetzlich von ShadowNet Core, Zustimmungsdialogen, Sitzungsverwaltung, Rechtepruefung und stabiler Display-/Event-Uebertragung ab.
- Dateifreigaben und Druckerfreigaben haengen von ShadowNet Core, Dateisystem-Sicherheit, Standardpfaden, Berechtigungen und Konfliktbehandlung ab.
- Update Center und Package Manager brauchen zentrale Versionierung, Changelog, Backup/Snapshot-Stabilitaet, Integritaetspruefung und Rollback-Regeln.
- Statistics-App und Projekt-Dashboard brauchen zentrale Versionsdaten, stabile Zaehler, Crash-/Backup-/Log-Statistiken und Datenschutzoptionen.
- Security Lab braucht ShadowNet-Paketstruktur und Logging, darf aber nur Diagnose und Analyse anbieten.

## Prioritaeten

Hoechste Prioritaet:

- Speicherstabilitaet fuer Logger, Backups, Snapshots und `/data/tmp`
- Begrenzung von Logs und Snapshots
- Theme-Wechsel ohne Absturz bei vollem Speicher
- Zentrale Versions- und Changelog-Grundlage als naechster kleiner Architekturbaustein

Mittlere Prioritaet:

- Statistics-/Systeminfo-Erweiterung
- Roadmap-/Ueber-ShadowOS-Ansicht
- Update-Center-Skelett ohne echte Netzwerkupdates
- ShadowNet Core MVP mit Discovery und Hostnamen

Spaeter verschieben:

- Remote Desktop
- Remote Shell
- Netzwerkserver und Dateiserver
- Online-App-Store
- Wallpaper-Plattform mit Upload/Download
- ShadowPaint Pro
- Voller Browser

## Option A: Kleine geplante Funktionen zuerst abschliessen

Beschreibung:

Zuerst werden kleinere, bereits geplante Grundlagen abgeschlossen: zentrale Version, Changelog, Statistikbasis, Speicher-/Backup-Haertung, Systeminfo-Erweiterung und eventuell Update-Center-Skelett. Danach startet das naechste Grossprojekt.

Vorteile:

- Stabilere technische Basis fuer alle spaeteren Grossprojekte
- Weniger Risiko, dass ShadowNet, Updates oder Remote-Funktionen auf instabilem Speicher-/Versionsstand aufbauen
- Tests bleiben ueberschaubar
- Installer und Ingame-Nutzung bleiben robuster

Nachteile:

- ShadowNet startet spaeter
- Weniger sichtbarer "grosser" Fortschritt in der naechsten Runde
- Einige Platzhalter-Apps bleiben noch laenger Platzhalter

Bewertung:

Empfohlen. ShadowOS ist inzwischen breit genug, dass Stabilitaet, Versionierung und Speicherdisziplin jetzt wichtiger sind als ein sofortiger Sprung in Remote- oder Serverfunktionen.

## Option B: Direkt mit dem naechsten Grossprojekt beginnen

Beschreibung:

ShadowNet Core wird sofort gestartet, inklusive Discovery, Hostnamen, Dashboard und Device Scanner.

Vorteile:

- Schneller sichtbarer Fortschritt im Netzwerk-Oekosystem
- Kontakte, Chat und Netzwerk-Manager bekommen direkt einen groesseren Zweck
- Spaetere Funktionen wie Dateifreigabe, Broadcast und Remote-Funktionen koennen frueher vorbereitet werden

Nachteile:

- Hoeheres Risiko durch noch nicht zentrale Versionierung, noch junges Backup-System und aktuelle Speicherprobleme
- Netzwerkfunktionen erzeugen mehr Logs, Statusdaten und potenziell mehr Speicherlast
- Sicherheits- und Zustimmungsregeln muessen sofort sauber sein
- Remote-Funktionen duerfen nicht vorschnell eingebaut werden

Bewertung:

Moeglich, aber nicht ideal direkt nach dem `Out of space`-Crash. ShadowNet sollte erst starten, wenn Logging, Snapshots und temporaere Daten sicher begrenzt sind.

## Empfohlene Reihenfolge

1. Speicherstabilitaet abschliessen: Logger, Rotation, Snapshot-Limits, Tmp-Cleanup, Boot-Speicherpruefung.
2. Zentrale Versionierung und Changelog vorbereiten.
3. Statistik- und Systeminfo-Grunddaten vorbereiten, ohne umfangreiche Nutzungsstatistik zu sammeln.
4. ShadowNet Core MVP planen und dann implementieren: Discovery, Hostname, Device Registry, Paketvalidierung.
5. ShadowNet Dashboard und Device Scanner.
6. Kontakte-Erweiterung, Messenger/Broadcast/Gruppenchat.
7. Dateifreigaben und Druckerfreigaben.
8. Security Lab mit Dashboard, Packet Viewer, Protocol Analyzer und Network Map nur als Analysewerkzeuge.
9. Remote Desktop und Remote Shell erst nach stabiler Zustimmung, Rechtepruefung und Protokollvalidierung.

## ShadowNet Roadmap

### SN-0: Voraussetzungen

- Robustes Logging mit Rotation
- Begrenzte Backups und Snapshots
- Geraeteidentitaet mit Computer-ID, Hostname und Anzeigename
- Permissions und Zustimmungsmuster
- Basis fuer Version/Changelog

### SN-1: ShadowNet Core

- Discovery-System
- Hostname-System
- Geraeteverwaltung
- Netzwerkstatus
- Kommunikationsschnittstellen
- Paketvalidierung
- Protokolltypen fuer Ping, Announce, Status und Message

### SN-2: Device Scanner und Dashboard

- Geraete erkennen
- Computer-ID anzeigen
- Hostname anzeigen
- ShadowOS-Version anzeigen
- Status Online, Offline oder Unbekannt
- Dashboard fuer Netzwerk aktiv, Modem gefunden, Geraete online, Hostname, Version und Verbindungsstatus

### SN-3: Kontakte

- Kontakte mit ID, Hostname, Name und Notiz
- Verknuepfung zwischen Device Scanner und Kontakte-App
- Anzeige von bekannten und unbekannten Geraeten

### SN-4: Messenger und Broadcast

- Direktnachrichten
- Gruppenchat
- Broadcast-System
- Chat-History-Anbindung

### SN-5: Freigaben

- Dateifreigaben fuer `/public/` und `/shared/`
- Druckerfreigaben
- Standarddrucker im Netzwerk
- Freigabe-Status und Fehleranzeige

### SN-6: Security Lab

- Security Dashboard
- Packet Viewer nur zur Anzeige
- Protocol Analyzer nur fuer Anzeige und Statistik
- Network Map
- Keine Manipulation fremder Systeme
- Keine Funktionen zum unbefugten Zugriff

### SN-7: Remote-Funktionen

- Remote Desktop nur mit ausdruecklicher Zustimmung des Zielrechners
- Remote Shell nur mit ausdruecklicher Zustimmung des Zielrechners
- Sitzungsverwaltung
- Verbindungsanfrage
- Steuerung freigeben/entziehen

## Risiken

- Speicher kann in ComputerCraft/CC:Tweaked klein sein; unlimitierte Logs oder Snapshots koennen ShadowOS zum Absturz bringen.
- Theme-Wechsel, Package-Aktionen und Plugin-Aenderungen erzeugen Snapshots; diese muessen begrenzt und fehlertolerant sein.
- Netzwerkfunktionen koennen Log- und Statusdaten stark erhoehen.
- Remote Desktop und Remote Shell sind sicherheitskritisch und duerfen nur mit Zustimmung und klarer Rechtepruefung gebaut werden.
- Echte Drucker, Monitore und Rednet-Modems muessen weiter in Minecraft/CC:Tweaked abgenommen werden, da CraftOS-PC nicht alle Weltbedingungen exakt nachbildet.
- Erweiterte Zeichensatzdarstellung haengt weiterhin von den Terminal-Faehigkeiten ab.

## Empfehlungen

- Sofort den Speicher-/Logger-Fix umsetzen und testen.
- Danach Option A verfolgen: Versionierung, Changelog und Statistikbasis vorbereiten.
- ShadowNet nicht als Remote-Projekt starten, sondern zuerst als Core/Discovery/Device-Scanner.
- Security Lab nur als Diagnose- und Analysebereich planen.
- Remote Desktop und Remote Shell erst spaeter, nach stabilen Zustimmungs- und Sicherheitsregeln.

## Offene Punkte

- Exakte naechste Versionsnummer festlegen, voraussichtlich `0.1.2` / `ShadowOS Alpha 1.2`.
- Entscheiden, ob zentrale Version in `system/version.lua` oder `data/version.cfg` liegen soll.
- Datenschutzregel fuer Nutzungsstatistiken final bestaetigen.
- ShadowNet-MVP-Grenzen festlegen: Discovery und Dashboard ja, Remote-Funktionen nein.
- Reboot-Button nach Pastebin-Installation weiterhin manuell in Minecraft/CC:Tweaked abnehmen.
