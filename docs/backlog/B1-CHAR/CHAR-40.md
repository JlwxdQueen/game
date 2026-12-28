# CHAR-40 · Фиксированная пешая камера с динамической композицией

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#режимы-и-пространственный-ввод) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-40",
  "status": "Done",
  "role": "camera",
  "depends_on": ["CHAR-39"],
  "paths": {
    "primary": ["scripts/presentation", "resources/camera", "scripts/player.gd", "scripts/world.gd", "scripts/testing/character_lab.gd", "tests/unit", "tests/integration"],
    "related": ["scripts/core/input_bindings.gd", "scripts/testing/district_playground.gd", "docs/backlog/B1-CHAR"],
    "protected": ["scripts/car.gd", "scripts/pistol.gd", "scripts/missions.gd", "scripts/police.gd", "ART_DIRECTION.md", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#adaptive-camera--driving-camera", "docs/backlog/B1-CHAR/CHAR-39.md"],
  "verification": {
    "suites": ["input", "pistol", "combat", "driving", "missions", "visual", "ambient_session"],
    "references": ["TESTING.md#одна-команда", "docs/backlog/B1-CHAR/CHAR-38.md"]
  }
}
```

**Исторический эксперимент.** Владелец не принял динамическую композицию на ручной проверке; заменена базовым вариантом [CHAR-41](CHAR-41.md). Ниже — исторический протокол.

**Результат.** Выбранное владельцем направление после CHAR-38/39: фиксированный пеший yaw, плавное смещение по курсору и бегу, явные четверть-обороты, мягкий возврат после выхода. Заменяет экспериментальные пешие политики без нового framework. Прежние driving yaw, follow, lead и пресет не изменять.

**Приёмка.** Ни движение, ни прицел не вращают пешую камеру; WASD экранный, ray и выстрел независимы. Мягкая радиальная deadzone, cap, общий фильтр, небольшое упреждение только при реальном беге и без стены. Противоположное движение не борется с прицелом. [ / ] (проверенные свободные команды) дают 90°, F возвращает yaw=0; при выходе плавный поворот, при огне отложен. Pause/restore, фасады, E, настройки и их сброс проверены; режимы C только driving. Параметры доступны в K. Владелец проверяет ощущения в CHAR-38; Done здесь означает техническую готовность, не утверждение O21.

**Проверки.** Unit 30/60/120 Гц, устойчивость обратной связи при фиксированном курсоре, deadzone/caps/slew, отсутствие auto-yaw, переходы, driving replay. Интеграции Character Lab и World/District: реальный экранный ввод, мышь, выстрел, выход, пауза, настройки, fade и прежние контракты. Целевой набор и полный запуск в изолированной копии (ENV-01).

**Вручную.** `./dev playtest district`, K → «Вождение: максимальный обзор (0,8 с / 8 м)» → «Продолжить». [Маршрут Ккам](CHAR-38.md#ккам-маршрут-для-владельца). Начальные коэффициенты — в [дизайне](DESIGN.md#режимы-и-пространственный-ввод), не финальный баланс. Настройки временные до конца запуска; поворот при активном огне ожидает окончания стрельбы.

## Реализовано и проверено

- Сохранён CameraFollow, удалены политики A/B/C/Legacy и фиксация базиса жеста, композиция из штатного луча Player и фактической скорости бега.
- K разделяет автомобильную конфигурацию и пешие настройки. Сброс пеших настроек не затрагивает автомобильный режим и параметры.
- Целевой `./test --suite input --suite pistol --suite combat --suite driving --suite missions --suite visual --suite ambient_session --summary` — 11/11 PASS. Полный `./test --summary` — 12/12 PASS, 188/188 GUT, 57 Python, 0 групп ошибок. Устаревшие тесты экспериментальных политик заменены; `./dev backlog check` — 78 карточек, 0 ошибок.
- Ручная приёмка не проводилась агентом; CHAR-38 In progress, O21 открыт.
