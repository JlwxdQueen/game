# CHAR-08 · Силуэт и скиннинг героя

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-08",
  "status": "Blocked",
  "role": "rig",
  "depends_on": ["CHAR-07", "O18"],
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

**Результат.** Получить одетую игровую фигуру по согласованному эскизу.

**Границы и требования.** Создать mesh героя в scenes/characters на риге CHAR-07, развернуть UV. Только нейтральный материал. Единый rest, координаты стоп, реальные коллизии и камера неизменны.

**Приёмка.** Пропорции и треугольники в пределах дизайна, стопы на нуле, плечи и обувь видны сверху.

**Проверки.** Измерить AABB, треугольники, UV, индексы и веса, проверить сгибы без неверных ссылок. Запустить `./test --suite visual`.

**Вручную.** Сравнить силуэт спереди, сверху и в позе шага.
