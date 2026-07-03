# ShadowOS Changelog-System

Status: Phase 5

## Zweck

Das Changelog-System speichert lokal, welche Version installiert ist, welche Updates durchgefuehrt wurden und ob fuer eine neue Version spaeter ein "Was ist neu?"-Fenster angezeigt werden soll.

## Zentrale Versionsquelle

Zur Laufzeit gelten:

- `kernel.version` als technische Build-Version
- `kernel.display_version` als sichtbare ShadowOS-Version

Changelog und Statistics lesen diese Werte ueber den Kernel. Die lokale Update-Historie liegt separat in `data/changelog.cfg`.

## Lokales Datenformat

`data/changelog.cfg` ist eine serialisierte Lua-Tabelle:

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

`updates` enthaelt Eintraege mit:

- `from_version`
- `to_version`
- `display_version`
- `installed_at`
- `source`
- `changed_count`
- `added_count`
- `removed_count`
- `note`

## Update-Integration

Installer und eigenstaendiges Update-Paket migrieren `data/changelog.cfg`, erhalten bestehende Daten und erzeugen bei Update/Reparatur lokale Eintraege.

## Was-ist-neu-Infrastruktur

Der Manager kann erkennen, ob `pending_whats_new` aktiv ist. Das automatische Popup ist vorbereitet, wird in Phase 5 aber noch nicht automatisch angezeigt.
