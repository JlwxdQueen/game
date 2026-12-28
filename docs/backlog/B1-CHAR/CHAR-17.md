# CHAR-17 · Второй силуэт и каталог врагов

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-17",
  "status": "Blocked",
  "role": "catalog",
  "depends_on": ["CHAR-10", "CHAR-16"],
  "paths": {
    "primary": ["scripts/toolkit/asset_library.gd", "resources/toolkit/assets", "scenes"],
    "related": ["scripts/toolkit/asset_factory.gd", "scripts/toolkit/showcase_inspection.gd", "TOOLKIT.md"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#модель"],
  "verification": {
    "suites": ["toolkit", "visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Различать два варианта даже без цветовой подсказки.

**Границы и требования.** Сделать enemy_b изменением верхней одежды и головы на базе enemy_a. Внести оба вида в characters.json. Сохранить старые категории, ID, правила проверки и формат экспорта.

**Приёмка.** Два ID создаются без AI, различимы в оттенках серого, совместимы с библиотекой.

**Проверки.** Сравнить скелеты, загрузить клипы и обе сцены после pack, проверить лимиты и протокол обзора обоих ID. Запустить `./test --suite toolkit --suite visual`.

**Вручную.** Сравнить пару на листе и в игровом ракурсе.
