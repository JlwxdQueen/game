# CHAR-15 · Совместимое движение Enemy

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#восприятие) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-15",
  "status": "Ready",
  "role": "enemy",
  "depends_on": ["CHAR-02", "CHAR-06"],
  "paths": {
    "primary": ["scripts/enemy.gd", "scripts/core", "tests/unit/test_enemy_pursuit.gd"],
    "related": ["scripts/world.gd", "scripts/missions.gd", "tests/combat_smoke.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#восприятие", "docs/backlog/B1-CHAR/DESIGN.md#движение"],
  "verification": {
    "suites": ["combat", "missions"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Повторно использовать расчёт XZ и адаптер вида.

**Границы и требования.** Подключить в Enemy общий расчёт с прежним мгновенным откликом и фактическую скорость для вида, оставить исходный облик. Сохранить snapshot/restore, reset_enemy, fired, defeated, state_text и прежний цикл прицела.

**Приёмка.** Сохранены r=0,36, подход 3,2 м/с, дистанция остановки, поворот, сброс и наклон при смерти.

**Проверки.** Проверить скорость, один физический шаг, два экземпляра, reset_enemy и восстановление мёртвого. Запустить `./test --suite combat --suite missions`.

**Вручную.** В combat_lab сравнить подход и отмену прицела.
