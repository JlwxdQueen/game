# CHAR-34 · Контракт управления укрытием игрока

P2 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#укрытия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-34",
  "status": "Blocked",
  "role": "spec",
  "depends_on": ["CHAR-05", "O20"],
  "paths": {
    "primary": ["GAMEPLAY_SYSTEMS.md", "docs/backlog/B1-CHAR/DESIGN.md"],
    "related": ["DECISIONS.md", "scripts/core/input_bindings.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#укрытия"],
  "verification": {
    "suites": [],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Закрепить выбранный владельцем способ взаимодействия.

**Границы и требования.** Обновить GAMEPLAY_SYSTEMS.md и раздел укрытий DESIGN.md только после O20. Если нужен режим, выделить его реализацию отдельно. Без правок кода, E и камеры. Не считать согласование реализацией.

**Приёмка.** Описаны вход, выход, приоритет E, камера, прерывания и потребность в переходных позах либо явно сохранена свободная схема.

**Проверки.** Проверить локальные ссылки и ./dev backlog check, сверить действия с input_bindings.gd.

**Вручную.** Пройти у стены рядом с машиной на К1, отметить возможный конфликт действий.
