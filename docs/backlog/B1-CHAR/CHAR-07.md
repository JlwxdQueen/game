# CHAR-07 · Проба скелета и цепочки импорта

P1 · M · [Epic](EPIC.md) · [Дизайн](DESIGN.md#модель) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-07",
  "status": "Done",
  "role": "rig",
  "depends_on": [],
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

**Результат.** Подтвердить путь производства без зависимости от внешнего пакета.

**Границы и требования.** Создать в scenes/characters тестовый скелет, взвешенную полосу на суставе и три маркера. Записать версию инструмента, права и рецепт повторной сборки. Единый rest, координаты стоп, реальные коллизии и камера неизменны.

**Приёмка.** После повторной загрузки совпадают rest, оси, имена и позиции маркеров, сгиб деформирует сетку.

**Проверки.** Проверить нормировку весов, уникальность костей, трансформы и повторное открытие PackedScene. Запустить `./test --suite visual`.

**Вручную.** Повернуть кисть и колено, проверить следование привязок.

## 28.12.2026

Проверены скелет Adult, пробный сгиб взвешенной полосы колена, импорт итоговой модели и повторная загрузка обёртки с тремя маркерами. CHAR-11 готов. CHAR-16 ждёт O19. [Исходники, проверки и листы](../../../art_source/characters/README.md).

Проверки 28.12.2026 в изолированной копии с Godot 4.8, временным HOME и CA /etc/ssl/cert.pem для ENV-01. `./test --suite visual --summary` прошёл 5/5, после расширения варианта торса и проверки Character Lab единый `./test --plan --changed …` выбрал полный прогон. `./test --summary` прошёл 12/12, 192/192 GUT, 57 тестов runner. Сообщения об ошибках в runner.log относятся к имитации отказов лаунчера. Финальный импорт рабочего проекта с изолированным HOME прошёл без ошибок.

`./dev showcase check` прошёл для существующего каталога с предупреждениями у 53 записей. `./dev validate-scene` прошёл для res://scenes/generated/character_yard.tscn и res://scenes/generated/port_district.tscn. Оконный запуск из оболочки завершался SIGABRT, кадры получены через менеджер Godot. Приёмка Showcase для героя не проводилась. Изменения оставлены локально без коммита.
