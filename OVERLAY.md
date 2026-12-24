# Overlay: мобильная адаптация и исправления ONLYOFFICE Workspace

Этот репозиторий — форк официального установщика
[ONLYOFFICE OneClickInstall-Workspace](https://github.com/ONLYOFFICE/OneClickInstall-Workspace).
Сам установщик и установленный на его основе Workspace остаются базой; сверху
добавлены два слоя, которые применяются командой `install-overlay.sh`.

Overlay рассчитан на **нативную установку `.deb`/`.rpm` на этом же сервере**
(вариант `N` в официальном установщике, файлы в `/var/www/onlyoffice` и nginx
на хосте). Docker-установка этим overlay не поддерживается: файлы внутри
контейнера нужно менять отдельно. Проверено на ONLYOFFICE Workspace 12.9.0.710.

## Что входит

### `layers/portal-mobile` — мобильная адаптация

CSS и JS подключаются через nginx как отдельный слой. На ширине до 1023 CSS px
перестраиваются:

- список и фильтр «Людей»;
- новости «Сообщества»;
- список, фильтр и окно доступа «Файлов»;
- шапка и месячная сетка календаря;
- вводный экран CRM;
- список задач и панель действий «Проектов»;
- общие механики: off-canvas-меню, верхняя панель, фильтры, окна доступа,
  нижние листы действий, история версий.

Слой описан в [`layers/portal-mobile/README.md`](layers/portal-mobile/README.md).

### `layers/workspace-fix` — XSLT, unload и короткие ссылки

- поднимает локальный сервис на `libxslt` и возвращает в браузер
  `XSLTProcessor`, чтобы список файлов снова рисовался после удаления XSLT
  из Chromium;
- перенаправляет `unload` на `pagehide`;
- помнит короткие share-ссылки **файлов и папок**: сервис читает
  `short_links`, а браузерный шим подменяет длинные ссылки в JSON-ответах
  портала на `/sh/...`.

Слой описан в [`layers/workspace-fix/README.md`](layers/workspace-fix/README.md).

Новогоднее оформление в overlay **не входит**. Оно остаётся отдельным
репозиторием [`onlyoffice-workspace-holiday`](https://github.com/RoBiN19666/onlyoffice-workspace-holiday).

## Установка

### Если ONLYOFFICE Workspace уже установлен

```bash
cd /opt/onlyoffice-workspace
sudo bash install-overlay.sh
```

Скрипт проверит, что база установлена, применит оба слоя, перезагрузит nginx и
проверит, что установленный `shortlink-shim.js` содержит поддержку `doc`/`share`.

### Если Workspace ещё не установлен

Используйте официальный установщик из этого репозитория и выберите нативную
установку пакетами (`N`), а не Docker:

```bash
sudo bash workspace-install.sh
sudo bash install-overlay.sh
```

После установки откройте портал и обновите страницу с `Ctrl+F5`.

## Другие команды

```bash
sudo bash install-overlay.sh --only-mobile   # только мобильный слой
sudo bash install-overlay.sh --only-fix      # только XSLT/unload/short-link
sudo bash uninstall-overlay.sh               # снять overlay, база остаётся
```

Обновление:

```bash
cd /opt/onlyoffice-workspace
git pull --ff-only
sudo bash install-overlay.sh
```

## Проверка

```bash
grep -q 'doc|share' /var/www/onlyoffice/xslt-polyfill/shortlink-shim.js && echo "shortlink shim: OK"
test -s /var/www/onlyoffice/portal-mobile/portal-mobile.css && echo "mobile CSS: OK"
systemctl status xslt-transform --no-pager
curl -sI http://127.0.0.1/xslt-polyfill/xslt-shim.js | head -n 1
```

Поддержку short-link для папок можно проверить по индексу:

```bash
curl -s 'http://127.0.0.1:5099/health'       # ok
```

В окне доступа к папке действие «Сократить ссылку» должно копировать короткий
адрес, а после закрытия и повторного открытия окна короткая ссылка должна
оставаться.

## Лицензии

Официальный установщик и остальные файлы upstream распространяются по
Apache License 2.0 (см. корневой `LICENSE`). Файлы overlay-слоёв имеют
собственные лицензии MIT в `layers/*/LICENSE`.
