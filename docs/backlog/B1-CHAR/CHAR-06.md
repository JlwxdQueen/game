# CHAR-06 · Граница между телом и видом

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#движение) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-06",
  "status": "Done",
  "role": "view",
  "depends_on": [],
  "paths": {
    "primary": ["scripts/presentation", "scripts/player.gd"],
    "related": ["scripts/testing/actor_lab.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#движение"],
  "verification": {
    "suites": ["pistol", "combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Позволить сменить оболочку Player без изменения физики.

**Границы и требования.** Вынести создание текущего вида в scripts/presentation/character_view.gd с адаптером model и body_material. Сохранить старые методы и коробки по умолчанию. Сохранить доступ World к модели, здоровью и пистолету. Вид не двигает тело.

**Приёмка.** Вид можно заменить и восстановить, вспышка не красит второй экземпляр, тело и pistol не размножаются.

**Проверки.** Проверить два экземпляра, урон, смерть, restore_health и set_driving в обе стороны. Запустить `./test --suite pistol --suite combat`.

**Вручную.** Сравнить pistol_lab до и после урона.

## Реализовано и проверено

- `scripts/presentation/character_view.gd` владеет только визуальным поддеревом. Сохранены исходные четыре коробки, fabric, размеры, цвета и материал вспышки; `Player.model` и `Player.body_material` остаются адаптерами чтения, `build_body()`/ `add_box()` доступны. Капсула, transform, скорость, прицел, здоровье, сигналы и Pistol принадлежат Player.
- `Player.replace_visual(visual, tint_mesh, surface=-1)` принимает отдельное визуальное поддерево и явно выбранный StandardMaterial3D (override или поверхность). Копия материала локальна; недопустимый вход не меняет текущий вид. `restore_default_visual()` возвращает коробки, не меняя физику/оружие. Стабильный pivot сохраняет наклон смерти и скрытие при посадке. В Enemy адаптер подключается только в CHAR-15.
- `test_character_view.gd` (4 теста): исходная геометрия, две копии, вспышка и затухание, смерть/restore_health, посадка/выход, замена mesh и surface material, возврат к коробкам, сохранение RID/капсулы/Pistol и патронов, отказ от физического поддерева. План по изменённым файлам — full fallback. Первый целевой прогон нашёл только погрешность float32 roughness; добавлен допуск.
- `./test --suite pistol --suite combat --suite driving --summary` — 10/10 PASS; `./test --summary` — 12/12 PASS, 190/190 GUT, 57 Python, 0 групп ошибок. Изолированная копия, временный CA и --log-file в /tmp (ENV-01); проектные настройки окружения не изменены.
- Оконная проверка не выполнялась агентом. Для ручной проверки открыть pistol_lab (выстрел/перезарядка) или combat_lab (вспышка при уроне, смерть, Backspace). Нового художественного решения нет, внешний вид прежний. Commit/push не выполнялись.
