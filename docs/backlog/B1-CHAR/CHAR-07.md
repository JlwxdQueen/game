# CHAR-07 · Проба скелета и цепочки импорта

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-07",
  "status": "Ready",
  "role": "rig",
  "depends_on": [],
  "paths": {
    "primary": ["scenes", "assets/textures"],
    "related": ["ART_DIRECTION.md", "scripts/player.gd", "scripts/enemy.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#модель"],
  "verification": {
    "suites": ["visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Подтвердить путь производства без зависимости от внешнего пакета.

**Границы и требования.** Создать в scenes/characters тестовый скелет, взвешенную полосу на суставе и три маркера. Записать версию инструмента, права и рецепт повторной сборки. Единый rest, координаты стоп, реальные коллизии и камера неизменны.

**Приёмка.** После повторной загрузки совпадают rest, оси, имена и позиции маркеров, сгиб деформирует сетку.

**Проверки.** Проверить нормировку весов, уникальность костей, трансформы и повторное открытие PackedScene. Запустить `./test --suite visual`.

**Вручную.** Повернуть кисть и колено, проверить следование привязок.
