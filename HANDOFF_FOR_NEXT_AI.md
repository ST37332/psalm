# Psalm Framework — передача проекта следующему ИИ

## Назначение документа

Этот файл содержит полный контекст проекта и список задач для продолжения разработки. Следующий ИИ должен сначала прочитать этот документ, затем проверить фактическое состояние рабочей папки и только после этого менять код.

Дата подготовки: 22 декабря 2026 года.

---

## 1. Проект

Psalm — framework для Garry's Mod на Lua/GLua.

Рабочая директория:

```text
D:/steamcmd/city-44/garrysmod/gamemodes/psalm
```

Основная цель ближайшего этапа — получить играбельную тестовую HL2RP схему City 17, которую можно запускать на dedicated server и проверять несколькими игроками.

Базовый gamemode: `sandbox`.

Основные каталоги:

```text
gamemode/
  init.lua, cl_init.lua, shared.lua
  framework/
    bootstrap/       loader, manifest, regression checks
    core/            базовые сервисы, сеть, validation, logging
    runtime/         module/addon managers
    libraries/       inventory, jobs, database, utilities
    meta/            player/character metatables
    modules/         admin, animation, chat, medicine, option, player, sync, tree
    ui/              VGUI controls and menus
  schema/
    sh_schema.lua
    config/
    addons/
tools/
  schema_buf.py
schema.buf
FRAMEWORK_READINESS.md
```

---

## 2. Правило общения

Пользователь отдельно попросил не показывать внутренние операции агента.

Нельзя отправлять пользователю:

- дампы `git status`, `grep`, `read`, `edit` и другие внутренние записи;
- длинные пошаговые планы перед каждым действием;
- незавершённые фразы вроде «сейчас исправляю» как будто работа уже закончена;
- заявления о проверенной готовности без фактического запуска проверки;
- исходный код прямо в сообщении вместо записи его в нужный файл.

Нужно:

- работать непосредственно в репозитории;
- показывать только краткий итог после завершения работы;
- указывать изменённые файлы и реальные результаты проверок;
- честно сообщать, если Garry's Mod runtime или dedicated server не запускался;
- не говорить, что релиз опубликован, пока не выполнены commit и push.

---

## 3. Правило версий

Текущая целевая версия после ближайшего обновления:

```text
0.2A
```

Формат версии должен быть `0.2A`, без `.1`, `.0`, `.test` и других лишних частей.

Пользователь зафиксировал особое правило перехода:

```text
0.9A -> 1.0A
```

После `0.9A` нельзя выпускать `0.10A`. Переход на `1.0A` должен быть большим, красивым и заметным обновлением. Следующий ИИ обязан сохранить это правило в документации и учитывать его в дальнейшем планировании.

---

## 4. История уже сделанных изменений

Опубликованные коммиты до незавершённого этапа:

```text
b6d8830 Redesign tree module architecture
22b4190 Add tree point registration and node receipts
2da3556 Add encrypted schema buffer backup and readiness report
```

Ветка:

```text
main
```

Последняя опубликованная версия до текущего этапа была примерно `0.1.3A.27`.

В `origin/main` уже находятся redesign tree module и point registration.

---

## 5. Незавершённые изменения в рабочем дереве

На момент передачи в рабочем дереве присутствуют незакоммиченные изменения, относящиеся к следующим задачам:

### Framework

- `gamemode/framework/bootstrap/loader.spec.lua`
  - regression harness был обновлён для module file entries в формате `{path = ..., realm = ...}`;
  - добавлен medicine module в список модулей;
  - количество ожидаемых модулей изменено с 7 на 8.

- `gamemode/framework/core/core.spec.lua`
  - добавлен standalone stub `math.Clamp`, чтобы inventory regression не падал в Lua 5.1.

- `gamemode/framework/modules/tree/sh_tree.lua`
  - добавлена поддержка `OnRestore`/`onRestore` у tree nodes.

- `gamemode/framework/modules/tree/sv_tree.lua`
  - добавлено сохранение `treeUnlocked`;
  - восстановление `treeUnlocked` вместе с `treePoints`;
  - вызов `OnRestore` для восстановленных и default nodes;
  - сохранение unlock state после unlock, lock и reset.

- `gamemode/framework/modules/medicine/`
  - создан новый модуль medicine;
  - присутствуют `module.lua`, `sh_medicine.lua`, `sv_medicine.lua`;
  - модуль добавлен в loader через module discovery;
  - server файл должен загружаться только на server realm.

### Schema

Старая schema была заменена на минимальную HL2RP тестовую схему City 17.

Изменены или добавлены:

