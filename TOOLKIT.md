# Инструменты разработки

Краткая карта для новой сессии. Полный формат JSON, параметры кисти и ограничения — [DEVELOPMENT_TOOLKIT.md](docs/DEVELOPMENT_TOOLKIT.md). Сначала использовать существующие инструменты и ассеты; не писать отдельный генератор для каждой локации.

## Реализовано и проверено

Python 3.9+ (stdlib), установленный Godot 4.8; `GODOT_BIN` переопределяет найденный путь. Работать из корня репозитория. Команды `capture` и `showcase review` требуют графического запуска, остальные работают headless; отчёт JSON, успех — `ok:true` и код 0. Ошибка/таймаут не считается успехом.

```sh
./dev assets
./dev assets vehicles
./dev roads res://resources/toolkit/examples/roads.json
./dev asset res://resources/toolkit/examples/building.json res://scenes/generated/my_building.tscn
./dev scatter res://resources/toolkit/examples/scatter.json
./dev traffic res://resources/toolkit/examples/roads.json
./dev plan res://resources/toolkit/examples/residential.json
./dev validate res://resources/toolkit/examples/residential.json
./dev build res://resources/toolkit/examples/residential.json res://scenes/generated/my_block.tscn
./dev validate-scene res://scenes/generated/my_block.tscn
./test --suite toolkit
```

`roads/scatter/traffic/plan` описывают результат, `asset/build` сохраняют сцену; validate проверяет конфигурацию, validate-scene — реальные узлы/коллизии/бюджеты. Для настоящего рендера с окном: `./dev capture res://scenes/generated/my_block.tscn res://.toolkit-cache/my_block.png` (папка кэша должна существовать). Полный набор — `./test`, наблюдение — `./test --watch`.

## Визуальная приёмка Asset Showcase

Сначала запустить программную проверку каталога. Для района дополнительно использовать `validate-scene`, который проверяет пересечения размещений, проезжие части и защищённые маршруты. Затем отдельно запустить захват нужных ассетов.

```sh
./dev showcase check
./dev showcase review --id sedan --id hvac --id papers --id red_corner
./dev showcase review --mode quick --id sedan
./dev showcase accept res://.toolkit-cache/showcase-audit/runs/<run>/manifest.json --id sedan
```

| Режим | Что просматривать |
|---|---|
| `quick` | Обзорные листы новых и изменённых ассетов. |
| `standard` по умолчанию | Обзорные листы и до трёх кадров с перспективой игровой камеры. Дополнительный ракурс из `detail_candidates` открывать выборочно, если на листе видна проблема или нужно ответить на конкретный вопрос. |
| `exhaustive` | Все восемь ракурсов выбранных моделей, включая принятые ранее. Запускать `--mode exhaustive` только по явной просьбе пользователя. |

Захват возвращает JSON с путями. Агент сначала открывает только листы из `sheets`, затем по необходимости кадры из `game_frames`, отдельный ракурс из манифеста или сравнение из `pairs`. В паре предыдущая принятая версия слева, новая справа. Каждый лист сгруппирован по категории. На листе до 12 плиток с ID, обычно 8–12, а малые категории и выборки дают более короткие листы. Максимум 1280×600, плитка 320×200. Основной ракурс для объёмных моделей показывает фасад и бок, для дорог и декалей — поверхность. В записи можно задать `showcase_view` от 0 до 7. Если основной PNG совпадает с принятым, на лист попадает изменившийся ракурс.

Все восемь отдельных PNG (640×400) остаются в `.toolkit-cache/showcase-audit/images/<id>/<hash>/`. Ключ учитывает запись каталога, скрипты сборки, ресурсы модели и фактические текстуры материалов, настройки камеры и рендера. Изменение общей зависимости может обновить ключ нескольких моделей. Сравнение PNG исключает одинаковые изображения даже после обновления ключа. Первую проверку ограничивать нужными ID. Список без фильтра охватывает все размещаемые модели. Для изолированного прогона можно указать `--cache res://.toolkit-cache/<папка>` во всех командах.

