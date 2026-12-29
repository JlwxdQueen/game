# CHAR-10 · Каталог и Showcase для персонажа

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-10",
  "status": "In progress",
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

## Реализация · 29.12.2026

Добавлены категория characters и hero (тот же PackedScene Harbor D, 0,848 × 1,78 × 0,463 м, без коллизий, без зон размещения в районе). Фабрика сцены, упаковка, отпечаток и кадрирование переиспользуются; отдельный контроллер не нужен. Asset Playground показывает новую зону «Персонажи». Тесты проверяют scan и фильтр, create/pack/reload, skin, габариты, отсутствие autoplay/скриптов/коллизий, внешнюю текстуру, зависимость ключа от атласа и пропуск уже принятого неизменённого обзора на тестовых кадрах. Проверка Playground зарегистрирована в наборе toolkit.

**Ручная проверка:** `./dev assets characters`, `./dev showcase check`, `./dev showcase review --id hero` (standard). Открыть лист characters и game frame, убедиться, что ID hero, поза, кожа и внешний вид совпадают с принятым Harbor D. Если принимается, `./dev showcase accept <manifest> --id hero` и повторить review: unchanged=1, без новых sheets. `./dev playtest assets` — выбрать «Персонажи» → hero; `./dev playtest district` — прежний игровой облик. Сборку экспортировать через `./dev asset res://resources/toolkit/examples/hero.json res://.toolkit-cache/hero.tscn`, проверить `./dev validate-scene res://.toolkit-cache/hero.tscn --summary`.

**Проверки на Mac (копия master с применёнными изменениями).** `./test --summary` — 12/12 стадий, 195/195 GUT, 57 Python-тестов, 0 групп ошибок. Первый запуск `./test --suite toolkit --suite visual --summary` выявил недоступный для записи user://; экспорт теста перенесён в .toolkit-cache, журналы движка во временный каталог через GODOT_BIN. Повторный полный прогон успешен. `./dev backlog check` — 79 карточек, 0 ошибок. `./dev assets characters` — hero. `./dev asset` и `./dev validate-scene ... --summary` — 1 mesh, 1 материал, 0 коллайдеров, 0 ошибок и предупреждений. `./dev showcase check` — ok, 95 записей, 84 размещаемые, 53 модели с предупреждениями каталога; оконный обзор hero и ручная приёмка остаются впереди.
