# Hero Sedan — редактируемый источник

`hero_sedan.blend` — самостоятельная сцена Blender с упакованными текстурами, открывается обычным File → Open. Система координат: метры, Z вверх, нос +Y, origin в центре на поверхности. В игре нос −Z. Меши раздельны для редактирования (кузов, кабина, фасции, бамперы/зеркала и четыре пары колесо/колпак). Экспорт сохраняет четыре независимых узла колёс `FrontLeft`/`FrontRight` и `RearLeft`/`RearRight` при неизменных 774 треугольниках и трёх общих материалах; имена шин и колпаков `Tire ±1 0/1` / `Hubcap ±1 0/1` не переименовывать. В Blender материалы используют узлы Image Texture × цвет атрибута Tint, который соответствует Godot vertex tint. Не менять глобальные текстуры проекта.

Экспорт конкретного ассета после ручного редактирования: из корня проекта в Terminal, при наличии установленных Blender и Godot. Сначала сохранить `.blend`, применить нужные модификаторы, оставить по одному материалу на меш, UVMap и Tint на всех деталях. При редактировании локальной фасции сохранить также `assets/models/hero_sedan/fascia.png`.

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b art_source/vehicles/hero_sedan.blend --python art_source/vehicles/export_hero_sedan.py
cp art_source/vehicles/export_hero_sedan.gd .toolkit-cache/hero-sedan/export.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://.toolkit-cache/hero-sedan/export.gd
./dev build res://resources/toolkit/examples/hero_sedan_comparison.json res://scenes/generated/hero_sedan_comparison.tscn
./dev showcase check
./dev validate-scene res://scenes/generated/hero_sedan_comparison.tscn
./dev showcase review --id hero_sedan
```

При изменении геометрии сверить каталог, коллайдер, UV, бюджет и тест `test_hero_sedan_native_visual_contract`; не обновлять коллайдеры существующих моделей. Код `create_hero_sedan.py` — сохранённый рецепт исходной геометрии (не запускать поверх редактируемой сцены/файла; он создаёт новый source и пишет исходник). Использовать обычный экспорт существующего `.blend`, чтобы не потерять художественные правки. Технические параметры, ограничения рендера и приёмка — [TOOLKIT.md](../../TOOLKIT.md#кандидат-стартового-седана-hero_sedan-23122026).
