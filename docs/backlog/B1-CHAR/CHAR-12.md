# CHAR-12 · Боковые и задние циклы

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#анимация) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-12",
  "status": "Blocked",
  "role": "anim",
  "depends_on": ["CHAR-11"],
  "paths": {
    "primary": ["scenes", "scripts/presentation"],
    "related": ["ART_DIRECTION.md", "scripts/player.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#анимация"],
  "verification": {
    "suites": ["visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Сохранить взгляд при движении в любую сторону.

**Границы и требования.** Добавить назад, влево, вправо для обоих темпов, без боевых поз. Сохранить разметку контактов. Корень без перемещения, идентичный скелет. Не затрагивать направление выстрела.

**Приёмка.** Все шесть петель различимы, ноги не перекрещиваются на прямом боковом ходе.

**Проверки.** Сверить направления, фазы, D/T и отсутствие перемещения root для шести клипов. Запустить `./test --suite visual`.

**Вручную.** Сравнить зеркальные направления и стык двух циклов.
