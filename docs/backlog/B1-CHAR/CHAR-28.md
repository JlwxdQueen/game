# CHAR-28 · Резервирование места

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#укрытия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-28",
  "status": "Blocked",
  "role": "cover",
  "depends_on": ["CHAR-26"],
  "paths": {
    "primary": ["scripts/core", "tests/unit"],
    "related": ["scripts/core/enemy_navigation.gd", "scripts/enemy.gd", "scripts/toolkit/placement.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#укрытия"],
  "verification": {
    "suites": ["combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Исключить конкуренцию за одну позицию.

**Границы и требования.** Добавить scripts/core/cover_registry.gd на одну сцену с reserve, occupy, release и истечением без прогресса. Только известная угроза, проверенные тела и локальное состояние сцены. Без изменений ввода.

**Приёмка.** Нет двойной выдачи и пересечения соседних мест, повтор владельца безопасен, чужая отмена запрещена.

**Проверки.** Проверить одновременный запрос, две независимые сцены, переход в занято, таймаут и удаление владельца. Запустить `./test --suite combat`.

**Вручную.** Наглядная проверка в группе на К5.
