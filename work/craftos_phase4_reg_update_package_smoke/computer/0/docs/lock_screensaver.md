# ShadowOS Sperrbildschirm und Bildschirmschoner

## Sperren

Der Startmenue-Eintrag `PC sperren` setzt ShadowOS in den gesperrten Zustand.

- Offene Fenster bleiben erhalten.
- Desktop und Fenster werden nicht gezeichnet.
- ShadowOS bleibt aktiv.
- Eingaben werden vom Sperrbildschirm verarbeitet.

## Entsperren

Wenn `login_enabled` aktiv ist und ein Passwort gespeichert wurde, muss das Passwort eingegeben und mit Enter bestaetigt werden.

Wenn kein Passwort aktiv ist, reicht nach dem Sperrbildschirm ein Klick oder Tastendruck.

## Bildschirmschoner

Verfuegbare Modi:

- Matrix-Rain
- Starfield
- ShadowOS Logo

Wenn der Bildschirmschoner beim Sperren aktiv ist, beendet die erste Eingabe nur den Bildschirmschoner. Danach bleibt der Sperrbildschirm sichtbar. Die naechste gueltige Eingabe entsperrt den PC oder nimmt das Passwort entgegen.

## Timeout

Die Einstellung `screensaver_timeout` nutzt Sekundenwerte:

- `0` = Nie
- `60` = 1 Minute
- `300` = 5 Minuten
- `600` = 10 Minuten
- `1800` = 30 Minuten

Nach Ablauf startet der Bildschirmschoner ohne den PC zu sperren. Eine Eingabe beendet ihn und kehrt zum Desktop zurueck.

## Sound-Vorbereitung

Der Sound-Manager besitzt vorbereitete Hooks fuer:

- `lock`
- `unlock`

Die Hooks sind ueber `lock_sound` und `unlock_sound` konfigurierbar und koennen spaeter mit eigenen Sound-Einstellungen erweitert werden.
