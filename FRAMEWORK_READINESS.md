# Psalm Framework: оценка готовности

Дата оценки: 22 декабря 2026 года.

## Итоговая оценка

Текущая готовность framework для разработки игры — **примерно 65%**.

Для прототипа и внутреннего тестового сервера framework уже пригоден. Для публичного production сервера сначала нужны реальный игровой прогон, завершённая persistence модель персонажа, проверка всех игровых flows и несколько исправлений в инфраструктуре.

Оценка не означает процент завершённых строк кода. Это оценка того, насколько основные подсистемы готовы выдерживать реальную игру.

## Оценка по областям

| Область | Готовность | Состояние |
| --- | ---: | --- |
| Bootstrap и loader | 85% | Есть явный manifest, realm routing, module dependencies, deterministic order и обработка ошибок. Loader regression: 7/7. |
| Модульная архитектура | 75% | Есть модули chat, animation, option, player, sync, tree и admin. Есть lifecycle и dependency sorting. |
| Сетевой слой | 80% | `Psalm.Net` имеет очередь отправки, chunking, payload limits, cooldowns и handlers. Нужен нагрузочный прогон в живом сервере. |
| Chat и commands | 75% | Есть обработчики сообщений, команды, typing state, connections и UI. Нужен игровой regression прогон с несколькими игроками. |
| Inventory | 60% | Есть отдельный inventory subsystem, server-authoritative item use/spawn API и regression checks. Live GMod проверка обязательна. |
| Tree | 70% | Есть registration, branches, prerequisites, points, persistence hooks, snapshots, `OnReceipt` и UI. Нужна проверка повторного подключения, reset flows и effects в реальной игре. |
| Admin | 65% | Есть groups, privileges, actions и snapshot UI. Нужна проверка authorization всех server side действий. |
| Persistence и database | 45% | Есть DB abstraction и player data hooks, но persistence не оформлена в единую character lifecycle модель с проверкой загрузки, сохранения и восстановления после disconnect/crash. |
| UI и HUD | 55% | Есть reusable VGUI controls и menus. Нужны resolution, scaling, missing material, input focus и live client tests. |
| Тестирование | 55% | Loader regression: 7/7. Core regression: 11/11. Полноценного integration suite и live server/client smoke suite пока нет. |
| Документация | 50% | Есть README на нескольких языках и локальные Psalm docs. Нет единого API reference с lifecycle, persistence и deployment rules. |
| Production hardening | 40% | Нужны backup/restore procedure, migration strategy, metrics, error reporting, rate-limit audit и deployment checklist. |

## Что уже хорошо

- Framework загружается через явный manifest, а порядок модулей определяется loader-ом.
- Ошибки загрузки модулей и зависимостей собираются и проверяются.
- Сетевой слой не ограничен одиночными `net.WriteTable` вызовами: есть очередь, chunking и ограничения размера.
- Публичные подсистемы разделены по модулям, что упрощает дальнейшую разработку.
- Для tree уже есть серверная валидация состояния: prerequisites, exclusive nodes, points и callbacks.
- Regression checks для loader проходят полностью.

## Что мешает назвать framework готовым к игре

1. **Нет end-to-end игрового прогона.** Mock tests не заменяют запуск dedicated server, подключение нескольких клиентов, смену команды, создание персонажа, reconnect и очистку состояния.
2. **Persistence разрознена.** Player data, character data, inventory и tree state должны иметь документированный lifecycle: load, ready, mutate, save, disconnect recovery.
3. **Database слой требует завершения.** В `sv_database.lua` остаётся TODO по типам и ограничениям таблиц. Нужны migrations и проверка поведения при недоступной базе.
4. **Нет end-to-end проверки.** Standalone regression подтверждает loader и core contracts, но не заменяет dedicated server и client smoke test.
5. **UI требует ручной проверки.** Особенно tree, inventory, spawnmenu, HUD, resolution scaling и client/server timing.
6. **Нет операционной документации.** Нужны правила backup, restore, migration и rollback для production сервера.

## Приоритет перед первым публичным тестом

1. Написать smoke сценарий для dedicated server: fresh player, reconnect, character load, inventory, tree points, unlock, reset.
2. Зафиксировать persistence contract для player и character data.
3. Проверить права admin actions на сервере, включая crafted client requests.
4. Провести live client regression для chat, HUD, inventory, spawnmenu и tree на разных разрешениях.
5. Добавить database migrations, backup procedure и restore drill.

## `schema.buf`

`schema.buf` — собственный контейнер для текущей папки `gamemode/schema`.

Он не является ZIP или 7z архивом. Формат состоит из:

- magic bytes `PSALMBUF` и версии формата;
- JSON metadata header;
- length-prefixed таблицы файлов;
- zlib compression;
- AES-256-GCM encryption и authentication tag.

Для каждого файла сохраняется SHA-256 digest. При восстановлении проверяются:

- magic и metadata;
- расшифровка и authentication tag;
- безопасный относительный путь;
- размер записи;
- SHA-256 содержимого;
- количество восстановленных файлов.

Ключ находится отдельно в `schema.buf.key`. Один `schema.buf` без этого ключа не должен считаться восстановимым. Ключ нельзя коммитить или отправлять вместе с backup.

Pack/unpack:

```powershell
python tools/schema_buf.py pack gamemode/schema schema.buf schema.buf.key
python tools/schema_buf.py unpack schema.buf restored-schema schema.buf.key
```

`schema.buf` пересобран из 12 файлов текущей схемы для релиза `0.2A`; round trip распаковки проверен.

## Статус релиза 0.2A

- City 17 / HL2RP остаётся тестовой schema внутри общего Psalm RP framework.
- Schema version: `0.2A`.
- В schema есть гражданские и Combine jobs/factions, inventory items и контейнер `citizen_satchel`.
- Административная вкладка spawnmenu подключается только на client realm и использует server-authoritative spawn handlers.
- Medicine module поддерживает bleeding, fracture, burn, shock и pain API; consumables ration и water имеют рабочие `UseFunction`.
- Standalone checks: loader `7/7`, core `11/11`, `git diff --check`.
- Live dedicated server/client smoke test ещё не выполнен.
