# Plemya: где что лежит

Главное правило одно: **`simulation/` решает, что происходит, `presentation/` показывает, `models/` хранит модели из Blender.** Симуляция про картинки не знает, картинка решения не принимает.

## Хочу изменить — открываю файл

### Человек (`simulation/people/`)

| Что менять | Файл |
|---|---|
| Человек и ход одного тика | `human.gd` |
| Сохранение человека | `human_save.gd` |
| Тело: голод, жажда, тепло, смерть | `body.gd`, `feelings.gd` (страх, стресс) |
| Что человек видит и помнит о мире | `agent_view.gd`, `components/human_memory.gd`, `components/stores_memory.gd` (склад, хижина, свой силок) |
| Что несёт / во что одет и с чем в руке / что умеет / что знает | `components/inventory.gd`, `gear.gd`, `skills.gd`, `knowledge.gd` |
| Просьбы, долг, поступки и отношения | `actions/share.gd`, `components/relationships.gd` |
| Взять из кучи (своей или чужой) | `actions/stash.gd`, кучи — `world/world_state.gd` |
| Выбор и исполнение дела | `choice.gd`, `candidate_builder.gd`, `action_start.gd`, `action_work.gd`, `actions.gd` |

### Дела, цели, планы

| Что менять | Файл |
|---|---|
| Список дел (что нужно и что даёт) | `simulation/actions_data.gd` |
| Одно дело: когда предлагается и что делает | `simulation/actions/<имя>.gd`, список в `registry.gd` |
| Цели | `simulation/goals/goals_data.gd`, факты — `goal_provider.gd` |
| Привычные способы (HTN) | `simulation/plans/methods_data.gd` |
| Поиск нового способа (GOAP), ход плана | `simulation/plans/goap.gd`, `planner.gd`, `monitor.gd` |
| Способы по ступеням и свойства вещей (заготовка) | `simulation/knowledge_data.gd` |
| Ночной сон | `actions/sleep.gd` |
| Отдых, когда дел нет | `actions/sit.gd` |
| Числа баланса (в том числе плохая зима и начальные навыки) | `simulation/balance.gd` |

### Мир

| Что менять | Файл |
|---|---|
| Запасы: склады в хижинах, силки, костры, ягоды | `simulation/world/world_state.gd` |
| Карта, река, лес, дорога | `simulation/world/land.gd` и папка `land/` |
| Календарь, погода, плохие зимы | `simulation/world/world_time.gd`, `environment.gd` |
| Карта водопоев (как звери идут к воде) | `simulation/world/land/water_field.gd` |
| Звери | `simulation/animals/` |
| Один тик мира | `simulation/simulation.gd` |
| Проверка файла сохранения | `simulation/save_check.gd` |
| Журнал событий | `simulation/history/` |

### Экран, запуск, проверки

| Что менять | Файл |
|---|---|
| Точка входа: время и склейка | `main.gd` |
| Фигурки людей и зверей | `presentation/actors_view.gd`, `human_view.gd`, `animals/animal_view.gd` |
| Панель человека и кнопки | `presentation/ui/` |
| Что отвечает панель «Почему?» | `presentation/ui/why_text.gd` |
| Земля, растения, свет, камера | `presentation/world/`, `camera_control.gd`, `pixel_view.gd` |
| Файл сохранения на диске | `presentation/game_save.gd` |
| Все тесты | `tools/run_all_tests.gd`, сами тесты в `tests/` |
| Замер без окна: как живётся / скорость | `tools/measure.gd`, `tools/speed.gd` |

## Как проходит один тик

1. `Simulation.step()`: время, смена сезона, раз в день отрастание и порча.
2. Очередь людей на этот тик — по жребию из `rng` (`_update_people`).
3. Все по очереди `think()`: тело и чувства → что в хижине, если рядом → цель → план → кто свободен, выбирает дело. Общий мир только читается.
4. Все по той же очереди `act()`: идут и делают дело. Здесь мир меняется.
5. `ActionRecorder` пишет в журнал, затем звери и костры.

## Как устроена карта

`land.gd` сам ничего не считает — он собирает карту из шести файлов папки `land/`:

```text
Land
├─ Terrain        река и высоты
├─ Forest         лес и берег (что где растёт)
├─ MapGrid        клетки: вода, "нельзя ступить", откуда пользоваться предметом
└─ MapPathfinder  дорога по клеткам
```

Предметы с карты (`world.tscn`, узел Things) Land получает списком и раздаёт:
свойства из `thing_properties.gd`, места вокруг — в `map_grid.gd`, через лес они
не растут (`forest.gd` спрашивает `is_taken`).

## Потом: C++ и скорость (чтобы не было больно)

- `simulation/` уже не знает про картинку (это стережёт тест в `tests/tests.gd`), поэтому ядро потом можно переписать на C++ куском, не трогая `presentation/`.
- Первыми на C++ просятся горячие места: `pathfinder.gd` вместе с `map_grid.gd` (поиск по клеткам) и выбор дела в `simulation/people/choice.gd`. Они специально лежат отдельно и работают простыми числами и массивами — интерфейс при переносе не расползётся.
- Дорогое не делается каждый тик: поиск дороги запускается только когда человек выбирает дело, и останавливается на ближайшем месте.
- Правило для следующих правок: дело выросло — новый файл по делу или новый раздел с заголовком, а не дописывание в случайное место.

## Порядок чтения кода новичку

1. `GAME_RULES.md` — что за игра и по каким правилам.
2. `main.gd` — дверь в игру.
3. `simulation/simulation.gd` — один тик мира.
4. `simulation/people/human.gd` — голова человека, рядом `body.gd`, `choice.gd`, `actions.gd`, затем `goals/` и `plans/`.
5. `simulation/world/land.gd`, затем папка `land/` сверху вниз по таблице выше.
6. `presentation/` — только после этого: как всё показывается.