- `gamemode/schema/sh_schema.lua`
- `gamemode/schema/config/sh_jobs.lua`
- `gamemode/schema/config/sh_items.lua`
- `gamemode/schema/config/tree/sh_skills.lua`
- `gamemode/schema/config/factions/sh_combine.lua`
- `gamemode/schema/config/factions/sh_citizens.lua`
- `gamemode/schema/addons/base/sh_core.lua`
- `gamemode/schema/addons/base/extra/sv_custom.lua`
- `gamemode/schema/addons/base/gui/cl_hud.lua`
- `gamemode/schema/addons/base/gui/cl_spawnmenu.lua`

Старый addon `gamemode/schema/addons/squad/` был удалён.

Важно: перед дальнейшей работой нужно проверить фактическое содержимое файлов. В предыдущем контексте вывод инструмента иногда показывал старое содержимое после редактирования, поэтому нельзя доверять старому логу без повторного чтения файла.

---

## 6. Целевая HL2RP тестовая schema

Schema должна оставаться небольшой и пригодной для первого публичного теста.

### Фракции и jobs

Должны присутствовать:

- гражданская фракция;
- гражданин как default job;
- гражданский медик;
- механик;
- фракция Civil Protection / Combine;
- новобранец ГО;
- офицер ГО.

Все jobs должны корректно регистрироваться через `Psalm.Jobs:RegisterFaction`, `RegisterCategory` и `Register`.

Нужно проверить:

- default job существует;
- faction/category references корректны;
- модели являются существующими стандартными моделями GMod;
- job registration не падает при server boot.

### Предметы

В schema должны быть зарегистрированы через `Psalm.Inv:RegisterItem`:

- `bandage` — бинт;
- `medkit` — медицинская сумка;
- `painkillers` — обезболивающее;
- `ration` — гражданский рацион;
- `water_can` — вода;
- `id_card` — удостоверение;
- `radio_handheld` — рация;
- `scrap_metal` — металлолом.

Контейнер:

- `citizen_satchel`.

Проверить все поля, которые реально поддерживает inventory API: `name`, `description`, `itemType`, `gridW`, `gridH`, `stackSize`, `weight`, `UseFunction`, `EquipFunction`, `container`.

Нельзя оставлять бесполезные строки вроде `use = "consume_ration"`, если framework не обрабатывает поле `use`. Для каждого consumable нужен настоящий `UseFunction` либо предмет должен быть явно обозначен как пока неиспользуемый материал.

Критически важно:

- `sh_inv.lua` сам удаляет consumable после успешного `UseFunction`;
- schema item `UseFunction` не должен самостоятельно вызывать `Psalm.Inv.RemoveItem`, иначе предмет спишется дважды;
- `UseFunction` должен возвращать `false`, если действие не выполнено;
- server должен повторно валидировать все действия.

### Skills

Существующий tree id должен остаться:

```text
skills
```

Существующий point type должен остаться:

```text
skill_point
```

Нужно сохранить и развивать ветку:

```text
medicine
```

Медицинская ветка должна включать как минимум:

- `medicine_root` — default node;
- `medicine_diagnosis`;
- `medicine_bandaging`;
- `medicine_triage`;
- `medicine_trauma`;
- `medicine_surgery`.

Также сейчас запланированы ветки:

- `survival`;
- `social`.

Каждая ветка должна иметь ровно один доступный default node. Prerequisites должны ссылаться на существующие nodes. Нельзя создавать циклические зависимости.

Медицинские nodes должны применять эффекты через `OnReceipt` и восстанавливать их через `OnRestore`.

---

## 7. Medicine module: текущее назначение и задачи

Medicine module должен быть серверным игровым слоем поверх обычного player HP.

Планируемые injury types:

- bleeding;
- fracture;
- burn;
- shock;
- pain.

Публичный API должен включать примерно:

```lua
Psalm.Medicine.AddInjury(ply, kind, data)
Psalm.Medicine.RemoveInjury(ply, kind)
Psalm.Medicine.Treat(ply, kind, quality)
Psalm.Medicine.Diagnose(ply)
Psalm.Medicine.GetSummary(ply)
Psalm.Medicine.HasInjury(ply, kind)
```

Нужно обязательно проверить и исправить:

1. `Medicine.GetLevel` и `SetLevel` не должны хранить уровни глобально для всех игроков.
2. `Medicine.SetLevel` должен валидировать player и id.
3. Не должно быть обращений к несуществующему `Medicine.INJURY.PAIN`; используется `Medicine.INJURY_PAIN`.
4. Hitgroup должен определяться корректно через player hitgroup API. Нельзя полагаться на случайное поле `ent.LastHitGroup`, если оно не установлено framework-ом.
5. Bleeding chance и bleed rate должны иметь понятные значения по умолчанию.
6. Bleeding tick должен безопасно работать на dedicated server.
7. Injury state должен очищаться при spawn и не оставлять старые травмы после смерти.
8. `OnRestore` из tree должен повторно применять modifiers после reconnect.
9. Сводка травм должна быть безопасной для сетевой передачи.
10. Нужен механизм лечения, который можно вызвать предметами.

