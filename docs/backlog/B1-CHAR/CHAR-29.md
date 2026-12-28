# CHAR-29 · Подход, занятие и смена укрытия

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#восприятие) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-29",
  "status": "Blocked",
  "role": "enemy",
  "depends_on": ["CHAR-25", "CHAR-27", "CHAR-28"],
  "paths": {
    "primary": ["scripts/enemy.gd", "scripts/core", "tests/unit/test_enemy_pursuit.gd", "scripts/testing"],
    "related": ["scripts/world.gd", "scripts/missions.gd", "tests/combat_smoke.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#восприятие", "docs/backlog/B1-CHAR/DESIGN.md#укрытия"],
  "verification": {
    "suites": ["combat", "missions"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Встроить выбор места в доступные цели движения.

**Границы и требования.** Связать Enemy с реестром сцены и дополнить character_debug.gd отображением владельца и причины отказа. Запретить выбор по скрытой цели. Сохранить snapshot/restore, reset_enemy, fired, defeated, state_text и прежний цикл прицела.

**Приёмка.** При прибытии повторная проверка, при новой угрозе смена, без мест обычное движение. Нет вечного удержания или отмены locked_aim ради позиции.

**Проверки.** Проверить занятое место, смерть в пути, потерю памяти, reset, смену стороны и повторное появление. Сравнить решения при скрытом игроке. Запустить `./test --suite combat --suite missions`.

**Вручную.** Сменить видимую сторону двора, затем спрятаться.
