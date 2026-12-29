# CHAR-09 · Одежда и материалы героя

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-09",
  "status": "Blocked",
  "role": "rig",
  "depends_on": ["CHAR-08"],
  "paths": {
    "primary": ["scenes", "assets/textures"],
    "related": ["ART_DIRECTION.md", "scripts/player.gd", "scripts/enemy.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#модель"],
  "verification": {
    "suites": ["visual"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Сделать героя различимым на покрытиях района.

**Границы и требования.** Подготовить собственный атлас в assets/textures и материал сцены героя. Приложить сведения о происхождении. Единый rest, координаты стоп, реальные коллизии и камера неизменны.

**Приёмка.** Одежда соответствует O18, нет логотипов, белых поверхностей и избыточного блеска.

**Проверки.** Проверить разрешение, mipmaps, лимиты поверхностей и материалов, загрузку всех текстур. Запустить `./test --suite visual`.

**Вручную.** Сравнить фигуру на тротуаре, дороге и в тени при штатном свете.

## 28.12.2026

По заданию владельца атлас и материал подготовлены одновременно с кандидатом CHAR-08. Проверены mipmaps, бюджет и вид в районе. Закрытие ждёт CHAR-08 и оценки владельца, CHAR-10 остаётся заблокирован. [Исходники, проверки и листы](../../../art_source/characters/README.md).
