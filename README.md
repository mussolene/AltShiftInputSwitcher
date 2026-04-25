# AltShiftInputSwitcher

[![CI](https://github.com/mussolene/AltShiftInputSwitcher/actions/workflows/ci.yml/badge.svg)](https://github.com/mussolene/AltShiftInputSwitcher/actions/workflows/ci.yml)
[![Release](https://github.com/mussolene/AltShiftInputSwitcher/actions/workflows/release.yml/badge.svg)](https://github.com/mussolene/AltShiftInputSwitcher/actions/workflows/release.yml)
[![Latest release](https://img.shields.io/github/v/release/mussolene/AltShiftInputSwitcher?sort=semver)](https://github.com/mussolene/AltShiftInputSwitcher/releases/latest)

Windows-style layout switching for Mac users who work with Remote Desktop.

AltShiftInputSwitcher is a small native macOS menu bar helper. In regular macOS apps, `Option+Shift` switches the local macOS input source. When Microsoft Remote Desktop or Windows App is active, the shortcut is passed through so the remote Windows session can handle `Alt+Shift`.

## Why

macOS does not provide a clean Windows-style `Alt+Shift` layout switcher, especially when the same shortcut must keep working inside remote Windows sessions. This helper keeps the two contexts separate:

- macOS focused: `Option+Shift` switches the local input source.
- Remote Desktop / Windows App focused: `Alt+Shift` reaches Windows.

## Features

- Menu bar only; no Dock icon.
- Native Swift app using macOS input source APIs.
- RDP-aware pass-through for Microsoft Remote Desktop and Windows App.
- Switches on release of a clean `Option+Shift` chord, so `Option+Shift+F` style shortcuts are not treated as layout switches.
- Start at Login is opt-in from the menu.
- Permission status is visible in the menu.
- No network access, no telemetry, no analytics.
- Universal Apple Silicon + Intel DMG from GitHub Releases.

## Install

1. Download `AltShiftInputSwitcher.dmg` from the [latest release](https://github.com/mussolene/AltShiftInputSwitcher/releases/latest).
2. Open the DMG.
3. Drag `AltShiftInputSwitcher.app` to Applications.
4. Open the app once from Applications.
5. Grant the requested macOS permissions:
   - `Privacy & Security -> Input Monitoring`
   - `Privacy & Security -> Accessibility`

Unsigned builds may require right-clicking the app and choosing Open, or using Open Anyway in macOS Privacy & Security.

## Security Model

The app only observes keyboard events needed for the shortcut and only changes the local macOS input source. It does not send data anywhere and does not use the network.

The permissions are required by macOS:

- Input Monitoring: detect `Option+Shift`.
- Accessibility: suppress the pure local shortcut after switching.

## Documentation

- [English](docs/README.en.md)
- [Русский](docs/README.ru.md)

## License

MIT. See [LICENSE](LICENSE).
