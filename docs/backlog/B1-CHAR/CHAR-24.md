# CHAR-24 · Отключаемая диагностика AI

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#лаборатория) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-24",
  "status": "Blocked",
  "role": "lab",
  "depends_on": ["CHAR-18", "CHAR-19"],
  "paths": {
    "primary": ["scenes/tests", "scripts/testing", "resources/toolkit/examples"],
    "related": ["scripts/testing/actor_lab.gd", "scripts/world.gd", "TOOLKIT.md"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#лаборатория", "docs/backlog/B1-CHAR/DESIGN.md#восприятие"],
  "verification": {
    "suites": ["combat", "visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Показать владельцу причины движения.

**Границы и требования.** В scripts/testing/character_debug.gd отобразить копию состояния, сектор, луч контакта, цель, память с возрастом и путь. Поля брони подключить в CHAR-29. Не менять main, старые F6-сцены и назначение действий.

**Приёмка.** Вкл/выкл не меняет симуляцию, за стеной нет линии к игроку, после сброса нет старых маркеров.

**Проверки.** Сравнить трассы при двух режимах, отсутствие лишних узлов и сборки геометрии при выключении. Запустить `./test --suite combat --suite visual`.

**Вручную.** Переключить показ в середине преследования.
