# Архитектура проекта

Техническое описание **текущего кода**. Начало сессии — [PROJECT_STATE.md](PROJECT_STATE.md); поведение — [GAMEPLAY_SYSTEMS.md](GAMEPLAY_SYSTEMS.md); команды — [TESTING.md](TESTING.md) и [TOOLKIT.md](TOOLKIT.md).

## Сборка и ответственность

Godot 4.8 / GDScript / Forward+, без Autoload и глобального EventBus. [main.tscn](scenes/main.tscn) содержит корень [World](scripts/world.gd), который в `_ready()` программно создаёт окружение, акторов, контроллеры и UI. Простое чтение `.tscn` не показывает всю игровую иерархию.

```mermaid
flowchart TD
  World[World: композиция и фасад сессии] --> Actors[Player / Car / Pistol / Enemy / Target]
  World --> Domains[Missions / Economy / Territories / Logistics / Police]
  World --> UI[Management / TerritoryMap / LogisticsUI / Minimap / HUD]
  World --> Presentation[CityEnvironment / PrimitiveFactory]
  World --> City[DistrictLayout / DistrictBuilder / модули]
  Economy --> Rules[EconomyRules: чистый расчёт]
  Demo[Art demo без сессии] --> Presentation
  Demo --> City
```

Domains пока читают и меняют друг друга через `world`; стрелки не означают полной независимости.

| Область | Ответственность / точки входа |
|---|---|
| [World](scripts/world.gd) | Композиция, обработка ввода, камера/HUD/эффекты, пауза окон, переходы ходов, checkpoint. UI использует его публичные методы/поля |
| [Player](scripts/player.gd), [Car](scripts/car.gd), [Pistol](scripts/pistol.gd), [Enemy](scripts/enemy.gd) | Движение/физика, здоровье, прицел и стрельба. Enemy хранит последнюю увиденную позицию; локальный путь делегирует [EnemyNavigation](scripts/core/enemy_navigation.gd). Player делегирует визуальное поддерево [CharacterView](scripts/presentation/character_view.gd); тело, здоровье и пистолет остаются у Player. Другие визуальные модели ещё частично строятся самими акторами |
| [Missions](scripts/missions.gd) | `start`, `interact`, `finish`, `abandon`; доставка/захват/защита, груз, маркеры и результаты |
| [Economy](scripts/economy.gd) | `upgrade`, `begin_operations`, `forecast`, `settle`, `next_turn`; фазы, деньги, история. Расчёт делегирует [EconomyRules](scripts/core/economy_rules.gd) |
| [Territories](scripts/territories.gd) | `can_capture`, `plan_capture`, `claim`, `lose`, `racket_income`; владельцы, соседство, флаги |
| [Logistics](scripts/logistics.gd) | `choose_route`, `adjust_guard`, `hire`, `reopen_business`, `prepare_turn`, `resolve_defense`; охрана, события, потери, представление маршрута |
| [Police](scripts/police.gd) | `start_chase`, `report_shot`, `active`, `clear_chase`; отдельный патруль CharacterBody3D, сетка AStarGrid2D по DistrictLayout и obstacles |
| [InputBindings](scripts/core/input_bindings.gd) | Идемпотентная настройка физических клавиш. Непустую пользовательскую привязку огня не заменяет, пустую чинит |
| [CityEnvironment](scripts/presentation/city_environment.gd), [PrimitiveFactory](scripts/presentation/primitive_factory.gd) | Общие утверждённые свет/материалы/примитивы. `solid=true` создаёт StaticBody3D/BoxShape; препятствия, кроме Ground, входят в `police_obstacle` |
| [DistrictLayout](scripts/district_layout.gd), [DistrictBuilder](scripts/district_builder.gd) | Общие игровые координаты и прежняя сборка основной карты. BuildingProfile/StreetArchitecture/ReferenceStreet/StreetSurfaces собирают оформление; CityMeshBatch объединяет статику |

## Стабильные интерфейсы

