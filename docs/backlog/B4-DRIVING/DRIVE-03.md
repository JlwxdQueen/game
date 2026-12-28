# DRIVE-03 · Физические поверхности района после К1

P1 · M · [Epic](EPIC.md) · [Очередь](../INDEX.md#b4-driving)

```json backlog
{
  "id": "DRIVE-03",
  "status": "Ready",
  "role": "driving",
  "depends_on": [
    "DRIVE-02",
    "CHAR-05"
  ],
  "paths": {
    "primary": [
      "scripts/district_builder.gd",
      "scripts/toolkit/road_builder.gd",
      "tests/integration"
    ],
    "related": [
      "scripts/car.gd",
      "scripts/player.gd",
      "scripts/world.gd"
    ],
    "protected": [
      "scripts/pistol.gd",
      "scripts/police.gd",
      "scripts/missions.gd",
      "ART_DIRECTION.md"
    ]
  },
  "context": [
    "docs/backlog/B4-DRIVING/EPIC.md"
  ],
  "verification": {
    "suites": [
      "driving",
      "missions",
      "visual",
      "toolkit"
    ],
    "references": [
      "TESTING.md#одна-команда"
    ]
  }
}
```

**Результат.** После принятия поведения машины в Driving Lab определить, где в текущей карте требуется настоящая поверхность тротуара, и перенести проверенный профиль на неё без изменения художественного стиля.

**Приёмка.** Выбранные физические бордюры согласованы с владельцем; машина и герой безопасно преодолевают разрешённые низкие перепады, дороги/миссии/AI остаются проходимыми, нет новых коллизий у перекрёстков. Декоративные бордюры вне согласованного участка не изменены. Проверить на существующем районе.

**Границы.** Старый DistrictBuilder рисует бордюры и покрытие без физической опоры; не превращать все декоративные элементы в препятствия автоматически. Не вводить контент или новые дорожные материалы без решения. После повторной К1 задача готова к реализации.
