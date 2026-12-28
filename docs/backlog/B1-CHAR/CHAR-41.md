# CHAR-41 · Рабочий базовый профиль камеры

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#режимы-и-пространственный-ввод) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-41",
  "status": "Done",
  "role": "camera",
  "depends_on": ["CHAR-40"],
  "paths": {
    "primary": ["scripts/presentation", "scripts/player.gd", "scripts/world.gd", "scripts/testing/character_lab.gd", "scripts/core/input_bindings.gd", "tests/unit", "tests/integration"],
    "related": ["resources/camera", "scripts/testing/district_playground.gd", "docs/backlog/B1-CHAR"],
    "protected": ["scripts/car.gd", "scripts/pistol.gd", "scripts/missions.gd", "scripts/police.gd", "ART_DIRECTION.md", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#adaptive-camera--driving-camera", "docs/backlog/B1-CHAR/CHAR-40.md"],
  "verification": {
    "suites": ["input", "pistol", "combat", "driving", "missions", "visual", "ambient_session"],
    "references": ["TESTING.md#одна-команда", "docs/backlog/B1-CHAR/CHAR-38.md"]
  }
}
```

**Результат.** По ручной приёмке CHAR-40 оставить стандартный центрированный пеший ракурс без вращения или упреждения. Прежняя автомобильная камера с максимальным обзором — default (Hybrid, 0,8 с / 8 м / 3 м). Плавные переходы, сохранены projection/offset/fade, прицел, WASD, Car и боевые контракты. Не развивать экспериментальные режимы.

**Приёмка.** Пешком yaw/lead равны нулю вне перехода, мышь/Shift не меняют кадр; удалены F/[ / ], пешие настройки и лишний расчёт aim lead. E не вызывает мгновенного скачка, остаточные yaw/lead плавно возвращаются к нулю, в том числе во время движения/огня. Pause/restore, фасады, прицел и выстрел, вход/выход, driving replay и новый default проходят регрессии. Working baseline утверждается владельцем в CHAR-38, финальная настройка O21 — Urban Combat Sandbox, не блокирует B1-CHAR.

**Проверки.** Целевой набор из метаданных, полный `./test --summary` (план по изменённым файлам — full fallback). 30/60/120 Гц: центр, переходы, caps, нулевой dt, неизменность driving. Реальные интеграции World/Character Lab: старт, ходьба/бег, курсор/выстрел, удалённые клавиши, K, fade, reset/restore.

**Вручную.** `./dev playtest district`, ничего не переключать, [маршрут CHAR-38](CHAR-38.md#ккам-маршрут-для-владельца). Приёмку базового профиля фиксирует владелец.

## Реализовано и проверено

- Сохранён CameraFollow; пеший кадр только центрируется, остаточные автомобильные yaw/lead затухают при выходе. Удалены ручные actions, пешние поля и курсорный расчёт для камеры. Штатный луч Player, физика Car и код `advance_drive`/его фильтров неизменны.
- Default в World/Character Lab: Hybrid, lead on, 0,8 с / 8 м / 3 м задним ходом, прежний follow/yaw/lead smoothing. K оставляет автомобильные настройки, не пешие эксперименты.
- Первый целевой прогон выявил устаревшие условия двух unit-тестов (reset теперь явно различает пешком/за рулём и точное завершение 180°-возврата требует до 12 с тестового времени) и запрет на запись `user://logs`. После коррекции тестов и переноса логов в /tmp полный `./test --summary` (GODOT_BIN — временная обёртка с --log-file, изолированная копия с временным CA ENV-01) — 12/12 PASS, 186/186 GUT, 57 Python, 0 групп ошибок. Устаревшие тесты композиции заменены.
- `./dev backlog check` — 79 карточек, 0 ошибок. O21 не блокирует К6; CHAR-38 Done: базовый профиль принят владельцем 2026-12-28. Оконная проверка не выполнялась агентом; commit/push не выполнялись.
