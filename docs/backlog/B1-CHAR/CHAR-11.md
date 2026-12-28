# CHAR-11 · Idle, шаг и бег вперёд

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#анимация) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-11",
  "status": "Blocked",
  "role": "anim",
  "depends_on": ["CHAR-07"],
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

**Результат.** Задать опорную фазу и длину шага двух темпов.

**Границы и требования.** В scenes/characters создать библиотеку трёх in-place клипов на тестовом риге, записать D, T и контакты. Корень без перемещения, идентичный скелет. Не затрагивать направление выстрела.

**Приёмка.** Петли без скачка корня, встречная работа рук и ног, совпадает фаза опоры.

**Проверки.** Проверить пути треков, длительность, петли, нулевой дрейф root и метки обеих стоп. Запустить `./test --suite visual`.

**Вручную.** Просмотреть два цикла каждого темпа сбоку и сверху.