- World сохраняет `configure_inputs()`, `build_environment()`, `block(title,size,at,color,solid=true)` как совместимые делегаты; UI-фасад `begin_turn/end_turn/next_turn`, `start_capture/start_defense/start_chase`, действия менеджмента и охраны не обходить прямыми записями без изучения потребителей.
- `EconomyRules.forecast(data)` принимает явный Dictionary, не обращается к узлам и не меняет вход. `Economy.forecast()` сохраняет формат/семантику кэша RESULTS. Состав расчёта — в функции и [unit-тестах](tests/unit/test_economy_rules.gd).
- Сигналы: Player `died`; Pistol `shot_committed()` до нанесения урона (World запоминает, был ли выстрел вне миссии), затем `fired(origin,endpoint,hit_target)` для эффектов и реакции полиции, `feedback(message)`; Enemy `fired(origin,endpoint,hit_player)` и `defeated`; Missions `started` и `finished(message)`; Police `escaped`/`arrested`. World связывает их с checkpoint, UI и эффектами.
- Контроллеры имеют `snapshot()/restore(data)`. В World публичные операции называются **`capture_checkpoint()/restore_checkpoint(data)`**, а не общий `snapshot()`.
- Checkpoint — неверсионированный Dictionary в памяти. Содержит трансформы/состояние акторов, driving, missions/economy/territories/logistics/police, видимость врага, мишень, здоровье и патроны. Ключи и глубокие копии закреплены [session contracts](tests/integration/test_session_contracts.gd). Это не формат сохранения на диск.
- Enemy snapshot дополнен `last_seen`/`has_last_seen`: прежние ключи сохранены, restore старых данных без новых полей допустим (нет памяти цели). Путь не сериализуется и после restore строится по текущим коллайдерам. EnemyNavigation использует ограниченную AStarGrid2D с capsule-проверками физики, не зависит от DistrictLayout/toolkit и не обновляет цель по скрытому игроку. При застревании или отсутствии пути повторяет построение не чаще раза в 0.75с; завершённый путь не перезапускает. Подключение старта рядом с препятствием проверяет через capsule cast_motion, не открывая занятые ячейки. `direction(actor, goal, target, delta=1.0/60.0)` сохраняет прежний вызов с тремя аргументами; Enemy передаёт физический delta. Таймер/путь сбрасываются через clear/reset/restore и не входят в snapshot.
- Порядок восстановления существенен: акторы/патроны → противник/мишень → territories → logistics → missions → economy → police → представление/пауза. Не менять его отдельно от тестов принятого провала и однократных выплат.

## Toolkit — отдельный контентный pipeline

`resources/toolkit/{assets,districts,examples}` JSON → `scripts/toolkit` schema/plan → сборка из существующих модулей → validation → обычный `.tscn`. `./dev` и [EditorPlugin](addons/world_toolkit/plugin.gd) используют один backend через Python wrapper; генерация выполняется в отдельном Godot-процессе.

`Generated` заменяемый, `Manual` сохраняется. Procedural `_ready` скрипты/instance-ссылки снимаются только с запечённого Generated, иначе при загрузке появляются дубликаты. Manual не очищается от скриптов. Перед записью проверяется результат, чужие сцены не перезаписываются. Native export запускается без плагина. API/ограничения — [TOOLKIT.md](TOOLKIT.md).

[StreetRoutes.build(DistrictLayout.ROADS)](scripts/ambient/street_routes.gd) переводит прямоугольники XZ в оси с двумя полосами и вызывает RoadBuilder.plan и TrafficBuilder.plan без сборки сцены. ID зависят от геометрии с точностью ключей Toolkit (0,001 м). Сортируются только оси до планирования. Порядок узлов полосы задаёт направление движения. В результате `{graph, errors}` возможен частичный граф при ошибках, поэтому сначала проверять `errors`. Готовить один раз при загрузке данных, поскольку RoadBuilder сканирует каталог.

[Тесты порта](tests/unit/test_ambient_roads.gd) проверяют 18 полос и 20 перекрёстков. Высота узлов 0,2 м служебная. Сам граф не проверяет габариты. World вызывает адаптер только при ненулевых лимитах населения. Миссии, мини-карта и полиция продолжают использовать DistrictLayout.

### Один прохожий (NPC-02)

