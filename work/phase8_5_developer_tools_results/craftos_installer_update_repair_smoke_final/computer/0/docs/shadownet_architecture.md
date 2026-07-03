# ShadowNet Architektur und Infrastruktur

Stand: Phase 8.4

## Ziel

ShadowNet wird als lokales Daten- und Kommunikationskonzept vorbereitet.
In Phase 7 gibt es keine echte Netzwerkkommunikation.
Auch in Phase 8.4 bleibt ShadowNet lokal. Firmen- und Fraktions-Apps nutzen nur lokale Daten.

Nicht umgesetzt:

- kein Rednet
- kein Server
- keine externen Verbindungen
- keine Internet-Simulation
- keine Remote-Funktionen

Umgesetzt ist die lokale Infrastruktur fuer Datenmodelle, Migration und spaetere Erweiterungen.
Seit Phase 8.2 ist lokale Nachrichtenverwaltung sichtbar nutzbar.
Seit Phase 8.3 ist lokale Firmenverwaltung sichtbar nutzbar.
Seit Phase 8.4 ist lokale Fraktionsverwaltung sichtbar nutzbar.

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
- `short_description`
- `long_description`
- `description`
- `members`
- `owner`
- `faction_id`
- `founded_at`
- `status`
- `tags`
- `created_at`
- `updated_at`

Seit Phase 8.3 gibt es die lokale App `Firmen`.
Sie nutzt weiterhin keine Netzwerkkommunikation.
Firmen werden lokal in `data/shadownet/companies.cfg` gespeichert.

Lokale Firmenfelder:

- Firmenname
- Kurzbeschreibung
- ausfuehrliche Beschreibung
- Eigentuemer
- Gruendungsdatum aus der ShadowOS-Zeitbasis
- optionale Fraktion
- Status `active` oder `inactive`
- Tags

Mitglieder werden nicht als Kontaktkopien gespeichert.
Eine Firma speichert pro Mitglied nur eine Kontakt-Verknuepfung:

```lua
{
  contact_id = "ada",
  role = "manager",
}
```

Name, ShadowNet-ID und ShadowNet-Name werden bei der Anzeige aus `data/contacts.cfg` gelesen.
Dadurch kann ein Kontakt mehreren Firmen angehoeren, ohne doppelt gepflegt zu werden.

Vorbereitete Standardrollen:

- `owner` = Eigentuemer
- `director` = Geschaeftsfuehrer
- `manager` = Manager
- `employee` = Mitarbeiter
- `guest` = Gast

Weitere Rollen koennen spaeter ergaenzt werden, ohne das Datenformat umzubauen.

Eine Firma kann optional genau einer Fraktion zugeordnet werden.
Die Firma speichert dafuer `faction_id`.
Die Fraktion speichert dieselbe Verknuepfung in ihrer `companies`-Liste.
Die Apps synchronisieren beide Richtungen.

## Fraktionen

Felder:

- `id`
- `name`
- `short_description`
- `long_description`
- `description`
- `founder`
- `founded_at`
- `status`
- `members`
- `ranks`
- `companies`
- `tags`
- `created_at`
- `updated_at`

Seit Phase 8.4 gibt es die lokale App `Fraktionen`.
Sie nutzt weiterhin keine Netzwerkkommunikation.
Fraktionen werden lokal in `data/shadownet/factions.cfg` gespeichert.

Lokale Fraktionsfelder:

- Fraktionsname
- Kurzbeschreibung
- ausfuehrliche Beschreibung
- Gruender
- Gruendungsdatum aus der ShadowOS-Zeitbasis
- Status `active` oder `inactive`
- Tags

Mitglieder werden nicht als Kontaktkopien gespeichert.
Eine Fraktion speichert pro Mitglied nur eine Kontakt-Verknuepfung:

```lua
{
  contact_id = "ada",
  rank = "officer",
}
```

Name, ShadowNet-ID und ShadowNet-Name werden bei der Anzeige aus `data/contacts.cfg` gelesen.
Dadurch kann ein Kontakt mehreren Fraktionen angehoeren, ohne doppelt gepflegt zu werden.

Vorbereitete Standardraenge:

- `founder` = Gruender
- `deputy` = Stellvertreter
- `administrator` = Administrator
- `officer` = Offizier
- `member` = Mitglied
- `recruit` = Rekrut

Firmenzuordnung:

```lua
{
  companies = {
    "ada-engines",
  },
}
```

Eine Firma gehoert maximal einer Fraktion.
Beim Zuordnen wird dieselbe Firma aus anderen Fraktionen entfernt.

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
