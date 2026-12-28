# CHAR-37 · Переключатели камеры и интеграция в район

P1 · M · [Epic](EPIC.md) · [Дизайн камеры](DESIGN.md#adaptive-camera--driving-camera) · [Очередь](../INDEX.md#b1-char)

```json backlog
{
  "id": "CHAR-37",
  "status": "Done",
  "role": "world",
  "depends_on": [
    "CHAR-36"
  ],
  "paths": {
    "primary": [
      "scripts/world.gd",
      "scripts/presentation",
      "scripts/core/input_bindings.gd",
      "scripts/testing",
      "resources",
      "tests/unit",
      "tests/integration"
    ],
    "related": [
      "scripts/player.gd",
      "scripts/car.gd",
      "scripts/minimap.gd",
      "scripts/crosshair.gd",
      "tests/pistol_smoke.gd",
      "tools/run_tests.py",
      "scenes/main.tscn",
      "scenes/tests/character_lab.tscn"
    ],
    "protected": [
      "scripts/pistol.gd",
      "scripts/police.gd",
      "scripts/core/economy_rules.gd",
      "scenes/demo",
      "ART_DIRECTION.md",
      "scripts/car.gd",
      "scripts/missions.gd",
      "scripts/enemy.gd"
    ]
  },
  "context": [
    "docs/backlog/B1-CHAR/DESIGN.md#adaptive-camera--driving-camera"
  ],
  "verification": {
    "suites": [
      "input",
      "pistol",
      "combat",
      "driving",
      "missions",
      "visual",
      "ambient_session"
    ],
    "references": [
      "docs/backlog/B1-CHAR/EPIC.md#приёмка",
      "TESTING.md#одна-команда"
    ]
  }
}
```

**Результат.** Все три режима и регулируемые параметры доступны на ходу в character_lab и прежнем World (main/District Playground), без перезапуска и изменения исходников.

**Границы и требования.** Подключить того же помощника к World.update_camera; сохранить camera/camera_position/update_camera, пути сцен, физические параметры и свет. Профиль Resource/конфиг с валидируемыми диапазонами, восстановлением эталона и временным UI; обычный старт Static/lead off до O21. Возможны свободные C/K (проверить InputMap и scene handlers, уважать custom mapping); меню управления не пропускает ввод в gameplay, использует существующие modal/pause правила, не требует F6. Q/E не назначать: E занят миссиями/машиной, Q/E в Asset Playground локальны; отдельное ручное вращение обсуждать только при необходимости. При смене режима/актора сохранять непрерывность; pause/dead/arrested/modal замораживают состояние; reset/restore/next_turn переустанавливают центр, очищают накопители, сохраняют режим текущего запуска. Fade от фактической камеры к актору, не к look-ahead; старые фасады восстанавливаются, мини-карта world-fixed, баланс и checkpoint без новых ключей. Не добавлять новых оружия, акторов, сцен города или Framework.

**Приёмка.** Смена режимов/уровней lead на ходу в обеих средах, корректный откат к Static без сдвига параметров ракурса; прицел и выстрел совпадают под вращением, ввод Car и E/missions не меняются. Переключение, UI/пауза и отказ выхода не стреляют/не открывают миссию и не создают вторую камеру. Несколько фасадов в разных направлениях корректно fade/unfade, восстановление из старого checkpoint не оставляет прошлый lead/yaw/fade. Default по-прежнему Static.

**Проверки.** Интеграции Camera/Player/World, режимы и валидатор настроек, repeated InputMap, UI input capture и конфликт E, pause/restore/next turn/death/arrested, несколько смен акторов и отказ выхода, луч и реальный выстрел под 90/180/270°, multi-facade в районе и восстановление opacity, north-fixed minimap, тест визуального контракта/старых checkpoint. Сверить действующие smoke (delivery/capture/defense, полиция, district). `./test --suite input --suite pistol --suite combat --suite driving --suite missions --suite visual --suite ambient_session`; полный `./test`.

**Вручную.** Сравнить в character_lab и District Playground, проверить переключение без рестарта, настройки в окне, курсор у фасадов и при стрельбе. Подготовить воспроизводимый маршрут и стартовые пресеты для Ккам. Не утверждать режим самостоятельно.

## Реализовано и проверено

- World и Character Lab используют один экземпляр `CameraFollow` на сессию; World сохраняет публичные camera/camera_position/update_camera, прежний центр, offset/FOV и отдельный луч fade к фактическому актору. Вращение обновляется после физики Player/Car; экранный WASD использует применённую камеру, прицел/выстрел — прежний raycast.
- `resources/camera/default.tres` + `camera_profile.gd`: отдельный профиль на запуск, валидируемые диапазоны сглаживания, rate, deadband, подтверждения, порогов, поправки скорости и lead. Ни режим, ни настройки не записываются в checkpoint.
- C — режим, K — временное окно настроек, H — lead, -/= — время. K при открытии замораживает физику/камеру, снимает запрос выстрела; E/ЛКМ/миссии не обрабатываются. Esc/K/«Продолжить» закрывают окно, удержанный WASD нужно отпустить. Кнопка «Исходный Static» восстанавливает эталонный профиль, плавный возврат кадра после продолжения. InputMap не заменяет пользовательские camera mappings и не занимает конфликтующие игровые клавиши, Q/E не менялись.
- Reset/restore/next_turn сохраняют текущий экспериментальный режим/настройки, очищают lead и накопители, пешком yaw=0, в occupied — heading кузова (Static=0). Материалы, сцены района, мини-карта, модель, оружие, физика машины и форматы checkpoint неизменны.

**Фактические проверки.** Объединённый `./test --plan --changed` со всеми изменёнными кодовыми путями и семью suite выбрал полный набор (World, runner — консервативный fallback). Первый целевой проход обнаружил конфликт H/C со встроенными UI shortcut и ошибки двух новых тестовых скриптов; исправлены и перепроверены.
- `./test --suite input --suite pistol --suite combat --suite driving --suite missions --suite visual --suite ambient_session --summary` — 11/11 PASS, 90 GUT, 0 групп ошибок.
- `./test --summary` — 12/12 PASS, 183/183 GUT, 57 Python, 0 групп ошибок. Обе успешные проверки в изолированной копии с временным CA (ENV-01).
- Семь новых GUT-проверок: независимый профиль и валидация, custom mapping, настройки обеих сред, выстрел в 90/180/270° и north-fixed minimap, реальный Car/отказ выхода и Hybrid, fade двух фасадов при повороте и очистка restore. Расширены проверки заморозки ambient и next_turn.
- `./dev backlog check` — 76 карточек, 0 ошибок; `git diff --check` и `git diff --cached --check` — код 0. Commit/push не выполнялись (.git только чтение).

**Ограничения.** Оконный плейтест и визуальная оценка не выполнялись. Static/lead off остаётся default; все экспериментальные параметры и Hybrid не утверждены владельцем. CHAR-38 Ready, O21 открыт.
