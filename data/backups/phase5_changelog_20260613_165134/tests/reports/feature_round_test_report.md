# ShadowOS Entwicklungsrunde Bericht

## Zusammenfassung

Diese Runde erweitert ShadowOS nach dem erfolgreichen manuellen Ingame-Test um Monitor-Bedienung, Systemaktionen, Settings, Sounds, Apps und vorbereitete Systembereiche.

Snapshot vor Aenderungen:

```text
data/backups/dev_round_20260609_000257
```

## Geaendert

- Monitor-Fensterdrag auf aktiven Monitoren: Titel antippen, Zielposition antippen.
- Startmenue mit neuem Eintrag `ShadowOS verlassen`.
- Sauberes Verlassen zur CraftOS-Shell ohne Computer-Neustart.
- Bootanimation mit einstellbarer Dauer und Vorschau.
- Optionaler Boot- und Shutdown-Sound ueber Speaker.
- Neuer modularer Sound Manager.
- Neuer modularer Papierkorb Manager.
- Datei-Manager mit Papierkorb, Restore und bestaetigtem Leeren.
- Notizen-App mit einzelnen Dateien unter `/data/notes/`.
- Rechner-App mit sicherem Parser fuer Grundrechenarten.
- Spiele-App und Ordnerstruktur `/apps/games/` und `/data/games/`.
- Anklickbare Taskleisten-Uhr mit Uhrzeit, Tag, Uptime, Computer-ID, Hostname und Netzwerkstatus.
- Wallpaper-Auswahl in den Einstellungen.
- Erweiterte Systeminformationen in Dev Tools und Terminal.
- Vorbereiteter Update-Kanal `stable`, `beta`, `developer`.
- Vollinstaller aktualisiert.

## Wichtige Dateien

```text
system/kernel.lua
system/window_manager.lua
system/desktop.lua
system/settings.lua
system/sound_manager.lua
system/trash_manager.lua
system/developer_tools.lua
lib/shadow_api.lua
apps/settings.lua
apps/file_manager.lua
apps/notes.lua
apps/calculator.lua
apps/games.lua
apps/*.app
tools/build_full_installer.py
tools/project_validator.py
README.md
tests/craftos/feature_round_smoke.lua
```

## Tests

Projektvalidator:

```text
PHASE6_VALIDATOR_OK
Gepruefte Dateien: 81
Gepruefte Ordner: 15
```

Finaler Regressionlauf:

```text
phase1: marker=True timeout=False failText=False
phase2: marker=True timeout=False failText=False
phase3: marker=True timeout=False failText=False
phase4: marker=True timeout=False failText=False
phase5: marker=True timeout=False failText=False
phase6: marker=True timeout=False failText=False
peripheral: marker=True timeout=False failText=False
display: marker=True timeout=False failText=False
feature: marker=True timeout=False failText=False
```

Batch:

```text
work/final_full_regression_20260609_002423
```

Installer-Test:

```text
INSTALL_SUCCESS=True
INSTALL_TIMEOUT=False
PHASE6_SMOKE_OK
FEATURE_ROUND_SMOKE_OK
```

Installer-Batch:

```text
work/installer_feature_round_20260609_002538
```

Monitor-Installer und Neustartbutton:

```text
INSTALLER_MONITOR_CHOICE_OK
REBOOT_BUTTON_OK
```

## Logs und Crash Reports

Projekt:

```text
Crash Reports: 0
Log-Dateien: 5
```

Frische Installer-Testinstallation:

```text
Crash Reports: 0
Log-Dateien: 4
```

## Offene Punkte

- Mehrere Monitore werden weiterhin gespiegelt, nicht als getrennte Arbeitsflaechen betrieben.
- Monitor-Fensterdrag nutzt bewusst Zweitouch-Bedienung, weil CC:Tweaked-Monitore keine normalen Drag-Events liefern.
- Drucker werden erkannt, aber noch nicht als Druckdienst genutzt.
- Update-Kanal ist nur vorbereitet; es gibt noch kein echtes Online-Update.

## Abnahme

Die Entwicklungsrunde ist bereit fuer Abnahme.
