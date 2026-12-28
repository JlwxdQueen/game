# CHAR-21 · Память, осмотр и возврат

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#восприятие) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-21",
  "status": "Blocked",
  "role": "enemy",
  "depends_on": ["CHAR-19", "CHAR-20"],
  "paths": {
    "primary": ["scripts/enemy.gd", "scripts/core", "tests/unit/test_enemy_pursuit.gd"],
    "related": ["scripts/world.gd", "scripts/missions.gd", "tests/combat_smoke.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#восприятие"],
  "verification": {
    "suites": ["combat", "missions"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Завершить погоню после потери контакта.

**Границы и требования.** В scripts/core/enemy_search.gd реализовать переходы дизайна, связать с Enemy и маршрутом поста. Не менять логику выстрела. Сохранить snapshot/restore, reset_enemy, fired, defeated, state_text и прежний цикл прицела.

**Приёмка.** У последней точки враг осматривается и возвращается. Недостижимая цель не зацикливает поиск, повторное обнаружение прерывает возврат.

**Проверки.** Сравнить две скрытые траектории, тревогу без точки, долгий обход, таймаут, повторный контакт и остановку таймеров. Запустить `./test --suite combat --suite missions`.

**Вручную.** Проследить возврат к исходному yaw в лаборатории после подключения пресета.
