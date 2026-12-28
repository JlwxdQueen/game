# CHAR-32 · К6 · Сквозной проход района

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#сессия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-32",
  "status": "Blocked",
  "role": "qa",
  "depends_on": ["CHAR-31", "CHAR-38"],
  "paths": {
    "primary": ["tests/integration", "tests/district_smoke.gd", "TESTING.md"],
    "related": ["scripts/world.gd", "scripts/missions.gd", "tests/combat_smoke.gd", "ARCHITECTURE.md"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#сессия"],
  "verification": {
    "suites": ["district", "missions", "police", "economy", "ambient_session"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Подтвердить совместимость First Playable с циклом сессии.

**Границы и требования.** Добавить недостающие проверки в интеграционный сценарий, описать фактический маршрут. Исправления вне границ выносить отдельно. Не изменять игровой код и исходные ожидания тестов. Не расширять snapshot.

**Приёмка.** К6 записана, сохранены посадка, доставка, бой, подтверждение пешком, расчёт и повтор без удвоения награды. Проверен рабочий базовый профиль CHAR-41/38 (пешком стандартный угол, за рулём Hybrid/max lead), включая читаемость персонажа. Окончательная настройка O21 в Urban Combat Sandbox не блокирует К6.

**Проверки.** Проверить три хода, провал и повтор, уличный выстрел и прежний розыск; режим камеры на маршруте, посадка/выход, фасады, луч мыши и restore. Выполнить полный ./test. Запустить `./test --suite district --suite missions --suite police --suite economy --suite ambient_session` перед полной проверкой.

**Вручную.** К6, пройти захват и защиту, сверить результат расчёта.
