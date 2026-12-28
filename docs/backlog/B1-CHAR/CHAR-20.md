# CHAR-20 · Пост и короткий патруль

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#восприятие) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-20",
  "status": "Blocked",
  "role": "patrol",
  "depends_on": ["CHAR-15"],
  "paths": {
    "primary": ["scripts/core", "tests/unit"],
    "related": ["scripts/enemy.gd", "scripts/missions.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#восприятие"],
  "verification": {
    "suites": ["combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Получить повторяемую исходную деятельность.

**Границы и требования.** Создать в scripts/core/enemy_patrol.gd локальный выбор точки по индексу и времени, без ссылки на Player и без подключения в main. Не менять точку спавна операции, snapshot или фоновую симуляцию.

**Приёмка.** Пустой список держит пост, непустой замыкается, прерывание сохраняет индекс и ориентацию.

**Проверки.** Проверить 0/1/3 точки, ожидание на паузе, reset и возобновление. Запустить `./test --suite combat`.

**Вручную.** Проверка в пресете К4.
