# CHAR-23 · Встречное движение и застревания

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#навигация) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-23",
  "status": "Blocked",
  "role": "nav",
  "depends_on": ["CHAR-18", "CHAR-22"],
  "paths": {
    "primary": ["scripts/core/enemy_navigation.gd", "tests/unit/test_enemy_pursuit.gd", "scripts/testing"],
    "related": ["scripts/enemy.gd", "scripts/car.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#навигация", "docs/backlog/B1-CHAR/DESIGN.md#лаборатория"],
  "verification": {
    "suites": ["combat", "driving"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Развести несколько тел в проходе.

**Границы и требования.** В scripts/core/enemy_avoidance.gd добавить уступание по стабильному ID и очередь перестроений в лаборатории. Не трогать гражданский трафик. Сохранить direction, clear, запрет частичных путей и доступ только к известной цели.

**Приёмка.** Два NPC расходятся через карман, третий получает очередь на проход, в тупике безопасное ожидание без дрожания.

**Проверки.** Повторить встречу с фиксированным порядком, проверить прогресс после открытия, верхнюю границу сеток за тик и отсутствие пересечений. Запустить `./test --suite combat --suite driving`.

**Вручную.** Провести героя навстречу группе и убрать преграду.