[WalkRoutes.build](scripts/ambient/walk_routes.gd) принимает дороги, границы и воду в XZ. По обе стороны улицы на расстоянии 1,5 м от края полотна остаются прямые участки от 2 м с запасом на бордюр и радиус прохожего. После сборки на физическом тике [WalkClearance.free_paths](scripts/ambient/walk_clearance.gd) проверяет их капсулой радиусом 0,45 м и высотой 1,85 м. Занятые интервалы делятся до 0,5 м, смежные свободные части объединяются. Мелкий декор без коллизий требует осмотра.

[RouteStep.new(path, speed, return_trip)](scripts/ambient/route_step.gd) хранит положение и касательную. Для открытого пути по умолчанию останавливается в конце, при `return_trip=true` возвращается. Для `loop` замыкает путь. Вызов `advance(delta, limit, clearance.clear_segment.bind(space))` проверяет каждую часть шага и возвращает пройденные метры. Их получает [WalkerView.pose](scripts/ambient/walker_view.gd) для чередования ног. Ввод, коллайдеры и собственный цикл обновления у вида отсутствуют. Одиночный проход проверяет [тест порта](tests/unit/test_ambient_walk.gd).

### Один гражданский седан (NPC-03)

[CarRoutes.build(graph, ids)](scripts/ambient/car_routes.gd) принимает последовательность ID узлов StreetRoutes в порядке движения. Для двухполосных улиц порта шириной 14 м формирует открытый путь на высоте покрытия 0,06 м. Начало и конец отстоят от ближайшей границы перекрёстка или конца дороги на 3 м. Неверная цепочка возвращает пустой словарь. Поворот состоит из 32 отрезков четверти окружности радиусом 3,5 или 10,5 м. Для прямого проезда и поворота `junctions` содержит ключ `junction` и расстояния `enter` и `exit` по траектории центра машины. Для проверки места за перекрёстком добавлены точка выезда `exit_point` и единичный вектор `outgoing`.

[CarClearance.accepts](scripts/ambient/car_clearance.gd) после сборки проверяет весь путь на физическом тике. Габарит 2,19 × 1,55 × 4,43 м включает зеркала и бамперы. Запас 0,15 м с каждой стороны в XZ покрывает смену ориентации между отрезками. Проверяется покрытие дорожными прямоугольниками и свободное место через intersect_shape и cast_motion. При движении RouteStep повторяет `clear_segment` перед каждой частью шага. [SedanView](scripts/ambient/sedan_view.gd) ориентирует нос (−Z) по касательной и использует [общую геометрию парковочных машин](scripts/presentation/vehicle_visual.gd). Группы и коллайдеры остаются у статики. Сценарий запускается в [тесте](tests/unit/test_ambient_car.gd), без очередей и подключения World.

### Разъезд седанов (NPC-04)

[Транспорт на перекрёстке](scripts/ambient/junction_traffic.gd) хранит очередь и резервирования локально. На физическом тике `advance(cars, delta, clearance.clear_segment.bind(space))` получает полный список машин с полями `id` (уникальное неотрицательное целое), `path` (CarRoutes) и `step` (RouteStep). Машины стартуют вне перекрёстка. Сначала `plan` вычисляет все пределы по исходным позициям, затем применяются шаги. Для общего участка полосы учитываются длина с запасом и настраиваемый зазор (по умолчанию 1 м).

На стоп-линии приоритет задаёт тик прибытия, затем меньший ID. Кандидат с занятым выездом сохраняет очередь и пропускает тех, кто может проехать. Проверяются машины без коллайдеров и физические препятствия. Один ключ перекрёстка объединяет повороты и прямые проезды. Разрешение действует до выхода задней грани габарита или удаления машины из списка, без таймаута. Освобождение учитывается при следующем расчёте. Даже большой шаг ограничен одной зоной. `reset()` очищает очередь и владельцев. [Тесты разъезда](tests/unit/test_ambient_junction.gd) используют открытые маршруты порта, без подключения World.

### Совместное население (NPC-05)

[AmbientPopulation](scripts/ambient/ambient_population.gd) — локальный Node3D в мировых координатах. [Тестовая сцена](scenes/tests/population_lab.tscn) использует `PortPopulation.attach` и `set_enabled(true)`. [Профиль порта](scripts/ambient/port_population.gd) выбирает два обхода по направленным рёбрам и два непересекающихся отрезка тротуара. `CarRoutes.circuit` соединяет половины общей стартовой полосы вдали от перекрёстка и пересчитывает расстояния до зон. На стыке кругов учитывается первая стоп-линия следующего круга.

