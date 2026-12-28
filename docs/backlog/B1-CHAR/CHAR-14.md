# CHAR-14 · К2 · Поворот и анимированный герой

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#движение) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-14",
  "status": "Blocked",
  "role": "view",
  "depends_on": ["CHAR-05", "CHAR-10", "CHAR-13"],
  "paths": {
    "primary": ["scripts/presentation", "scripts/player.gd", "scenes"],
    "related": ["scripts/testing/actor_lab.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#движение", "docs/backlog/B1-CHAR/DESIGN.md#анимация"],
  "verification": {
    "suites": ["visual", "pistol", "driving"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Проверить законченного героя в движении.

**Границы и требования.** Добавить TurnLeft/Right и выход по вводу в дерево, подключить hero в лаборатории через адаптер, обработать прерывания. Сохранить доступ World к модели, здоровью и пистолету. Вид не двигает тело.

**Приёмка.** К2 записана, на развороте нет задержки прицела, после выхода и повтора корректная поза.

**Проверки.** Проверить оба поворота, прерывание ходом, посадкой и смертью, сброс дерева, неизменную капсулу. Запустить `./test --suite visual --suite pistol --suite driving`.

**Вручную.** К2, проверить разворот на 180° и читаемость одежды в тени и на свету.
