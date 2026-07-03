# ShadowOS Phase 8.3 Bericht - Firmen-System

Datum: 2026-07-02

## Status

Phase 8.3 - Firmen-System ist umgesetzt und getestet.
Es wurden keine Arbeiten an Phase 8.4 oder spaeteren Erweiterungen vorgenommen.
ShadowNet bleibt lokal: keine Rednet-Kommunikation, keine Server, keine Netzwerksynchronisation.

## Vorbereitung

- Backup: `data/backups/phase8_3_pre_20260702_070036`
- Snapshot: `data/snapshots/phase8_3_pre_20260702_070036.cfg`

## Geaenderte Dateien

- `system/shadownet_manager.lua`
- `lib/shadow_api.lua`
- `system/statistics_manager.lua`
- `apps/statistics.lua`
- `system/changelog_manager.lua`
- `tools/build_full_installer.py`
- `tools/build_update_package.py`
- `tools/project_validator.py`
- `tests/craftos/update_package_smoke.lua`
- `data/app_state.cfg`
- `data/desktop_icons.cfg`
- `docs/shadownet_architecture.md`

## Neue Dateien

- `apps/companies.lua`
- `apps/companies.app`
- `tests/craftos/phase8_3_companies_smoke.lua`
- `tests/reports/phase8_3_companies_report.md`

## Entfernte Dateien

- Keine.

## Umsetzung

- Neue App `Firmen` erstellt.
- App ist im App-Manager registriert.
- App ist desktopfaehig und kann per Desktop/App-Manager gestartet werden.
- App unterstuetzt Computer-, Monitor- und Touch-Bedienung.
- App unterstuetzt Scrollen, Suche, Details, Erstellen, Bearbeiten und Loeschen.
- Loeschen verwendet eine Sicherheitsabfrage.
- Firmen werden lokal in `data/shadownet/companies.cfg` gespeichert.
- Kontakte werden nicht kopiert, sondern ueber `contact_id` verknuepft.
- Kontakte koennen mehreren Firmen angehoeren.
- ShadowNet-ID und ShadowNet-Name werden aus den Kontaktfeldern angezeigt.
- Firmenrollen vorbereitet: `owner`, `director`, `manager`, `employee`, `guest`.
- Alte Firmen-Datenformate mit einfachen Mitgliederlisten bleiben migrierbar.

## Datenmodell

Firmenfelder:

- `id`
- `name`
- `short_description`
- `long_description`
- `description`
- `owner`
- `founded_at`
- `status`
- `tags`
- `members`
- `created_at`
- `updated_at`

Mitgliedsstruktur:

```lua
{
  contact_id = "ada",
  role = "manager",
}
```

## Statistics-Integration

Neu in Statistics:

- Anzahl Firmen
- Anzahl Firmenmitglieder
- Durchschnittliche Mitglieder pro Firma

## Changelog-Integration

Die lokale Firmen-App wurde in der aktuellen Changelog-Historie dokumentiert.

## Update-/Installer-Integration

- Vollinstaller neu gebaut.
- Update-Paket neu gebaut.
- Root-Kopie `shadowos_update.lua` wurde aktualisiert.
- `outputs/shadowos_update.lua` und `dist/shadowos_update.lua` sind identisch.
- `outputs/shadowos_startup_installer.lua` und `dist/shadowos_startup_installer.lua` sind identisch.
- Update-Paket bewahrt `data/shadownet/companies.cfg` und den ganzen ShadowNet-Datenordner.
- Update-Snapshot nimmt ShadowNet-Dateien jetzt explizit mit auf.

## Tests

Ausgefuehrt mit CraftOS-PC:

- `tools/project_validator.py` -> OK
- `tests/craftos/phase8_3_companies_smoke.lua` -> `PHASE8_3_COMPANIES_SMOKE_OK`
- `tests/craftos/update_package_smoke.lua` -> `UPDATE_PACKAGE_SMOKE_OK`
- `tests/craftos/installer_update_repair_smoke.lua` -> `INSTALLER_UPDATE_REPAIR_OK`
- `tests/craftos/phase8_2_shadownet_messages_smoke.lua` -> `PHASE8_2_SHADOWNET_MESSAGES_SMOKE_OK`
- `tests/craftos/phase6_smoke.lua` -> `PHASE6_SMOKE_OK`
- `tests/craftos/phase4_statistics_smoke.lua` -> `PHASE4_STATISTICS_SMOKE_OK`
- `tests/craftos/phase5_appmanager_scroll_smoke.lua` -> `PHASE5_APPMANAGER_SCROLL_OK`
- `tests/craftos/phase7_smoke.lua` -> `PHASE7_SHADOWNET_INFRA_SMOKE_OK`
- `tests/craftos/installer_computer_setup_smoke.lua` -> `INSTALLER_COMPUTER_SETUP_OK`

Gepruefte Phase-8.3-Funktionen:

- Firma erstellen
- Firma bearbeiten
- Firma loeschen
- Mitglieder aus Kontakte hinzufuegen
- Mitglieder entfernen
- Rollen aendern
- Suche nach Firma, Mitglied und Tags
- Kontakte-Integration
- ShadowNet-ID-Anzeige
- Statistics-Integration
- Persistenz nach Neustart
- Computer-Modus
- Monitor-Modus
- Touch-Eingaben
- Update-System-Kompatibilitaet

## Crash Reports

Keine neuen Crash-Reports gefunden.
Die Treffer in den Test-Workdirs waren nur Crash-Verzeichnisse oder `crash_reporter.lua`-Runtime-Dateien.

## Artefakte

Vollinstaller:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 551442 Bytes
- SHA256: `66D247918895BE9711118F949A581E3E13DA64E71699FCA01E96E08BF19EEB11`

Update-Paket:

- Datei: `dist/shadowos_update.lua`
- Groesse: 522131 Bytes
- SHA256: `6DA2B5DAF323D23928581467818F056C06EE5DC791FF30A5FCDC5435E1BB7BE8`

Root-Kopie:

- Datei: `shadowos_update.lua`
- Groesse: 522131 Bytes
- SHA256: `6DA2B5DAF323D23928581467818F056C06EE5DC791FF30A5FCDC5435E1BB7BE8`

## Bekannte Einschraenkungen

- Firmenverwaltung ist bewusst nur lokal.
- Es gibt keine Wirtschaft, Lagerverwaltung, Rechnungen, Firmenchat oder Netzwerksynchronisation.
- Rollen sind vorbereitet und speicherbar, aber noch nicht als OS-weites Berechtigungssystem aktiv.
- Eigentuemerauswahl erwartet einen vorhandenen Kontakt, eine Kontakt-ID, einen Namen oder eine ShadowNet-ID.

## Empfehlung

Phase 8.3 kann manuell abgenommen werden.
Der naechste geplante Schritt laut Expansion Pack 1 ist Phase 8.4 - Fraktions-System.
Keine automatische Fortsetzung.
