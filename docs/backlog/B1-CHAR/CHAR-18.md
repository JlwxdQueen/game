# CHAR-18 · К3 · Группа в лаборатории

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#лаборатория) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-18",
  "status": "Blocked",
  "role": "lab",
  "depends_on": ["CHAR-14", "CHAR-15", "CHAR-17"],
  "paths": {
    "primary": ["scenes/tests", "scripts/testing", "resources/toolkit/examples", "scripts/enemy.gd"],
    "related": ["scripts/testing/actor_lab.gd", "scripts/world.gd", "TOOLKIT.md"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#лаборатория", "docs/backlog/B1-CHAR/DESIGN.md#модель"],
  "verification": {
    "suites": ["combat", "visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Поставить рядом героя и двух разных противников.

**Границы и требования.** Добавить пресет двора с экземплярами Enemy, назначить виды и общий набор клипов. Отделить запуск без огня только для лаборатории. Не менять main, старые F6-сцены и назначение действий.

**Приёмка.** К3 записана, у каждого своя фаза и вспышка, старый combat_lab стреляет по-прежнему.

**Проверки.** Проверить одновременные разные скорости, сброс группы дважды, дрейф опорной стопы при 3,2 м/с, независимость поз и отсутствие выстрелов только в пресете. Запустить `./test --suite combat --suite visual`.

**Вручную.** К3, сравнить фигуры в движении и у стены.
