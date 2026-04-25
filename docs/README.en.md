# AltShiftInputSwitcher

[Русский](README.ru.md)

AltShiftInputSwitcher is a small macOS menu bar helper that switches keyboard input sources with `Option+Shift`.

It is intended for users who prefer the Windows-style layout switch shortcut. In regular macOS apps, the helper switches the local macOS input source and suppresses the `Option+Shift` event so the foreground app does not react to it. When Microsoft Remote Desktop or Windows App is active, the helper passes the shortcut through so the remote Windows session can handle `Alt+Shift`.

## Behavior

- `Option+Shift` in macOS apps switches the macOS input source.
- `Option+Shift` in Microsoft Remote Desktop / Windows App is passed to Windows as `Alt+Shift`.
- Layout switching happens on release of a clean `Option+Shift` chord. If another key is pressed, the switch is cancelled.
- The app runs from the menu bar, not the Dock.
- The menu bar item provides permission status, Start at Login, privacy settings shortcuts, and Quit.
- Start at Login is never enabled automatically.
- The app has no network access, telemetry, or analytics.

## Install from DMG

1. Download `AltShiftInputSwitcher.dmg` from a GitHub Release.
2. Open the DMG.
3. Drag `AltShiftInputSwitcher.app` to Applications.
4. Open `AltShiftInputSwitcher` once from Applications.
5. Allow the app in macOS privacy settings:
   - `Privacy & Security -> Input Monitoring`
   - `Privacy & Security -> Accessibility`

If permissions are missing, the app stays open in the menu bar and shows the current permission status instead of quitting.

The app uses the bundle identifier `com.maxon.AltShiftInputSwitcher`.

## Start at Login

Use the menu bar item and enable `Start at Login`.

Do not enable Start at Login while running the app directly from a mounted DMG. Move it to Applications first.

## Build Locally

```sh
./scripts/build.sh
```

The app bundle is written to:

```text
build/AltShiftInputSwitcher.app
```

## Package DMG

```sh
make dmg
```

The DMG and checksum are written to:

```text
build/AltShiftInputSwitcher.dmg
build/AltShiftInputSwitcher.dmg.sha256
```

## Versioning

Local builds use the valid version from `Info.plist` and a build number derived from the git commit count. This keeps development builds macOS-compatible without manually editing the version.

The release workflow uses the git tag `vX.Y.Z` as the marketing version and writes it to `CFBundleShortVersionString`. `CFBundleVersion` is written from the GitHub Actions run number (`github.run_number`).

## Local Install for Development

```sh
./scripts/install.sh
```

The installer copies the app to:

```text
/Applications/AltShiftInputSwitcher.app
```

To check the running process:

```sh
make status
```

To stop the helper:

```sh
make stop
```

If permissions become stale after rebuilding:

```sh
RESET_TCC=1 ./scripts/install.sh
```

## GitHub Release

CI builds the app on pushes and pull requests. Pushing a semver tag named `v*.*.*` builds a universal release DMG and publishes it to GitHub Releases:

```sh
git tag v1.0.0
git push origin v1.0.0
```

The tag is the source of truth for the release version. For example, tag `v1.0.0` builds the app with `CFBundleShortVersionString = 1.0.0`.

No Apple Developer Program account is required for the default release workflow. If no signing secrets are configured, GitHub Actions builds an ad-hoc signed DMG and attaches it to the release.

For Developer ID signed and notarized releases, configure these optional GitHub Actions secrets:

```text
APPLE_CERT_P12
APPLE_CERT_P12_PASSWORD
APPLE_ID
APPLE_TEAM_ID
APPLE_PASSWORD
MACOS_CODE_SIGN_IDENTITY
```

macOS Gatekeeper may warn about ad-hoc signed, unnotarized builds.

## License

MIT. See [LICENSE](../LICENSE).
