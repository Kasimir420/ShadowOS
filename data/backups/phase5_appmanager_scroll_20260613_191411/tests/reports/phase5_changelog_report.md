# ShadowOS Phase 5 - Changelog-System

Stand: 2026-06-13 17:05:29 +02:00

## Status

Phase 5 wurde umgesetzt und getestet.

Phase 6 wurde nicht gestartet.

## Backup und Snapshot

- Backup: `data/backups/phase5_changelog_20260613_165134`
- Snapshot: `data/snapshots/phase5_changelog_20260613_165134.json`

Hinweis: Ein erster Backup-Versuch wurde verworfen, weil er `data/backups` rekursiv in sich selbst kopieren wollte. Das fehlerhafte Teilbackup wurde entfernt und danach sauber ohne Backup-/Snapshot-Selbstkopie neu erstellt.

## Umgesetzte Funktionen

- Neuer Systemmanager `system/changelog_manager.lua`
- Neue App `apps/changelog.lua`
- Neue App-Metadaten `apps/changelog.app`
- Lokales Datenformat `data/changelog.cfg`
- Runtime-Datenordner `data/changelog/`
- Versionshistorie fuer Alpha 1.0 und Alpha 1.1
- Lokale Update-Historie
- Automatische Changelog-Eintraege bei Installer-Update, Reparatur und eigenstaendigem Update-Paket
- Was-ist-neu-Infrastruktur mit Versionsvergleich und Pending-Status
- Entwicklernotizen-Feld als versteckte Infrastruktur
- Statistics-Integration: `Letztes Update` nutzt jetzt die Changelog-Zusammenfassung
- Changelog-App ist App-Manager-, Desktop-, Monitor- und Touch-faehig

## Geaenderte Dateien

- `system/kernel.lua`
- `system/statistics_manager.lua`
- `system/desktop_icons.lua`
- `lib/shadow_api.lua`
- `data/desktop_icons.cfg`
- `data/app_state.cfg`
- `data/lang/de.lua`
- `data/lang/en.lua`
- `tools/build_full_installer.py`
- `tools/build_update_package.py`
- `tools/project_validator.py`
- `tests/craftos/phase5_smoke.lua`
- `tests/craftos/update_package_smoke.lua`
- `tests/craftos/installer_update_repair_smoke.lua`
- `tests/craftos/installer_computer_setup_smoke.lua`

## Neue Dateien

- `system/changelog_manager.lua`
- `apps/changelog.lua`
- `apps/changelog.app`
- `docs/changelog_system.md`
- `data/changelog/.keep`
- `data/changelog.cfg`
- `tests/reports/phase5_changelog_report.md`

## Changelog-Dateiformat

`data/changelog.cfg` ist eine serialisierte Lua-Tabelle mit:

- `schema_version`
- `current_version`
- `display_version`
- `build_version`
- `installed_at`
- `last_update`
- `last_seen_version`
- `pending_whats_new`
- `pending_version`
- `updates`
- `developer_notes`

Das Format ist migrationsfaehig und wird bei Boot, Installation, Update und Reparatur normalisiert.

## Versionsquelle

Zur Laufzeit lesen Changelog und Statistics die Version aus dem Kernel:

- `kernel.version`
- `kernel.display_version`

Installer und Update-Paket schreiben weiterhin dieselbe technische Version `0.1.1` in Settings und Manifest. Die Changelog-App zeigt diese Werte an und fuehrt keine eigene aktuelle Versionsnummer.

## Tests

Bestanden:

- `py tools/project_validator.py`
- `py tools/build_full_installer.py`
- `py tools/build_update_package.py`
- `tests/craftos/phase5_smoke.lua`
- `tests/craftos/update_package_smoke.lua`
- `tests/craftos/installer_update_repair_smoke.lua`
- `tests/craftos/installer_computer_setup_smoke.lua`
- `tests/craftos/phase4_statistics_smoke.lua`
- `tests/craftos/phase4_smoke.lua`
- `tests/craftos/setup_touch_round_smoke.lua`

Geprueft wurde:

- Changelog-App startet
- Changelog-App rendert deckend
- Versionsanzeige korrekt
- Build-Version korrekt
- Installationsdatum vorhanden
- Versionshistorie vorhanden
- Update-Historie schreibt Eintraege
- Was-ist-neu-Status kann gesetzt und bestaetigt werden
- Scrollen per Taste
- Touch-Scroll
- Monitor-Renderpfad
- Update-Paket enthaelt Changelog-Dateien
- Update-Paket migriert Changelog-Daten
- Installer-Update/Reparatur migriert Changelog-Daten
- Fresh-Install legt Changelog-Datei mit Install-Eintrag an
- Statistics-Integration bleibt funktionsfaehig

Crash Reports:

- Keine neuen Crash Reports gefunden.

## Artefakte

Installer:

- Datei: `dist/shadowos_startup_installer.lua`
- Groesse: 411358 Bytes
- SHA256: `6E91E5EBEDE746695228F2F32C6000567181FB9BD1428B73983852B99F01380C`

Update-Paket:

- Datei: `dist/shadowos_update.lua`
- Groesse: 382490 Bytes
- SHA256: `6DBF19E6C876C0093F8380578519A9877037AA5799C99E2505CF52E0E3B0291F`

Legacy-Ausgaben:

- `outputs/shadowos_startup_installer.lua`
- `outputs/shadowos_update.lua`

## Bekannte Einschraenkungen

- Das automatische "Was ist neu?"-Popup ist vorbereitet, wird in Phase 5 aber noch nicht automatisch angezeigt.
- Der Monitor-Test nutzt einen Fake-Monitor im CraftOS-PC-Test. Die App- und Renderpfade sind abgedeckt, eine manuelle Ingame-Sichtpruefung bleibt sinnvoll.
- Die sichtbare Versionshistorie ist aus dem aktuellen Projektstand abgeleitet und kann kuenftig pro Release erweitert werden.

## Empfehlung

Phase 5 ist bereit fuer die manuelle Abnahme.

Naechster geplanter Schritt laut Roadmap:

- Phase 6 - Kontakte-System

Keine automatische Fortsetzung.
