# ShadowOS Desktop-Editor

Der Desktop-Editor ist ueber die Einstellungen erreichbar:

- Einstellungen
- Desktop-Einstellungen

## Funktionen

- Icons frei verschieben
- Desktop-Layout speichern
- Desktop-Layout laden
- Desktop zuruecksetzen
- Automatische Sortierung aktivieren/deaktivieren
- Icon-Abstand einstellen

## Icons Verschieben

In den Desktop-Einstellungen `Icons frei verschieben` aktivieren.

Computer:

- Icon anklicken und ziehen.

Monitor:

- Icon antippen.
- Zielposition antippen.

Beim Verschieben wird die automatische Sortierung deaktiviert, damit Benutzerpositionen erhalten bleiben.

## Layout Speichern und Laden

Die laufenden Desktop-Positionen werden in `data/desktop_icons.cfg` gespeichert und beim Start automatisch geladen.

`Layout speichern` legt zusaetzlich einen eigenen Wiederherstellungspunkt in `data/desktop_layout.cfg` an. `Layout laden` stellt diesen gespeicherten Stand wieder her und schreibt ihn danach in die laufende Desktop-Konfiguration.

In den Desktop-Einstellungen:

- `Layout speichern`
- `Layout laden`

## Desktop Zuruecksetzen

`Desktop zuruecksetzen` nutzt eine Sicherheitsabfrage.

Erst beim zweiten Klick wird das Standardlayout wiederhergestellt.

## Automatische Sortierung

Wenn aktiv:

- Icons werden automatisch ohne Luecken angeordnet.
- Bildschirmgroesse wird beruecksichtigt.
- Monitor- und Computer-Ausgabe nutzen die aktuelle Terminal-/Monitor-Groesse.

Wenn aus:

- gespeicherte Benutzerpositionen werden verwendet.

## Icon-Abstand

Verfuegbare Stufen:

- Klein
- Normal
- Gross

Die Abstandsstufe beeinflusst bei automatischer Sortierung sowohl den vertikalen Reihenabstand als auch den horizontalen Spaltenabstand.