Генерация изображений сама по себе оставляет модели в очереди. После просмотра вызвать `accept` с манифестом и ID принятых моделей. Без ID команда принимает весь манифест, поэтому такой вызов подходит только после проверки всех входящих в него моделей. При повторной проверке принятые неизменившиеся кадры пропускаются. Сохранять кэш между сеансами для инкрементального сравнения.

`showcase check` проверяет метаданные всех записей и фактическую геометрию размещаемых моделей. Он сообщает о габаритах, недостающих материалах, неверных трансформациях, коллайдерах и лимитах узлов/мешей/материалов. Шаблоны дороги и материалы проходят проверки параметров. Габариты и зацепление коллайдера проверяются по AABB. Семантическое направление фасада, пересечения отдельных деталей модели и поведение под игровой камерой проверяются точечно. Кадры `game_frames` сняты с игровым FOV и смещением на площадке Showcase. Для проверки композиции в районе использовать `./dev capture` на собранной сцене.

[Интерактивная сцена Showcase](scenes/demo/showcase_viewer.tscn) использует ту же площадку и захват. F6 открывает сцену, стрелки выбирают модель или ракурс, S сохраняет прежний лист с восемью видами. Пакетный аудит хранит эти виды раздельно.

## Библиотека и формат

[assets/*.json](resources/toolkit/assets) автоматически регистрируются по алфавиту. Запись: уникальный `id`, `category`, `kind`, габарит `size:[x,y,z]`, разрешённые `zones`, `collision`, `materials`; у scene/profile — project `path`. Обычная новая модель добавляется PackedScene-регистрацией, без новой recipe в коде.

Категории: buildings, architecture, roads, vehicles, street, industrial, port, vegetation, signage, decals, materials. Есть семь building profiles, три составных жилых здания, склад, восемь моделей статичных авто, архитектурные сцены, существующие рецепты props, материалы и шаблон дороги. Точный список получать `./dev assets`, а не считать документы каталогом идентификаторов.

[Жилой ряд](resources/toolkit/examples/residential_courts.json) · [Сцена F6](scenes/generated/residential_courts.tscn) · [Каталог](resources/toolkit/assets/residential.json). В `lots` задавать `asset` явно. Фасад направлен по +Z, точка привязки в центре участка на земле. Для этих PackedScene размеры и этажность фиксированы. Параметры профиля `width/depth/height/floors` отклоняются, чтобы границы размещения совпадали с моделью. Случайный выбор старого профиля residential сохранён.

| asset | Участок X×Z, м | Особенности |
|---|---|---|
| `terrace_barber` | 24×22 | Парикмахерская, два отступа жилых этажей, выход на террасу |
| `garden_court` | 26×22 | П-образный двор, 3/4/5 этажей, между ограждениями 4,8 м |
| `bridge_flats` | 26×22 | Сдвинутые корпуса, двухэтажная галерея с просветом 5,6 м |

Для повторной сборки выполнить `./dev build res://resources/toolkit/examples/residential_courts.json res://scenes/generated/residential_courts.tscn`. Точка `preview_focus` по умолчанию [0,0,-13]. Для соседних фасадов заменить X на −26 или 27, для крыш сместить Z к −29. Планировщик резервирует весь прямоугольник, включая пустоты. Физические коллайдеры разделены по корпусам. Скамьи, мелкий декор и лестницы визуальные. Сцена без игровой сессии.

Замер 18.12.2026 через Godot 4.8 Forward+ Metal на M4 при 1280×800. На тех же местах для сравнения стояли corner_deli, brown_walkup и red_corner по 21×19 м в четыре этажа. В центральном кадре счётчики RenderingServer изменились с 406 до 518 вызовов отрисовки и с 92 224 до 75 630 примитивов. Оба замера около 16,67 мс за кадр при синхронизации, запас GPU не измерялся. Вся сцена после сборки содержит 174 узла, 47 мешей, 57 материалов и 14 коллайдеров против 338/51/46/6. Перед массовым размещением проверить нагрузку на реальной карте.

[Рабочий пример квартала](resources/toolkit/examples/residential.json): `seed`, `bounds`, `profile`, `roads`, `zones`, `lots`/`placements`, `scatter`, `protected`, `traffic`, `budgets`. Координаты `[x,y,z]`, rect `[x,z,width,depth]`, rotation — градусы по Y, scale — равномерный. Менять копию конфигурации и новый output, прежде чем заменять утверждённый контент.

## Уличный транспорт начала 2000-х

[Каталог](resources/toolkit/assets/fleet.json) · [Пример парковки](resources/toolkit/examples/fleet.json) · [Сцена F6](scenes/generated/fleet.tscn) · [До](docs/references/fleet-before.png) · [После](docs/references/fleet-after.png)

| asset | Визуальный ориентир | Отличительные детали | Треугольники после сборки |
|---|---|---|---:|
| yellow_cab | Ford Crown Victoria | Длинный багажник, плафон и шашечки | 778 |
| utility_suv | Ford Explorer | Высокая крыша, люк, рейлинги и поперечины | 696 |
| work_pickup | Ford F-150 | Короткая кабина, открытая платформа и инструментальный ящик | 722 |
| step_van | Американский развозной фургон | Высокая кабина, ребристая крыша, вентиляция и задняя роллета | 806 |

Оригинальные стилизации без логотипов. В `traffic.parking` указывать зону `parking`, центр на поверхности и поворот вокруг Y в градусах. Нос направлен по −Z. Каталог учитывает зеркала и бамперы, единственный BoxShape3D охватывает корпус. Цвет по умолчанию задаёт запись каталога, переопределение через `options.paint`. Номера моделей 0–3 и их коллайдеры сохранены. [Атлас 512×512](assets/textures/fleet_panels.png) использует проектные car_paint, metal, window и нарисованные детали. Отражения на стёклах запечены.

Повторить сборку и проверку из корня проекта с существующей папкой `.toolkit-cache`.

```sh
./dev build res://resources/toolkit/examples/fleet.json res://scenes/generated/fleet.tscn
./dev validate-scene res://scenes/generated/fleet.tscn
./dev capture res://scenes/generated/fleet.tscn res://.toolkit-cache/after.png
```

Контрольный кадр использует sedan, van, wagon и hatchback на местах cab, courier, utility и contractor соответственно. Фасад, дорога, свет и камера одинаковые. Вся сцена до и после содержит 79 узлов, 20 мешей и 8 коллайдеров. Число материалов снизилось с 41 до 39. На Apple M4, Metal Forward+, после 40 кадров счётчик Godot показал 267 и 237 вызовов отрисовки соответственно. Измерена одна улица без трафика. Частота кадров в полном районе не проверялась.

### Гражданские автомобили

[Каталог](resources/toolkit/assets/core.json) · [Пример](resources/toolkit/examples/civilian_cars.json) · [Сцена F6](scenes/generated/civilian_cars.tscn) · [До](docs/references/fleet-before.png) · [После](docs/references/civilian-after.png)

| model | asset | Отличительные детали | Треугольники |
|---:|---|---|---:|
| 0 | sedan | Низкая крыша, отдельный багажник с хромированной планкой | 658 |
| 1 | hatchback | Короткий свес, люк и спойлер над задним стеклом | 654 |
| 2 | wagon | Длинная крыша с рейлингами, три боковых окна | 684 |
| 3 | van | Глухие грузовые панели, багажник и остеклённые задние двери | 746 |

При сборке через `./dev build res://resources/toolkit/examples/civilian_cars.json res://scenes/generated/civilian_cars.tscn` используются прежние цвета, повороты и точки контрольного кадра. Вся сцена сохранила 79 узлов, 20 мешей и 8 коллайдеров. Материалов стало 37 вместо 41, вызовов отрисовки 231 вместо 267 при той же методике. Это замер одного кадра.

Существующие парковочные зоны рассчитаны по прежним габаритам корпуса. Для свободного места под зеркала и бамперы резервировать 2,19 × 4,43 м для седана, 2,19 × 3,73 м для хетчбэка, 2,19 × 4,63 м для универсала и 2,27 × 4,83 м для фургона. Движущийся седан использует ту же геометрию, собранную в один ArrayMesh без статической физики. При смешивании с BoxMesh грани кузова тоже должны иметь индексы. Регрессия в [тесте каталога](tests/unit/test_toolkit_library.gd) сравнивает число треугольников до и после сборки восьми моделей.

## API по подсистемам

| Файл в scripts/toolkit | Назначение / основные методы |
|---|---|
| [asset_library.gd](scripts/toolkit/asset_library.gd) | `scan/register/list_assets`; копии metadata, проверка регистраций |
| [road_builder.gd](scripts/toolkit/road_builder.gd) | `plan/build`, rect и walking strips; ортогональная сеть |
| [asset_factory.gd](scripts/toolkit/asset_factory.gd) | `check/create`, `freeze/pack`; существующие профили/модули, не новые стили |
| [placement.gd](scripts/toolkit/placement.gd) | `footprint/allowed/scatter`; seed, зоны, пересечения, защищённые проходы |
| [traffic_builder.gd](scripts/toolkit/traffic_builder.gd) | `plan/route_path/astar`; полосы, направления, спавны, парковки, связи |
| [district_tool.gd](scripts/toolkit/district_tool.gd) | `schema/plan/build/manual_from_file`; план не меняет вход |
| [world_validator.gd](scripts/toolkit/world_validator.gd) | `inspect(root)` → ok/errors/warnings/counts; id/координаты/путь узла |
| [scene_export.gd](scripts/toolkit/scene_export.gd) | `restore_manual/save`; native export и проверка разрешённого output |
| [edit_operations.gd](scripts/toolkit/edit_operations.gd) | Общие операции владения/переноса/замены для Editor UndoRedo и тестов |

`create` требует предварительного `check`, полноценная сборка — успешного plan. Старые procedural-модули строятся в `_ready`, поэтому родитель должен быть в SceneTree. Глобальный CityMeshBatch нельзя вызывать в живом редакторном мире.

## Godot Editor и сохранность работы

Плагин World Toolkit включён в [project.godot](project.godot). Панель: путь JSON → Preview; каталог → options → Paint/Brush; Promote to Manual; Delete Manual; Validate current level. Фоновые данные проверяются тем же CLI; первый ассет может задержать UI, timeout процесса 120с. Общие UndoRedo-операции проверены автоматически; удобство мыши вручную ещё не подтверждено.

`Generated` заменяется при сборке, `Manual` сохраняется. **Перед ручной правкой сгенерированного объекта перенести его через Promote в Manual.** Его id исключается из следующей генерации. Произвольные правки внутри Generated не гарантируются. Неизвестные ручные объекты сохраняются, но без metadata placement проверка их размещения ограничена предупреждением.

Кандидат `.toolkit-cache/candidate.tscn` нужно сохранить через Save As в `scenes/`. Кэш, отчёты и локальные архивы не коммитятся и не являются единственным местом хранения ручной работы. Повторный build чужой сцены, например main.tscn, запрещён; неудачная сборка не должна менять прежний файл.

## Частичная реализация и границы

- Дороги — прямые ортогональные участки/обычные соединения; без кривых, произвольных направлений и уровней. Редактирование точек сейчас в JSON, не полноценный визуальный дорожный редактор.
- Brush — горизонтальная поверхность/явная плоскость Y; не рисование по произвольным стенам. Валидация консервативна: footprint, зоны, BoxShape-габариты, высоты, budgets; не точные пересечения любых полигонов.
- Шесть профилей районов используют имеющуюся библиотеку; Chinatown/business ещё без отдельного специфичного арта.
- Транспортный граф экспортируется, но не создаёт новый ИИ движения и не заменяет игровую навигацию DistrictLayout.
- `batch:false` сохраняет отдельные меши для тонкой правки; обычный batch сохраняет корни, группы, коллизии и MultiMesh. Число мешей не равно FPS.

**Запланировано / требует решения:** подключение экспортированного квартала к игровой сессии, расширенные дорожные инструменты, новая районная библиотека и UX-приоритеты — отдельные задачи. Порядок — [ROADMAP.md](ROADMAP.md).

## Уличное окружение

Открыть [квартал](scenes/generated/streetscape.tscn) через F6. Для изменений править [пример](resources/toolkit/examples/streetscape.json), затем пересобрать. [Каталог](resources/toolkit/assets/streetscape.json) содержит 17 элементов дороги и покрытий, 8 вариантов растительности, 10 фасадов и 17 объектов улицы и двора.

```sh
./dev build res://resources/toolkit/examples/streetscape.json res://scenes/generated/streetscape.tscn
./dev validate-scene res://scenes/generated/streetscape.tscn
```

[Asset Showcase](scenes/demo/asset_showcase.tscn) запускается через F6. Вверх и вниз выбирают модель, влево и вправо поворачивают камеру, S сохраняет восемь видов в `.toolkit-cache/showcase/<id>.png`. Параметры инспектора — `category` и `initial_asset`. Сняты все 52 листа, визуальная проверка выборочная. Примеры — [дерево](docs/references/streetscape/tree_guard.jpg) и [прачечная](docs/references/streetscape/laundry.jpg).

### Сравнение 19.12.2026

Сравнивались исходный residential и streetscape, включая разницу в наполнении. Godot 4.8, 1280×800, CityEnvironment, FOV 49°, far 250. Смещение от цели (0,26,18) соответствует игровой камере. Для деталей использованы (−6,5,4) и (−10,3,3). В каждой паре настройки идентичны. Замеры видимого прохода Viewport после 40 кадров прогрева, среднее время следующих 40 кадров.

| Ракурс и цель XYZ | До | После | Вызовы отрисовки | Примитивы | мс |
|---|---|---|---:|---:|---:|
| Улица (0,0,−23) | [до](docs/references/streetscape/before-street.jpg) | [после](docs/references/streetscape/after-street.jpg) | 122 → 217 | 13 582 → 17 236 | 16,70 → 16,68 |
| Перекрёсток (0,0,−6) | [до](docs/references/streetscape/before-junction.jpg) | [после](docs/references/streetscape/after-junction.jpg) | 119 → 244 | 13 752 → 17 674 | 16,67 → 16,68 |
| Двор (−31,0,−25) | [до](docs/references/streetscape/before-yard.jpg) | [после](docs/references/streetscape/after-yard.jpg) | 77 → 229 | 7 886 → 18 230 | 16,67 → 16,67 |
| Подход (−1,0,−13) | [до](docs/references/streetscape/before-approach.jpg) | [после](docs/references/streetscape/after-approach.jpg) | 128 → 254 | 14 292 → 18 252 | замер до прерван |
| Угол (8,0,−11) | [до](docs/references/streetscape/before-detail.jpg) | [после](docs/references/streetscape/after-detail.jpg) | 57 → 93 | 7 424 → 7 144 | 16,69 → 16,66 |
| Витрина (12,1.4,−25) | [до](docs/references/streetscape/before-shop.jpg) | [после](docs/references/streetscape/after-shop.jpg) | 75 → 93 | 8 542 → 7 352 | 16,68 → 16,67 |

Размещений 12 → 61, узлов 425 → 728, мешей 83 → 236, экземпляров MultiMesh 276 → 406, материалов 72 → 166, коллайдеров 9 → 35. Синхронизация кадров ограничивает интерпретацию времени. [Дальнейшая проверка](docs/backlog/STREET-ENV.md).
