# CHAR-26 · Разметка проверяемых укрытий

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#укрытия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-26",
  "status": "Ready",
  "role": "cover",
  "depends_on": ["CHAR-01"],
  "paths": {
    "primary": ["scripts/core", "tests/unit", "scenes/generated", "resources/toolkit/examples"],
    "related": ["scripts/core/enemy_navigation.gd", "scripts/enemy.gd", "scripts/toolkit/placement.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#укрытия", "docs/backlog/B1-CHAR/DESIGN.md#лаборатория"],
  "verification": {
    "suites": ["toolkit", "combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Выделить два пригодных места у проверенных коллайдеров.

**Границы и требования.** Добавить в Manual лаборатории точки и scripts/core/cover_slot.gd для ID, transform, опоры и зазора. Не менять схему всего Toolkit. Только известная угроза, проверенные тела и локальное состояние сцены. Без изменений ввода.

**Приёмка.** Стена и высокий ящик дают валидные точки, декорация, бордюр и тесный угол отвергнуты.

**Проверки.** Проверить поворот, удаление опоры, дубликат ID и повторную сборку с сохранением Manual. Выполнить ./dev validate-scene для экспорта. Запустить `./test --suite toolkit --suite combat`.

**Вручную.** Сверить точки с физической геометрией.
