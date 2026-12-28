# CHAR-16 · Первый противник на общем риге

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-16",
  "status": "Blocked",
  "role": "rig",
  "depends_on": ["CHAR-07", "O19"],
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

**Результат.** Собрать узнаваемого охранника.

**Границы и требования.** Создать отдельный enemy_a в scenes/characters, собственные одежду и атлас, сохранить имена костей. Не копировать библиотеку циклов. Единый rest, координаты стоп, реальные коллизии и камера неизменны.

**Приёмка.** Фигура отличается от героя верхом и контуром головы, укладывается в бюджет, источник записан.

**Проверки.** Сравнить rest, веса, маркеры и бюджеты с CHAR-07. Запустить `./test --suite visual`.

**Вручную.** Проверить читаемость на сером асфальте и в тени.
