# Overlay: мобильная адаптация, тема и исправления ONLYOFFICE Workspace 12.9.1+

Этот репозиторий — форк официального установщика
[ONLYOFFICE OneClickInstall-Workspace](https://github.com/ONLYOFFICE/OneClickInstall-Workspace).
Сам установщик и установленный на его основе Workspace остаются базой; сверху
добавлены слои, которые применяются командой `install-overlay.sh`.

Overlay рассчитан на **нативную установку `.deb` на Debian/Ubuntu** (вариант `N`
в официальном установщике, файлы в `/var/www/onlyoffice` и nginx на хосте).
Docker-установка не поддерживается: файлы внутри контейнера нужно менять
отдельно. RPM-вариант в overlay не входит.

**Целевая версия — ONLYOFFICE 12.9.1+.** В 12.9.1 ONLYOFFICE исправил
`XSLTProcessor` у себя: список файлов строится через `XPathEvaluator`, и
серверный XSLT-полифилл больше не нужен. Для 12.9.0 (включая 12.9.0.710)
используйте отдельный
[onlyoffice-workspace-fix](https://github.com/RoBiN19666/onlyoffice-workspace-fix)
вместе с mobile-слоем; `install-overlay.sh` этого репозитория на 12.9.0
останавливается с подсказкой.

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

Если `portal-mobile.js` не загрузился, CSS оставляет боковую панель видимой:
off-canvas-правила применяются только к `html.oom-mobile`, который добавляет
скрипт.

Слой описан в [`layers/portal-mobile/README.md`](layers/portal-mobile/README.md).

### `layers/workspace-fix` — unload, короткие ссылки и тема

Историческое имя слоя и путей (`/opt/xslt-service`,
`/var/www/onlyoffice/xslt-polyfill`, unit `xslt-transform`) сохранено, чтобы
12.9.0-overlay можно было заменить на месте. XSLT-части здесь больше нет:

- перенаправляет `unload` на `pagehide` (включая `window.onunload`, который
  Files ставит из родительского окна);
- помнит короткие share-ссылки **файлов и папок**: сервис читает
  `short_links`, а браузерный шим подменяет длинные ссылки в JSON-ответах
  портала на `/sh/...`;
- фиксирует системную тему между перезапусками браузера: продлевает
  `mode_theme_key` cookie и дублирует итоговый режим в
  `localStorage.onlyoffice_mode_theme`;
- `/xslt-polyfill/transform` не устанавливается, `xslt-shim.js` удаляется.

Слой описан в [`layers/workspace-fix/README.md`](layers/workspace-fix/README.md).

Новогоднее оформление в overlay **не входит**. Оно остаётся отдельным
репозиторием [`onlyoffice-workspace-holiday`](https://github.com/RoBiN19666/onlyoffice-workspace-holiday).

## Установка

### Если ONLYOFFICE Workspace уже установлен

```bash
cd /opt/onlyoffice-workspace
sudo bash install-overlay.sh
```

Скрипт проверит версию Files-модуля (на 12.9.0 откажется), применит оба слоя,
перезагрузит nginx и проверит, что установленный `shortlink-shim.js` содержит
поддержку `doc`/`share`.

### Если Workspace ещё не установлен

Используйте официальный установщик из этого репозитория с локальными
скриптами и выберите нативную установку пакетами (`N`), а не Docker:

```bash
sudo bash workspace-install.sh --localscripts true
sudo bash install-overlay.sh
```

Перед этим скачайте офлайн-пакет Elasticsearch:

```bash
sudo bash scripts/fetch-elasticsearch.sh
```

Или выполните всё одной командой (скрипт сам скачает Elasticsearch, вызовет
установщик, а затем применит overlay):

```bash
sudo bash install-workspace-offline.sh
```

После установки откройте портал и обновите страницу с `Ctrl+F5`.

### Переход с overlay для 12.9.0

1. Обновите ONLYOFFICE до 12.9.1+ (это отдельное окно простоя).
2. Запустите `sudo bash install-overlay.sh` из этого репозитория. Он заменит
   nginx-include, сервис и шимы; старые `*.xsl` и `xslt-shim.js` удалит.
3. При желании предварительно снимите старый overlay его `uninstall-overlay.sh`.

## Офлайн Elasticsearch 7.16.3

Официальный установщик ONLYOFFICE ставит Elasticsearch 7.16.3 из
`artifacts.elastic.co`. В этом форке пакет вынесен в GitHub Release:

```
https://github.com/RoBiN19666/onlyoffice-workspace/releases/download/elasticsearch-7.16.3/elasticsearch-7.16.3-amd64.deb
```

`scripts/fetch-elasticsearch.sh` скачивает его в
`bundles/elasticsearch-7.16.3-amd64.deb` и проверяет SHA-256
`03992d97930b734155981076b3cd250c22742f3876f5f135f374940d1cb3ae2e`.
Если пакет уже лежит по этому пути (например, скачан через VPN), скрипт
проверит и переиспользует его.

При установке с `--localscripts true` базовый `install-Debian.sh` также
пытается скачать этот bundle автоматически, если Elasticsearch ещё не
установлен. Явный вызов `scripts/fetch-elasticsearch.sh` нужен, если вы
хотите подготовить пакет заранее или проверить загрузку отдельно.

Патчи базового установщика:

- `install-Debian/install-preq.sh` не добавляет Elastic APT-репозиторий и
  ставит локальный `.deb`, если он есть;
- `install-Debian/install-app.sh` при обновлении не требует
  `elasticsearch=7.16.3` из внешнего репозитория, если локальный пакет
  подготовлен.

Для ONLYOFFICE используется именно Elasticsearch 7.16.3; Logstash и Kibana
в базовый Workspace не входят и в этот overlay не добавляются. Пакет
предназначен для Debian/Ubuntu (`.deb`); RPM-вариант не включён.

## Другие команды

```bash
sudo bash install-overlay.sh --only-mobile   # только мобильный слой
sudo bash install-overlay.sh --only-fix      # только unload/short-link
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
test -s /var/www/onlyoffice/xslt-polyfill/theme-shim.js && echo "theme shim: OK"
test -s /var/www/onlyoffice/portal-mobile/portal-mobile.css && echo "mobile CSS: OK"
systemctl status xslt-transform --no-pager
curl -s 'http://127.0.0.1:5099/health'       # ok
```

На 12.9.1+ файл `xslt-shim.js` в `/var/www/onlyoffice/xslt-polyfill/` должен
отсутствовать, а location `/xslt-polyfill/transform` — не устанавливаться.

В окне доступа к папке действие «Сократить ссылку» должно копировать короткий
адрес, а после закрытия и повторного открытия окна короткая ссылка должна
оставаться.

## Безопасность

- `/transform` в этом overlay отсутствует: серверный XSLT не нужен и не
  поднимается.
- Сервис слушает только `127.0.0.1`; наружу смотрит только точечный
  `/xslt-polyfill/short-link`, который отвечает по известному длинному адресу
  (с токеном доступа).
- Сервис читает строку подключения портала и ходит в БД под тем же
  пользователем (обычно `root`). Для production лучше завести отдельного
  MySQL-пользователя с одним правом `SELECT` на `short_links` и прописать его
  в `/opt/xslt-service/db.json`.
- Анонимного `/transform` здесь нет; `/short-link` отвечает только по
  известному длинному адресу.
- `theme-shim.js` только продлевает first-party cookie `mode_theme_key` и
  пишет `onlyoffice_mode_theme` в `localStorage`; сетевых запросов не делает.

## Лицензии

Официальный установщик и остальные файлы upstream распространяются по
Apache License 2.0 (см. корневой `LICENSE`). Файлы overlay-слоёв имеют
собственные лицензии MIT в `layers/*/LICENSE`.
