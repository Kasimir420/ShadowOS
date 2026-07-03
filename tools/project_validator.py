from __future__ import annotations

from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[1]

REQUIRED_FILES = [
    "boot.lua",
    "startup.lua",
    "system/kernel.lua",
    "system/logger.lua",
    "system/crash_reporter.lua",
    "system/backup_manager.lua",
    "system/recovery_manager.lua",
    "system/developer_tools.lua",
    "system/performance_manager.lua",
    "system/peripheral_manager.lua",
    "system/sound_manager.lua",
    "system/trash_manager.lua",
    "system/printer_manager.lua",
    "system/display_manager.lua",
    "system/animation_manager.lua",
    "system/screensaver_manager.lua",
    "system/statistics_manager.lua",
    "system/changelog_manager.lua",
    "system/on_screen_keyboard.lua",
    "system/monitor_manager.lua",
    "system/settings.lua",
    "system/language_manager.lua",
    "system/minecraft_date.lua",
    "system/message_bus.lua",
    "system/process_manager.lua",
    "system/window_manager.lua",
    "system/permission_manager.lua",
    "system/app_manager.lua",
    "system/app_store.lua",
    "system/package_manager.lua",
    "system/plugin_manager.lua",
    "system/contact_manager.lua",
    "system/shadownet_manager.lua",
    "system/chat_history.lua",
    "system/network_manager.lua",
    "system/theme_manager.lua",
    "system/wallpaper_manager.lua",
    "system/desktop_icons.lua",
    "system/notification_center.lua",
    "system/redraw_manager.lua",
    "system/desktop.lua",
    "system/ui.lua",
    "lib/shadow_api.lua",
    "apps/terminal.lua",
    "apps/file_manager.lua",
    "apps/settings.lua",
    "apps/chat.lua",
    "apps/contacts.lua",
    "apps/shadownet_messages.lua",
    "apps/companies.lua",
    "apps/factions.lua",
    "apps/package_manager.lua",
    "apps/notes.lua",
    "apps/calculator.lua",
    "apps/games.lua",
    "apps/games/snake.lua",
    "apps/app_manager.lua",
    "apps/paint.lua",
    "apps/printer.lua",
    "apps/browser.lua",
    "apps/shadowpaint_pro.lua",
    "apps/wallpaper_platform.lua",
    "apps/dev_tools.lua",
    "apps/statistics.lua",
    "apps/changelog.lua",
    "apps/terminal.app",
    "apps/files.app",
    "apps/settings.app",
    "apps/chat.app",
    "apps/contacts.app",
    "apps/shadownet_messages.app",
    "apps/companies.app",
    "apps/factions.app",
    "apps/packages.app",
    "apps/notes.app",
    "apps/calculator.app",
    "apps/games.app",
    "apps/snake.app",
    "apps/appmanager.app",
    "apps/paint.app",
    "apps/printer.app",
    "apps/browser.app",
    "apps/shadowpaint_pro.app",
    "apps/wallpaper_platform.app",
    "apps/devtools.app",
    "apps/statistics.app",
    "apps/changelog.app",
    "tests/craftos/phase1_smoke.lua",
    "tests/craftos/phase2_smoke.lua",
    "tests/craftos/phase2_desktop_editor_smoke.lua",
    "tests/craftos/phase3_smoke.lua",
    "tests/craftos/phase4_statistics_smoke.lua",
    "tests/craftos/phase4_statistics_uptime_live_smoke.lua",
    "tests/craftos/phase4_smoke.lua",
    "tests/craftos/phase5_smoke.lua",
    "tests/craftos/phase5_appmanager_scroll_smoke.lua",
    "tests/craftos/phase6_smoke.lua",
    "tests/craftos/phase7_smoke.lua",
    "tests/craftos/phase8_1_file_manager_smoke.lua",
    "tests/craftos/phase8_2_shadownet_messages_smoke.lua",
    "tests/craftos/phase8_3_companies_smoke.lua",
    "tests/craftos/phase8_4_factions_smoke.lua",
    "tests/craftos/phase8_5_developer_tools_smoke.lua",
    "tests/craftos/peripheral_settings_smoke.lua",
    "tests/craftos/display_animation_smoke.lua",
    "tests/craftos/installer_monitor_choice_smoke.lua",
    "tests/craftos/installer_computer_setup_smoke.lua",
    "tests/craftos/installer_touch_controls_smoke.lua",
    "tests/craftos/installer_update_repair_smoke.lua",
    "tests/craftos/update_package_smoke.lua",
    "tests/craftos/installer_reboot_button_startup.lua",
    "tests/craftos/feature_round_smoke.lua",
    "tests/craftos/language_apps_smoke.lua",
    "tests/craftos/storage_resilience_smoke.lua",
    "tests/craftos/setup_touch_round_smoke.lua",
    "data/lang/de.lua",
    "data/lang/en.lua",
    "data/wallpapers/shadowos.nfp",
    "data/themes/shadow_dark.cfg",
    "data/themes/kali_inspired.cfg",
    "data/themes/matrix.cfg",
    "data/themes/retro.cfg",
    "data/contacts.cfg",
    "data/chat_history.cfg",
    "data/app_state.cfg",
    "data/app_store.cfg",
    "data/installed_packages.cfg",
    "data/plugin_state.cfg",
    "data/monitor_layout.cfg",
    "data/notes/.keep",
    "data/trash/.keep",
    "data/games/.keep",
    "data/paint/.keep",
    "data/changelog/.keep",
    "data/shadownet/.keep",
    "apps/games/.keep",
    "docs/future_projects.md",
    "docs/contacts_system.md",
    "docs/shadownet_architecture.md",
    "docs/developer_tools.md",
    "docs/desktop_editor.md",
    "docs/lock_screensaver.md",
    "docs/update_system.md",
    "docs/update_package.md",
    "docs/changelog_system.md",
    "tools/build_update_package.py",
    "plugins/example_tools.cfg",
]

