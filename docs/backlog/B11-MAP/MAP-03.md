# MAP-03 · Кромка воды и пирс

P1 · S · [Epic и общие проверки](EPIC.md) · [Контракт](DESIGN.md) · [Очередь](../INDEX.md#b11-map) · [Решения](../../../DECISIONS.md)

```json backlog
{
  "id": "MAP-03",
  "status": "Blocked",
  "role": "environment",
  "depends_on": ["MAP-01", "MAP-02", "O15"],
  "paths": {
    "primary": ["resources/maps/port/port.json", "resources/maps/port/district.json", "scenes/generated/port_district.tscn"],
    "related": ["scenes/tests/port_map_lab.tscn", "scripts/testing/port_map_lab.gd", "scripts/maps/port_map.gd", "scripts/toolkit/world_validator.gd"],
    "protected": ["scenes/main.tscn", "scripts/toolkit/district_tool.gd"]
  },
  "context": ["docs/backlog/B11-MAP/DESIGN.md#предлагаемый-контракт-данных", "DECISIONS.md#требует-решения-разработчика"],
  "verification": {
    "suites": ["unit", "driving", "toolkit"],
    "references": ["tests/integration/test_port_map_lab.gd", "docs/backlog/B11-MAP/EPIC.md#общая-приёмка"]
  }
}
```

**Результат.** Безопасная граница суши в масштабе пилота с доступным тестовым пирсом.

**Границы и требования.** В port.json зафиксировать land для согласованного контура округа и габариты в district.json. На западной и южной стороне собрать воду и ограждения по контуру, оставить проезд на пирс. Использовать текущие поверхности и статические коллайдеры. Для повторяющихся отрезков при нехватке возможностей каталога допустим один локальный сборщик из land в lab. Не менять Ground всех конфигов.

**Приёмка.** С игровой высоты читается вода, нет мерцания поверхностей. Пирс соединён с сушей, машина не проходит на воду, за край или через стык ограждений. Внутренние границы смежных прямоугольников свободны.

**Проверки.** GUT для вогнутого угла, края и общей грани, физический тест подъезда к пирсу, касания борта и попытки выезда наружу. Запустить `verification.suites` одним вызовом `./test` и выполнить CLI и F6 по Epic.
