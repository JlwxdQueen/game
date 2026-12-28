# NPC-07 · Включение в портовом районе

P1 · S · [Epic](EPIC.md) · [Дизайн](DESIGN.md) · [Очередь](../INDEX.md#b9-npc)

```json backlog
{
  "id": "NPC-07",
  "status": "Blocked",
  "role": "gameplay",
  "depends_on": ["NPC-06", "O13", "O14"],
  "paths": {
    "primary": ["scenes/main.tscn", "scripts/world.gd", "tests/district_smoke.gd", "tests/police_smoke.gd"],
    "related": ["scripts/ambient/port_population.gd", "scenes/tests/population_session_lab.tscn", "tests/integration/test_session_contracts.gd"],
    "protected": ["scenes/demo", "scripts/presentation", "scripts/core/economy_rules.gd", "scripts/police.gd"]
  },
  "context": ["docs/backlog/B9-NPC/DESIGN.md#сессия-и-миграция", "DECISIONS.md#требует-решения-разработчика"],
  "verification": {
    "suites": ["driving", "police", "visual"],
    "references": ["docs/backlog/B9-NPC/EPIC.md#общая-приёмка", "TESTING.md#npc-06--тестовая-сессия-с-населением"]
  }
}
```

**Результат.** Утверждённое население видно при обычном запуске scenes/main.tscn, прежние игровые сценарии доступны.

**Границы и требования.** Сначала проверить [решения](../../../DECISIONS.md). Если выбран иной объём взаимодействия, оставить Blocked до пересмотра дизайна и завершения дополнительных зависимостей. В рамках фонового варианта включить проверенный профиль NPC-05 в основной сессии, подобрать лимиты и исключения маршрутов, сохранить отключение нулевым профилем. Не менять demo, баланс и оформление.

**Приёмка.** Выполнены все пункты общей приёмки Epic. На старте выездов можно найти оба типа, пройти к целям, сесть и выйти. Нет новых причин розыска, изменений результатов операций и роста числа видов при повторе. Отключение возвращает прежнее поведение.

**Проверки.** В tests/district_smoke.gd проверить ненулевое движение обоих типов при обычном запуске, сохранить существующие проверки трёх ходов. В tests/police_smoke.gd проверить прежние исходы с активным населением. Запустить `verification.suites` одним вызовом `./test`, затем полный `./test`. Приложить сюда результаты F5 и сравнение времени кадра из Epic. Обновить документы по факту, отдельно отметить итог общей приёмки.
