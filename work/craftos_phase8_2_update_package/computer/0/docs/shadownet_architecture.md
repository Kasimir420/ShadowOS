# ShadowNet Architektur und Infrastruktur

Stand: Phase 7

## Ziel

ShadowNet wird als lokales Daten- und Kommunikationskonzept vorbereitet.
In Phase 7 gibt es keine echte Netzwerkkommunikation.

Nicht umgesetzt:

- kein Rednet
- kein Server
- keine externen Verbindungen
- keine Internet-Simulation
- kein Messenger-UI
- keine Remote-Funktionen

Umgesetzt ist nur die lokale Infrastruktur fuer Datenmodelle, Migration und spaetere Erweiterungen.

## Dateien

ShadowNet-Daten liegen unter `data/shadownet/`.

Geplante und vorbereitete Dateien:

- `metadata.cfg`
- `profiles.cfg`
- `messages.cfg`
- `companies.cfg`
- `factions.cfg`
- `permissions.cfg`

Das Update-System erhaelt den kompletten Ordner `data/shadownet/`.

## ID-System

Empfohlenes ShadowNet-ID-Format:

```text
SN-1001
SN-1002
SN-1003
```

Das Format ist in `metadata.cfg` als `SN-%04d` dokumentiert.
Phase 7 vergibt IDs noch nicht automatisch.

## Profile

Ein Profil beschreibt eine ShadowNet-Identitaet.

Felder:

- `shadownet_id`
- `shadownet_name`
- `display_name`
- `username`
- `description`
- `company`
- `faction`
- `location`
- `contact`
- `status`
- `role`
- `tags`
- `created_at`
- `updated_at`

Statuswerte:

- `active`
- `inactive`
- `hidden`
- `blocked`

## Nachrichten

Nachrichten sind nur als Datenmodell vorbereitet.

Felder:

- `id`
- `sender`
- `recipient`
- `timestamp`
- `subject`
- `text`
- `status`

Statuswerte:

- `draft`
- `unread`
- `read`
- `archived`

Seit Phase 8.2 gibt es eine lokale App `ShadowNet Messages`.
Sie nutzt weiterhin keine Netzwerkkommunikation.
Nachrichten werden lokal in `data/shadownet/messages.cfg` gespeichert.

Lokale Bereiche:

- `Posteingang`
- `Gesendet`
- `Entwuerfe`
- `Archiv`

Zusaetzliche lokale Verwaltungsfelder:

- `folder`
- `local_sender`
- `shadow_time`

## Firmen

Felder:

- `id`
- `name`
- `description`
- `members`
- `owner`
- `tags`
- `created_at`
- `updated_at`

## Fraktionen

Felder:

- `id`
- `name`
- `description`
- `members`
- `ranks`
- `tags`
- `created_at`
- `updated_at`

## Berechtigungsmodell

Phase 7 bereitet ein einfaches Rollenmodell vor:

- `user`
- `moderator`
- `administrator`

Dieses Modell ist noch nicht OS-weit aktiv.
Es dient spaeter fuer ShadowNet-Apps, Moderation, Gruppen und Administrationswerkzeuge.

## Kontakte-Integration

Kontakte besitzen bereits:

- `shadownet_id`
- `shadownet_name`

ShadowNet wertet diese Felder als Kontakt-Verknuepfungen aus.
Kontakte werden dadurch nicht automatisch in Profile umgewandelt.

Grund:

- Kontakte sind lokale Personen-/Adressbuchdaten.
- Profile sind spaeter echte ShadowNet-Identitaeten.
- Die Trennung verhindert versehentliche Datenmigration oder falsche Netzidentitaeten.

## Migration

Der Manager normalisiert beim Laden:

- listenbasierte Tabellen
- tabellenbasierte Datensaetze
- fehlende Schema-Metadaten
- alte Feldnamen wie `from`, `to`, `body`
- Tags als String oder Liste

Wenn Migration notwendig ist, wird die jeweilige Datei lokal neu gespeichert.

## Entwicklermodus

ShadowNet kann spaeter sinnvoll im Entwicklermodus sichtbar gemacht werden.

Empfohlene spaetere Diagnosepunkte:

- Anzahl Profile
- Anzahl Firmen
- Anzahl Fraktionen
- Anzahl vorbereiteter Nachrichten
- Schema-Version
- Datenpfade
- Kontakt-Verknuepfungen
- Migrationseintraege

In Phase 7 wird dies nur dokumentiert und noch nicht als UI umgesetzt.

## Erweiterungsreihenfolge

Empfohlene spaetere Reihenfolge:

1. ShadowNet Status-/Diagnoseansicht
2. Profilverwaltung
3. Firmen- und Fraktionsverwaltung
4. lokaler Nachrichtenverlauf
5. Device Scanner
6. Discovery-Protokoll
7. Messenger
8. Dateitransfer
9. Remote Desktop und Remote Shell nur mit Zustimmung

## Risiken

- Wenn Kontakte und Profile zu frueh vermischt werden, koennen falsche Identitaeten entstehen.
- Netzwerkfunktionen duerfen erst nach klarer Zustimmung und Sicherheitsmodell folgen.
- Remote-Funktionen brauchen spaeter ausdrueckliche Freigabe und Sitzungszustimmung.
- Grosse Datenbanken muessen spaeter mit Speicherlimits und Rotation geplant werden.

## Empfehlung

ShadowNet sollte zuerst lokal stabil bleiben.
Erst danach sollten Discovery, Messaging und Netzwerkdienste folgen.