- `routes` содержит массивы `car`, `walk`, `roads` и диагностику `errors`. Профиль задаёт лимиты, скорости, интервал попыток, время ожидания, зазор, радиус защиты и локальный seed. Габариты фиксированы существующими проверками седана и пешехода.
- `context` передаёт камеру, массив точек `protected` и при наличии тела `player`, `car`, `enemy`, `patrol`. Первый физический тик проверяет статику без этих тел. Старт и движение учитывают их коллайдеры. За одну попытку проверяется один путь каждого типа. Участок тротуара или контур занимает один агент. Появление и снятие после долгой блокировки возможны только за кадром с запасом на габариты.
- `set_enabled(false)` останавливает шаги и таймеры. `reset()` скрывает виды до удаления, сбрасывает очередь, пути, ID и генератор. Повторное заселение начинается на разрешённом тике. Нулевые лимиты отключают симуляцию. [Проверки](tests/unit/test_ambient_population.gd) выполняются без World. У фоновых видов нет физических тел.

### Население в World (NPC-06)

[World](scripts/world.gd) получает `population_profile` до `_ready`. [Сессионная лаборатория](scenes/tests/population_session_lab.tscn) задаёт профиль в `Fixture._enter_tree`. Обычный запуск оставляет пустой словарь. Общий `PortPopulation.attach` создаёт одного локального владельца после сборки сцены и до первого `refresh_simulation`. При двух нулевых лимитах граф и пути не строятся. При выборе старта `protected_now` дополнительно возвращает текущие места выхода из машины, мишень, груз и активную цель.

`set_simulation_enabled` передаёт населению тот же флаг, что и остальным контроллерам, включая остановку при смерти и задержании. Окна сохраняют очередь и виды. `capture_checkpoint` не меняет население. `restore_checkpoint` после восстановления полиции и `next_turn` при сбросе арены очищают его до повторного включения физики. У checkpoint по-прежнему 15 ключей. [Интеграционные тесты](tests/integration/test_session_contracts.gd) проверяют повторное заселение и сохранность принятых исходов.

## Сцены и ресурсы

- `scenes/main.tscn` — полный игровой прототип; `scenes/demo/city_block.tscn` — тот же художественный эталон без сессии.
- `scenes/tests/{pistol,combat,driving}_lab.tscn` — отдельные реальные акторы; остальные labs — основная сессия с подготовленным состоянием. Подробности в [TESTING.md](TESTING.md).
- `scenes/generated/toolkit_block.tscn` — пример native export без игровых контроллеров.
- `resources/buildings/*.tres`, `scenes/props/*.tscn`, CityMaterials/атласы — переиспользуемые утверждённые ресурсы; визуальные ограничения — [ART_DIRECTION.md](ART_DIRECTION.md).

## Известные риски и безопасный следующий рефакторинг

1. World всё ещё объединяет координацию, UI, камеру и эффекты. Возможна постепенная изоляция HUD/эффектов через узкие интерфейсы; не переписывать весь фасад.
2. Economy/Logistics/Missions/Territories связаны прямыми ссылками; `get_parent()` и порядок `_ready` важны. Вводить зависимости по одной, сохраняя загрузку сцен и cycle/session tests.
3. Генераторы, batching и навигация используют глобальные группы SceneTree (`map_building`, `street_decoration_root`, `police_obstacle`, `camera_obstacle`). Одновременные миры в одном дереве не поддержаны; toolkit batching безопасен только в изолированном процессе до восстановления Manual.
4. Snapshot не версионирован; будущие дисковые сохранения потребуют отдельного решения и миграций, не переименования ключей ради чистоты.
5. Визуальные модели не везде отделены от акторов/логики. Разделять только затронутую систему с доказательством сохранения физики, групп, сигналов и поведения.

Аудит не выявил необходимости полной замены проекта. Исторический результат страховки — [architecture-verification.json](docs/architecture-verification.json); toolkit — [toolkit-verification.json](docs/toolkit-verification.json). Они не подтверждают будущие изменения. Локальный Git уже создан; актуальное состояние смотреть `git status`, а не старые отчёты.