Нужно решить отдельно, как pain, shock и fracture влияют на движение, aim и другие состояния. Не добавлять неподтверждённые эффекты без проверки на реальном GMod runtime.

---

## 8. Spawnmenu вкладка

В schema addon должна быть клиентская вкладка spawnmenu для администраторов.

Цель:

- открыть стандартный spawnmenu;
- увидеть вкладку `Psalm` или `City 17`;
- увидеть список зарегистрированных items;
- увидеть список registered containers;
- нажать кнопку и отправить server request на спавн предмета перед игроком.

Ожидаемый файл:

```text
gamemode/schema/addons/base/gui/cl_spawnmenu.lua
```

В `sh_core.lua` его нужно подключать только на client realm:

```lua
ADDON:Include("gui/cl_spawnmenu.lua", "client")
```

Важные требования:

- сервер должен проверять `ply:IsAdmin()`;
- сервер должен проверять, что id предмета зарегистрирован;
- клиент не должен передавать произвольный entity class;
- UI должен брать список из `Psalm.Items` и `Psalm.Containers`;
- кнопки должны вызывать существующие network names `inventory_spawn_item` и `inventory_spawn_container`, либо нужно согласованно изменить server/client API;
- не полагаться на `spawnmenu.AddCreationTab` без проверки его сигнатуры в GMod;
- проверка на реальном клиенте обязательна, потому что standalone Lua не проверяет VGUI/spawnmenu.

Уже существующий `sh_inv.lua` содержит server handlers:

```text
inventory_spawn_item
inventory_spawn_container
```

Они должны оставаться server-authoritative.

---

## 9. Готовность framework

Предыдущая оценка была около 65% для прототипа/закрытого тестового сервера.

Сильные стороны:

- loader и explicit manifest;
- module dependencies;
- realm routing;
- network queue/chunking/rate limits;
- chat, animation, admin, option, sync и tree modules;
- inventory API и server-side action validation;
- tree point system и persistence hooks;
- loader regression suite;
- standalone core regression suite.

Главные ограничения:

- не было полного live dedicated server/client smoke test;
- database persistence ещё не оформлена как полноценный character lifecycle;
- UI и spawnmenu нельзя считать проверенными без GMod;
- часть schema systems является тестовой заготовкой;
- database migrations, backup/restore drill и deployment checklist требуют доработки;
- medicine module пока нельзя считать production-ready только по standalone тестам.

Название `играбельный` можно использовать только после проверки минимального сценария:

1. server boot без ошибок;
2. client join;
3. character creation/load;
4. default job assignment;
5. inventory initialization;
6. выдача и использование предмета;
7. spawnmenu item spawn администратором;
8. tree snapshot и unlock;
9. reconnect с восстановлением tree points/unlocks;
10. damage -> injury -> treatment;
11. disconnect без Lua errors;
12. второй клиент видит базовые сетевые состояния.

Если live GMod запуска невозможен, в итоговом отчёте нужно прямо написать, что подтверждены только standalone/regression проверки.

---

## 10. Проверки

Не утверждать результат до запуска проверок.

Доступные standalone команды из корня проекта:

```powershell
lua gamemode/framework/bootstrap/loader.spec.lua "D:/steamcmd/city-44/garrysmod/gamemodes/psalm"
lua gamemode/framework/core/core.spec.lua "D:/steamcmd/city-44/garrysmod/gamemodes/psalm"
```

Ожидаемые результаты на текущем этапе:

```text
loader regression: 7 tests passed
All 11 core regression checks passed.
```

Ранее loader regression падал из-за того, что test harness конкатенировал table entry из module metadata:

```lua
{path = "sv_medicine.lua", realm = "server"}
```

Harness должен использовать `entry.path`, если entry является table.

Ранее core regression падал из-за отсутствующего `math.Clamp` в Lua 5.1 test environment. Stub должен находиться в общем `environment`, а не только в одном tree test.

Проверка `git diff --check` обязательна перед публикацией.

Lua 5.1 `luac` нельзя использовать как единственную проверку GLua файлов: GLua содержит операторы и API, которых нет в обычном Lua 5.1. Использовать loader/core harness и фактический GMod запуск.

---

## 11. schema.buf

В репозитории есть custom encrypted container:

```text
schema.buf
schema.buf.key  # локальный секрет, не коммитить
 tools/schema_buf.py
```

Формат использует:

- magic `PSALMBUF`;
- metadata header;
- length-prefixed file records;
- zlib compression;
- AES-256-GCM;
- SHA-256 per file.

После замены schema старый `schema.buf` считается устаревшим. Его нужно перепаковать из актуальной папки `gamemode/schema`:

```powershell
python tools/schema_buf.py pack gamemode/schema schema.buf schema.buf.key
```

