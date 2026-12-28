# CHAR-22 · Проходы и динамическая преграда

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#навигация) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-22",
  "status": "Blocked",
  "role": "nav",
  "depends_on": ["CHAR-15"],
  "paths": {
    "primary": ["scripts/core/enemy_navigation.gd", "tests/unit/test_enemy_pursuit.gd", "scripts/enemy.gd"],
    "related": ["scripts/car.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#навигация"],
  "verification": {
    "suites": ["combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Провести врага через двор без ослабления коллизий.

**Границы и требования.** Расширить EnemyNavigation проверкой сегмента и узкого прохода, подключить обход при блокировке прямого подхода. Не строить глобальную сетку. Сохранить direction, clear, запрет частичных путей и доступ только к известной цели.

**Приёмка.** Пройден свободный узкий коридор, стена и машина не пробиваются, после открытия движение возобновляется.

**Проверки.** Расширить test_enemy_pursuit проверками узкого поворота, появления и ухода машины, отсутствия опоры, сохранить длинный обход. Запустить `./test --suite combat`.

**Вручную.** На К4 перекрыть карман машиной и освободить.