REQUIRED_DIRS = [
    "system",
    "lib",
    "apps",
    "apps/games",
    "docs",
    "plugins",
    "data",
    "data/logs",
    "data/tmp",
    "data/crashes",
    "data/backups",
    "data/snapshots",
    "data/games",
    "data/lang",
    "data/notes",
    "data/paint",
    "data/trash",
    "data/changelog",
    "data/shadownet",
    "data/themes",
    "data/wallpapers",
    "tests",
    "tools",
]


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def main() -> int:
    failures: list[str] = []

    for directory in REQUIRED_DIRS:
        if not (ROOT / directory).is_dir():
            failures.append(f"Ordner fehlt: {directory}")

    for file_name in REQUIRED_FILES:
        path = ROOT / file_name
        if not path.is_file():
            failures.append(f"Datei fehlt: {file_name}")
            continue
        content = read_text(path)
        if "while true do\nend" in content:
            failures.append(f"Leere Endlosschleife gefunden: {file_name}")
        if (
            file_name.endswith(".lua")
            and "return" not in content
            and file_name not in {"boot.lua", "startup.lua"}
            and not file_name.startswith("tests/craftos/")
        ):
            failures.append(f"Lua-Modul ohne return: {file_name}")

    for app_id in ("terminal", "files", "settings", "chat", "contacts", "shadownet_messages", "companies", "factions", "packages", "notes", "calculator", "games", "devtools", "appmanager", "snake", "paint", "printer", "browser", "shadowpaint_pro", "wallpaper_platform", "statistics", "changelog"):
        metadata = ROOT / "apps" / f"{app_id}.app"
        if not metadata.is_file():
            failures.append(f"App-Metadaten fehlen: {app_id}")
            continue
        if f'id = "{app_id}"' not in read_text(metadata):
            failures.append(f"App-ID fehlt in Metadaten: {app_id}")

    if failures:
        print("PHASE6_VALIDATOR_FAIL")
        for failure in failures:
            print(f"- {failure}")
        return 1

    print("PHASE6_VALIDATOR_OK")
    print(f"Gepruefte Dateien: {len(REQUIRED_FILES)}")
    print(f"Gepruefte Ordner: {len(REQUIRED_DIRS)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
