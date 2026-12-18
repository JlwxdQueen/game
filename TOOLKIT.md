# Инструменты разработки

Краткая карта для новой сессии. Полный формат JSON, параметры кисти и ограничения — [DEVELOPMENT_TOOLKIT.md](docs/DEVELOPMENT_TOOLKIT.md). Сначала использовать существующие инструменты и ассеты; не писать отдельный генератор для каждой локации.

## Реализовано и проверено

Python 3.9+ (stdlib), установленный Godot 4.8; `GODOT_BIN` переопределяет найденный путь. Работать из корня репозитория. Все команды, кроме capture, headless; отчёт JSON, успех — `ok:true` и код 0. Ошибка/таймаут не считается успехом.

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

## Библиотека и формат

[assets/*.json](resources/toolkit/assets) автоматически регистрируются по алфавиту. Запись: уникальный `id`, `category`, `kind`, габарит `size:[x,y,z]`, разрешённые `zones`, `collision`, `materials`; у scene/profile — project `path`. Обычная новая модель добавляется PackedScene-регистрацией, без новой recipe в коде.

Категории: buildings, architecture, roads, vehicles, street, industrial, port, vegetation, signage, decals, materials. Растительность пока без ассетов. Есть семь building profiles, три составных жилых здания, склад, восемь моделей статичных авто, архитектурные сцены, существующие рецепты props, материалы и шаблон дороги. Точный список получать `./dev assets`, а не считать документы каталогом идентификаторов.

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
| work_pickup | Ford F-150 | Короткая кабина, открытая платформа и инструментальный ящик | 654 |
| step_van | Американский развозной фургон | Высокая кабина, ребристая крыша, вентиляция и задняя роллета | 738 |

Оригинальные стилизации без логотипов. В `traffic.parking` указывать зону `parking`, центр на поверхности и поворот вокруг Y в градусах. Нос направлен по −Z. Каталог учитывает зеркала и бамперы, единственный BoxShape3D охватывает корпус. Цвет по умолчанию задаёт запись каталога, переопределение через `options.paint`. Модели 0–3 сохранены. [Атлас 512×512](assets/textures/fleet_panels.png) использует проектные car_paint, metal, window и нарисованные детали. Отражения на стёклах запечены.

Повторить сборку и проверку из корня проекта с существующей папкой `.toolkit-cache`.

```sh
./dev build res://resources/toolkit/examples/fleet.json res://scenes/generated/fleet.tscn
./dev validate-scene res://scenes/generated/fleet.tscn
./dev capture res://scenes/generated/fleet.tscn res://.toolkit-cache/after.png
```

Контрольный кадр использует sedan, van, wagon и hatchback на местах cab, courier, utility и contractor соответственно. Фасад, дорога, свет и камера одинаковые. Вся сцена до и после содержит 79 узлов, 20 мешей и 8 коллайдеров. Число материалов снизилось с 41 до 39. На Apple M4, Metal Forward+, после 40 кадров счётчик Godot показал 267 и 237 вызовов отрисовки соответственно. Измерена одна улица без трафика. Частота кадров в полном районе не проверялась.

## Обстановка тротуара

[Каталог](resources/toolkit/assets/curb.json) · [Расстановка](resources/toolkit/examples/curb.json) · [Сцена F6](scenes/generated/curb.tscn) · [До, fleet](docs/references/fleet-after.png) · [После](docs/references/curb-after.png)

| Категория | ID | Применение |
|---|---|---|
| street | `twin_lantern` | Два плафона вдоль X, без источников света. Учитывать ширину 2,73 м. |
| street | `plug_hydrant`, `collection_box` | Гидрант у бордюра и почтовый ящик с округлой крышкой |
| street | `dispatch_box`, `herald_box` | Газетные автоматы на стойке и на тумбе, парой у магазина |
| street | `litter_basket` | Открытая корзина с бумагой |
| signage | `no_parking`, `speed_30` | Знаки у дороги, без влияния на движение |

Якорь в центре основания, лицевая сторона +Z. На стандартном тротуаре использовать `sidewalk` с Y=0,14 м. Центральные 1,2 м оставлять пешеходам. В примере заданы `placements` и отключён случайный разброс. Каталог доступен для других районов, автоматический состав профилей сохранён.

Оригинальные OBJ, по одной поверхности и одному BoxShape3D на модель, 72–354 треугольника. У фонаря и знаков коллизия только на стойке. Общий [атлас 512×512](assets/textures/curb.png) с mipmaps использует фактуры metal и car_paint проекта, собственные таблички и вымышленные газеты. Мелкий текст с игровой камеры служит фактурой. [Загрузчик](scripts/presentation/curb_model.gd) получает ресурсы при создании экземпляра, чтобы сканирование каталога до первого импорта OBJ не вызывало ошибок. В экспорте остаются прямые ссылки на меш и материал.

```sh
./dev build res://resources/toolkit/examples/curb.json res://scenes/generated/curb.tscn
./dev validate-scene res://scenes/generated/curb.tscn
./dev capture res://scenes/generated/curb.tscn res://.toolkit-cache/curb.png
```

Проверено 18.12.2026. Сборка, валидация и захват без предупреждений. В том же ракурсе у парикмахерской добавлено 12 предметов. Узлы 79 → 127, меши 20 → 32, коллайдеры 8 → 20, материалы 39 → 40. На Apple M4 в Metal Forward+ при 1280×800 после 40 кадров вызовы отрисовки выросли с 237 до 271, примитивы с 24 488 до 32 750. Замер одной улицы без игровой сессии. Производительность всего района и проход персонажа вручную не проверялись.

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
