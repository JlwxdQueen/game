# CHAR-31 · Подключение района и восстановление

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#сессия) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-31",
  "status": "Blocked",
  "role": "world",
  "depends_on": ["CHAR-30"],
  "paths": {
    "primary": ["scripts/world.gd", "scripts/testing", "tests/integration", "scripts/enemy.gd"],
    "related": ["scripts/player.gd", "scripts/car.gd", "scripts/missions.gd"],
    "protected": ["scripts/pistol.gd", "scripts/police.gd", "scripts/core/economy_rules.gd", "scenes/demo"]
  },
  "context": ["docs/backlog/B1-CHAR/DESIGN.md#сессия", "docs/backlog/B1-CHAR/DESIGN.md#укрытия"],
  "verification": {
    "suites": ["missions", "combat", "driving", "ambient_session"],
    "references": ["docs/backlog/B1-CHAR/EPIC.md#приёмка", "TESTING.md#одна-команда"]
  }
}
```

**Результат.** Подключить принятые виды и профиль к существующему составу сессии.

**Границы и требования.** В World назначить виды, пост и локальные места из существующей геометрии. Проверить reset_enemy при старте операций и восстановление из checkpoint. Не менять состав района. Сохранить E, checkpoint, видимость при посадке, сигналы и пути сцен.

**Приёмка.** Один world.enemy, прежние события, старый словарь загружается, после повтора нет ложного контакта и старой брони.

**Проверки.** Проверить старый и полный snapshot, живого, мёртвого, машину, ветку prepare_territory_guard без цели, возврат к посту capture и defense, повтор миссии и отсутствие дублей. Запустить `./test --suite missions --suite combat --suite driving --suite ambient_session`.

**Вручную.** Запустить F5 и population_session_lab, проверить соседство и проход к E.
