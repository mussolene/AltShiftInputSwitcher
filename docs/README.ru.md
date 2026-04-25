# AltShiftInputSwitcher

[English](README.en.md)

AltShiftInputSwitcher - небольшое приложение для строки меню macOS, которое переключает источники ввода через `Option+Shift`.

Приложение рассчитано на пользователей, которым привычно переключение раскладки в стиле Windows. В обычных macOS-приложениях оно переключает локальный источник ввода macOS и подавляет событие `Option+Shift`, чтобы активное приложение не реагировало на эту комбинацию. Когда активен Microsoft Remote Desktop или Windows App, комбинация пропускается дальше, чтобы удаленная Windows-сессия сама обработала `Alt+Shift`.

## Поведение

- `Option+Shift` в macOS-приложениях переключает источник ввода macOS.
- `Option+Shift` в Microsoft Remote Desktop / Windows App передается в Windows как `Alt+Shift`.
- Переключение происходит при отпускании чистой комбинации `Option+Shift`. Если нажата еще одна клавиша, переключение отменяется.
- Приложение работает из строки меню, а не из Dock.
- В меню есть статус разрешений, Start at Login, переходы в настройки приватности и Quit.
- Start at Login никогда не включается автоматически.
- У приложения нет сетевых запросов, телеметрии и аналитики.

## Установка из DMG

1. Скачайте `AltShiftInputSwitcher.dmg` из GitHub Release.
2. Откройте DMG.
3. Перетащите `AltShiftInputSwitcher.app` в Applications.
4. Один раз запустите `AltShiftInputSwitcher` из Applications.
5. Разрешите приложение в настройках приватности macOS:
   - `Privacy & Security -> Input Monitoring`
   - `Privacy & Security -> Accessibility`

Если разрешений нет, приложение остается в строке меню и показывает текущий статус разрешений, а не закрывается.

Bundle identifier приложения: `com.maxon.AltShiftInputSwitcher`.

## Запуск при входе

Включите `Start at Login` через иконку приложения в строке меню.

Не включайте Start at Login, пока приложение запущено прямо из смонтированного DMG. Сначала переместите его в Applications.

## Локальная сборка

```sh
./scripts/build.sh
```

Собранное приложение появится здесь:

```text
build/AltShiftInputSwitcher.app
```

## Сборка DMG

```sh
make dmg
```

DMG и checksum появятся здесь:

```text
build/AltShiftInputSwitcher.dmg
build/AltShiftInputSwitcher.dmg.sha256
```

## Версионирование

Локальная сборка использует валидную версию из `Info.plist` и build number из количества git-коммитов. Это оставляет dev-сборки корректными для macOS без ручного изменения версии.

Release workflow берет marketing version из git-тега `vX.Y.Z` и записывает ее в `CFBundleShortVersionString`. `CFBundleVersion` записывается из номера запуска GitHub Actions (`github.run_number`).

## Локальная установка для разработки

```sh
./scripts/install.sh
```

Скрипт копирует приложение сюда:

```text
/Applications/AltShiftInputSwitcher.app
```

Проверить запущенный процесс:

```sh
make status
```

Остановить приложение:

```sh
make stop
```

Если после пересборки разрешения macOS устарели:

```sh
RESET_TCC=1 ./scripts/install.sh
```

## GitHub Release

CI собирает приложение на push и pull request. Push semver-тега `v*.*.*` собирает universal DMG и публикует его в GitHub Releases:

```sh
git tag v1.0.0
git push origin v1.0.0
```

Тег является источником правды для релизной версии приложения. Например, тег `v1.0.0` соберет приложение с `CFBundleShortVersionString = 1.0.0`.

Для стандартного release workflow не нужен Apple Developer Program. Если signing secrets не настроены, GitHub Actions соберет ad-hoc signed DMG и прикрепит его к релизу.

Для Developer ID signed и нотаризованных релизов настройте опциональные GitHub Actions secrets:

```text
APPLE_CERT_P12
APPLE_CERT_P12_PASSWORD
APPLE_ID
APPLE_TEAM_ID
APPLE_PASSWORD
MACOS_CODE_SIGN_IDENTITY
```

macOS Gatekeeper может предупреждать об ad-hoc signed и ненотаризованной сборке.

## Лицензия

MIT. См. [LICENSE](../LICENSE).
