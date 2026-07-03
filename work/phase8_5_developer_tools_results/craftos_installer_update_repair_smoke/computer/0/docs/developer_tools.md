# ShadowOS Developer Tools

Stand: Phase 8.5

## Vorhandener Entwicklermodus vor Phase 8.5

Der Entwicklermodus war bereits als Setting `developer_mode` vorhanden.

Bereits vorhanden waren:

- `system/developer_tools.lua`
- `apps/dev_tools.lua`
- `apps/devtools.app`
- API-Funktionen `getDeveloperStatus()` und `listRecentEvents()`
- Event-Aufzeichnung im Kernel
- Zugriff auf Performance-, Redraw-, Prozess-, Backup- und Crash-Daten

Die bisherige App war eine kleine Statusansicht mit Tastaturkuerzeln. Sie war noch nicht vollstaendig als Admin-/Entwicklerwerkzeug ausgebaut.

## Neue Funktionen in Phase 8.5

- Developer Tools sind nur bei aktivem Entwicklermodus sichtbar und startbar.
- Neue DevMode-Einstellungen:
  - `developer_show_debug`
  - `developer_performance_monitor`
  - `developer_tools_visible`
- Systemuebersicht mit Version, Build, Uptime, Speicher, Apps, Kontakte, Firmen, Fraktionen und ShadowNet-Nachrichten.
- Log Viewer fuer Dateien aus `data/logs`.
- Crash Report Viewer fuer Dateien aus `data/crashes`.
- Performance Monitor mit Speicher, Uptime, Redraw-Intervall, Auto-Timer, Draw-Werten, Fensteranzahl und registrierten Apps.
- ShadowNet Diagnose fuer Profile, Nachrichten, Firmen, Fraktionen und Verknuepfungsfehler.
- Datenbank-/Dateipruefung fuer Kontakte, Firmen, Fraktionen, Nachrichten, Statistics, Einstellungen, App-State und Desktop-Icons.

## Sicherheitsmodell

Alle Entwicklerfunktionen bleiben lokal.

Im normalen Modus:

- Developer Tools werden nicht im App-Manager angezeigt.
- Developer Tools werden nicht auf dem Desktop gezeichnet.
- Developer Tools koennen nicht gestartet werden.
- Diagnose-API gibt keine Daten aus.

Im Entwicklermodus:

- Developer Tools werden sichtbar, falls `developer_tools_visible` aktiv ist.
- Logs koennen angesehen und nach Sicherheitsabfrage geloescht werden.
- Crash Reports koennen angesehen und nach Sicherheitsabfrage geloescht werden.
- Diagnosen melden Probleme nur, sie reparieren nichts automatisch.

## Zukuenftige sinnvolle Erweiterungen

- Exportierbarer Diagnosebericht
- Update-Diagnose mit Manifestvergleich
- Plugin-Diagnose ab Phase 8.6
- ShadowNet-Netzwerkdiagnose in spaeteren Netzwerkphasen
- Performance-Historie statt nur Live-Werte
- Rechtebasierte Admin-Rollen
