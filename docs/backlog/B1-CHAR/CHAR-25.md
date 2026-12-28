# CHAR-25 · К4 · Потеря контакта и возврат

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#лаборатория) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-25",
  "status": "Blocked",
  "role": "lab",
  "depends_on": ["CHAR-21", "CHAR-23", "CHAR-24"],
  "paths": {
    "primary": ["scenes/tests", "scripts/testing", "resources/toolkit/examples"],
    "related": ["scripts/testing/actor_lab.gd", "scripts/world.gd", "TOOLKIT.md"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#лаборатория", "docs/backlog/B1-CHAR/DESIGN.md#восприятие"],
  "verification": {
    "suites": ["combat", "missions"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Проверить весь цикл наблюдения в одном воспроизводимом пресете.

**Границы и требования.** Связать профиль, патруль, преграду и диагностику в character_lab. Сохранить отдельный контроль старого поведения. Не менять main, старые F6-сцены и назначение действий.

**Приёмка.** К4 записана, совпадают цели и пути при разных скрытых маршрутах, поиск заканчивается, группа не застревает.

**Проверки.** Запустить парный сценарий до возврата, затем с повторным появлением. Проверить восстановление после двух сбросов. Запустить `./test --suite combat --suite missions`.

**Вручную.** К4 с выключенной и включённой диагностикой.