Потом проверить round trip во временную папку:

```powershell
python tools/schema_buf.py unpack schema.buf C:/Users/ccntw/AppData/Local/Temp/opencode/schema-restore schema.buf.key
```

Сравнить количество файлов и SHA-256 всех исходных/восстановленных файлов.

`schema.buf.key` нельзя добавлять в commit или push.

---

## 12. Обновление документации

Нужно обновить:

- `FRAMEWORK_READINESS.md` — фактический статус после изменений;
- этот `HANDOFF_FOR_NEXT_AI.md` — если меняется архитектура или порядок задач;
- `README.md` и `README.ru.md`, если изменяются installation/configuration/version rules.

В документации нужно указать:

- schema version `0.2A`;
- City 17 / HL2RP test schema;
- предметы и jobs;
- spawnmenu вкладку;
- standalone test results;
- ограничение: live GMod test выполнен или ещё нет;
- правило перехода `0.9A -> 1.0A`.

---

## 13. Порядок оставшихся задач

### Приоритет 1 — восстановить фактическое состояние

1. Прочитать `git status --short`.
2. Проверить все файлы, перечисленные в разделе 5.
3. Убедиться, что нет неожиданных пользовательских изменений.
4. Проверить, что `schema.buf` не соответствует старой schema.

### Приоритет 2 — исправить код

1. Проверить medicine module на runtime errors.
2. Исправить inventory item UseFunction и двойное списание.
3. Проверить spawnmenu include и server net handlers.
4. Проверить tree defaults и `OnRestore`.
5. Сделать все schema consumables рабочими или удалить фиктивные поля.
6. Проверить безопасную выдачу стартовых предметов, если она будет добавлена.

### Приоритет 3 — тестирование

1. Запустить loader regression.
2. Запустить core regression.
3. Запустить `git diff --check`.
4. Перепаковать `schema.buf`.
5. Проверить round trip и SHA-256.
6. По возможности запустить dedicated GMod server с тестовой schema.
7. Проверить client spawnmenu вручную.

### Приоритет 4 — публикация

1. Обновить документацию.
2. Проверить, что секретный `schema.buf.key` не staged.
3. Проверить итоговый diff.
4. Commit message должен отражать релиз `0.2A`.
5. Выполнить push в `origin/main`.
6. В финальном сообщении указать commit hash, тесты и ограничения.

---

## 14. Требования к релизу 0.2A

Релиз можно публиковать только если:

- schema version равна `0.2A`;
- в schema нет старого squad addon, если он больше не используется;
- loader 7/7 проходит;
- core 11/11 проходит;
- spawnmenu код подключён в client realm;
- server spawn handlers проверяют права и ids;
- medicine code не содержит известных обращений к несуществующим полям;
- tree persistence не ломает старые данные;
- schema.buf пересобран из текущей schema;
- key не попал в git;
- документация обновлена;
- commit и push действительно выполнены.

---

## 15. Будущий переход на 1.0A

Версии `0.3A`–`0.9A` должны постепенно закрывать следующие направления:

- полноценный character lifecycle;
- стабильная database persistence;
- inventory economy и item use;
- законченная medicine gameplay loop;
- crafting и survival systems;
- reputation/social systems;
- HL2RP faction rules;
- maps/spawn points;
- client UI polish;
- integration tests;
- migration and rollback tools;
- performance profiling;
- security audit;
- live server playtest.

Когда достигнута `0.9A`, следующий релиз — только `1.0A`.

`1.0A` должен быть отдельным большим переходом:

- законченная базовая игровая петля;
- стабильная schema API;
- migration path с предыдущих версий;
- чистая документация;
- release notes;
- проверенный dedicated server;
- проверенный client UI;
- отсутствие известных критических boot/runtime ошибок;
- понятная процедура установки, backup, restore и rollback.

Не выпускать `0.10A`.

---

## Короткое резюме для нового ИИ

Последняя проверка выполнена 22 декабря 2026 года. City 17 остаётся тестовой schema общего Psalm RP framework. В medicine module исправлено получение hitgroup через проверяемый `Player:LastHitGroup()` fallback и очищается injury state после смерти. `ration` и `water_can` получили реальные `UseFunction`; server inventory сам списывает успешные consumables. Spawnmenu client file добавлен в loader source audit.

Фактические проверки:

- loader regression: 7/7;
- core regression: 11/11;
- `git diff --check` без ошибок;
- `schema.buf` пересобран из 12 schema files;
- unpack round trip завершён для 12 файлов.

Live dedicated GMod server/client smoke test не выполнен. Перед дальнейшим релизом проверь итоговый git diff, secret `schema.buf.key` не добавляй, затем создай и отправь commit релиза `0.2A`.

Пользователь не хочет видеть внутренние записи операций. В финале показывай только сделанные изменения, реальные проверки, commit hash и ограничения.
