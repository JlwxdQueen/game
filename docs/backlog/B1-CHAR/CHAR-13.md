# CHAR-13 · Смешивание движения по скорости

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#анимация) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-13",
  "status": "Blocked",
  "role": "anim",
  "depends_on": ["CHAR-03", "CHAR-06", "CHAR-12"],
  "paths": {
    "primary": ["scenes", "scripts/presentation"],
    "related": ["ART_DIRECTION.md", "scripts/player.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#анимация"],
  "verification": {
    "suites": ["visual", "combat"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Связать AnimationTree с фактическим смещением.

**Границы и требования.** В scripts/presentation/locomotion_view.gd и сцене вида собрать два BlendSpace2D, Idle и масштаб времени. Подключить только лабораторный профиль. Корень без перемещения, идентичный скелет. Не затрагивать направление выстрела.

**Приёмка.** Диагональ плавная, при упоре Idle, нет бегущих на месте ног, стопа выдерживает допуск дизайна.

**Проверки.** Измерить дрейф стоп по меткам для обоих темпов и четырёх осей, проверять смену знака и ноль. Запустить `./test --suite visual --suite combat`.

**Вручную.** Пройти восьмёрку и резко упереться в угол.
