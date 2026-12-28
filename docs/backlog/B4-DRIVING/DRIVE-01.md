# DRIVE-01 · Передняя ось и траектория поворота

P1 · M · [Epic](EPIC.md) · [Очередь](../INDEX.md#b4-driving)

```json backlog
{
  "id": "DRIVE-01",
  "status": "Done",
  "role": "driving",
  "depends_on": [
    "CHAR-04"
  ],
  "paths": {
    "primary": [
      "scripts/car.gd",
      "tests/integration/test_vehicle_dynamics.gd"
    ],
    "related": [
      "scripts/world.gd",
      "scripts/testing",
      "tools/run_tests.py"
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

**Результат.** Управление переднеприводным стартовым седаном ощущается как движение по дуге, а не разворот вокруг геометрического центра.

**Приёмка.** Стоя, поворачиваются колёса, но кузов не крутится. На ходу передняя ось задаёт кривизну, задняя следует по касательной; на реверсе направление поворота обратное. Скорость, газ, тормоз, ручник, столкновения, E и snapshot совместимы.

**Технически.** Кинематическая bicycle-модель с базой 3,01 м, вычислением смещения центра через дугу задней оси, плавным рулём и ограничением yaw на скорости. Коллизии обрабатываются move_and_slide без телепорта. Сохраняется CharacterBody3D, продольные константы и раскладка; для ручника сохраняется боковая инерция. Reset очищает руление и накопленную угловую скорость.

**Проверки.** Отдельный этап `./test --suite driving --summary` — 6/6 PASS, 35 GUT. После интеграции подвески см. DRIVE-02. Ручное ощущение не утверждено: повторная К1.
