# CHAR-10 · Каталог и Showcase для персонажа

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-10",
  "status": "Blocked",
  "role": "catalog",
  "depends_on": ["CHAR-09"],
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

**Результат.** Проверять вид героя через существующий каталог.

**Границы и требования.** Добавить characters в разрешённые категории и запись hero в resources/toolkit/assets/characters.json. Проверить фильтры, pack и отпечаток. Не менять общие допуски. Сохранить старые категории, ID, правила проверки и формат экспорта.

**Приёмка.** Фабрика создаёт только вид в фиксированной позе, skin сохранён, повторный обзор пропускает неизменённое.

**Проверки.** Проверить scan, create, pack, reload и инвалидирование по текстуре. Выполнить протокол обзора. Запустить `./test --suite toolkit --suite visual`.

**Вручную.** Проверить ID hero на листе и в игровом ракурсе.
