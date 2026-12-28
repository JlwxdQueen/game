# CHAR-19 · Сектор и подтверждённый контакт

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#восприятие) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-19",
  "status": "Blocked",
  "role": "enemy",
  "depends_on": ["CHAR-15"],
  "paths": {
    "primary": ["scripts/enemy.gd", "scripts/core", "tests/unit/test_enemy_pursuit.gd"],
    "related": ["scripts/world.gd", "scripts/missions.gd", "tests/combat_smoke.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#восприятие"],
  "verification": {
    "suites": ["combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Ограничить знание врага результатом датчика.

**Границы и требования.** В scripts/core/enemy_perception.gd и Enemy ввести профиль сектора и видимого контакта. Сохранить публичный луч и круговой профиль старых фикстур. Сохранить snapshot/restore, reset_enemy, fired, defeated, state_text и прежний цикл прицела.

**Приёмка.** За спиной и стеной нет нового контакта, урон без обзора не даёт координат. Потеря отменяет прицел в тот же тик.

**Проверки.** Проверить границы сектора и дальности, непрозрачный фасад с fade, автомобиль, смерть, повторное полное прицеливание. Запустить `./test --suite combat`.

**Вручную.** Проверка с наложением на К4.
