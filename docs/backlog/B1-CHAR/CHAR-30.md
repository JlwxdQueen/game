# CHAR-30 · К5 · Два противника у одной стены

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#лаборатория) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-30",
  "status": "Blocked",
  "role": "lab",
  "depends_on": ["CHAR-29"],
  "paths": {
    "primary": ["scenes/tests", "scripts/testing", "resources/toolkit/examples"],
    "related": ["scripts/testing/actor_lab.gd", "scripts/world.gd", "TOOLKIT.md"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#лаборатория", "docs/backlog/B1-CHAR/DESIGN.md#укрытия"],
  "verification": {
    "suites": ["combat", "toolkit"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Проверить конфликт, смену и освобождение мест.

**Границы и требования.** Добавить в лаборатории пресет двух претендентов с одним и двумя местами. Не вводить управление укрытием для игрока. Не менять main, старые F6-сцены и назначение действий.

**Приёмка.** К5 записана, один владелец на место, второй выбирает альтернативу или продолжает подход, сброс освобождает всё.

**Проверки.** Повторить конфликт в разном порядке, закрыть путь, убрать владельца и проверить следующий выбор. Запустить `./test --suite combat --suite toolkit`.

**Вручную.** К5, наблюдать за бронью до и после повтора.
