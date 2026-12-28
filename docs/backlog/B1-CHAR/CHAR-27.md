# CHAR-27 · Защита и достижимость позиции

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#укрытия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-27",
  "status": "Blocked",
  "role": "cover",
  "depends_on": ["CHAR-19", "CHAR-22", "CHAR-26"],
  "paths": {
    "primary": ["scripts/core", "tests/unit"],
    "related": ["scripts/core/enemy_navigation.gd", "scripts/enemy.gd", "scripts/toolkit/placement.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#укрытия", "docs/backlog/B1-CHAR/DESIGN.md#навигация"],
  "verification": {
    "suites": ["combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Выбрать доступное место по известной угрозе.

**Границы и требования.** В scripts/core/cover_selection.gd проверить нормаль, первый коллайдер луча и путь. Передавать точку наблюдения по значению. Только известная угроза, проверенные тела и локальное состояние сцены. Без изменений ввода.

**Приёмка.** Недоступная и открытая точки отсеяны, равенство решает ID, при отсутствии памяти выбора нет.

**Проверки.** Проверить угрозу с двух сторон, постороннее тело на луче, закрытый путь и неизменность цели за стеной. Запустить `./test --suite combat`.

**Вручную.** Проверка с подсветкой на К5.
