# EFF-04 · Добавить целевую выборку Ambient и дорожных зависимостей

P1 · M · Blocked · Зависимости — [EFF-03](EFF-03.md).

[Общие правила Epic](EPIC.md) · [Очередь](../INDEX.md#ai-development-efficiency) · Исследование TST-01.

**Результат.** Типовые изменения Ambient получают меньший доказуемо достаточный набор.

**Компоненты.** [Раннер](../../../tools/run_tests.py), [регрессии раннера](../../../tools/test_run_tests.py), [потребители Ambient](../../../scripts/ambient), [сессия](../../../tests/integration/test_session_contracts.gd), [лаб карты](../../../tests/integration/test_port_map_lab.gd).

**Границы.** Развести правила для маршрутов и транспорта, профиля населения и его интеграции с World. Проверить связи `district.json`, дорожного графа Toolkit и лабораторных сцен с Ambient. Сохранить driving, visual и Toolkit, где они уже нужны. Ограничить правила проверенными путями.

**Приёмка.** Явная матрица связывает `route_step.gd`, `port_population.gd`, `district.json`, `road_builder.gd` и `population_session_lab.tscn` с существующими GUT и smoke-проверками. Для связей с World так же включены контрактные тесты сессии. Для неразобранных общих файлов действует полный fallback.

**Проверки.** Регрессии по каждому пути и смешанной выборке в `tools/test_run_tests.py`. `./test --changed scripts/ambient/route_step.gd scripts/ambient/port_population.gd`, `./test --changed resources/maps/port/district.json scripts/toolkit/road_builder.gd`, затем `./test`.

**Измерение.** Сравнить GUT-файлы, smoke-сценарии, число запусков Godot и длительность на том же состоянии импорта. На известной регрессии из истории целевой и полный прогоны должны обнаружить один и тот же дефект.
