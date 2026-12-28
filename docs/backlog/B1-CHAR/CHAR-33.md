# CHAR-33 · К7 · Контракты для Gunplay

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#сессия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-33",
  "status": "Blocked",
  "role": "qa",
  "depends_on": ["CHAR-32"],
  "paths": {
    "primary": ["tests/integration", "tests/district_smoke.gd", "TESTING.md", "ARCHITECTURE.md"],
    "related": ["scripts/world.gd", "scripts/missions.gd", "tests/combat_smoke.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#сессия"],
  "verification": {
    "suites": ["combat", "pistol", "visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Зафиксировать проверенный минимум для следующего Epic.

**Границы и требования.** В ARCHITECTURE.md и TESTING.md описать фактические выходы и сценарии. Добавить проверку чтения состояния и маркеров без нового потребителя оружия. Не изменять игровой код и исходные ожидания тестов. Не расширять snapshot.

**Приёмка.** К7 и общая приёмка записаны, доступны реальные данные, нет фиктивного API или боевых клипов.

**Проверки.** Проверить доступность точек обеих рук, отсутствие скрытой цели и мутации при чтении, выполнить ./test и ./dev backlog check. Запустить `./test --suite combat --suite pistol --suite visual` перед полной проверкой.

**Вручную.** К7, сравнить существующий бой и пресет без огня.
