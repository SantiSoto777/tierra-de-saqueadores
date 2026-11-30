# Herramientas del proyecto

Todos los scripts se ejecutan desde la raíz del proyecto:

```
Godot_v4.2.2-stable_win64_console.exe --headless --path <proyecto> --script res://tools/<script>.gd [-- <argumentos>]
```

Los que hacen capturas necesitan ventana (quitar `--headless`) y reciben un directorio de salida.

## Estructura del proyecto

```
addons/     plugins activos (ProCam2D, simple_health_bar, adbox, minimap, lantern)
assets/     ilustraciones, packs originales, mapas y recursos de arte/audio
data/       recursos de misiones (.tres)
scenes/     escenas jugables y de UI
scripts/    lógica del juego
shaders/    shaders y ruido
tools/      generadores, pruebas y documentación
```

- Los packs originales descargados viven en `assets/` con sus licencias; no se duplican en la raíz.
- No hay carpetas vacías: se eliminaron las residuales de los packs y los restos de caché de Python.
- `.godot/` es caché generada por el editor; no se edita a mano.

## Generación de mapas (vigente)

Los tres mapas del mundo se generan a partir de las ilustraciones de `assets/maps/`:

1. `make_map_fx_assets.gd` — recorta los tiles y crea las máscaras de agua (`*_tiles.json`, `*_agua.png`, `*_atlas.png`). Solo hace falta si cambian las ilustraciones; después hay que reimportar en el editor.
2. `build_ref_maps.gd` — regenera `scenes/Exterior.tscn`, `scenes/Castillo.tscn` y `scenes/Desierto.tscn` (suelo, agua animada, colisiones, salidas, NPCs, enemigos, objetos, luces, HUD). **Sobrescribe las tres escenas**. Admite un segundo argumento para generar solo un mapa: `-- <dir_debug> <Exterior|Castillo|Desierto>`.
3. `build_dungeon.gd` — regenera `scenes/Mundo.tscn` (mazmorra modular). Para los skins: `apply_mundo_skins.gd`.
4. `build_depth_masks.gd` — calcula las máscaras de profundidad de `assets/depth/` (solo lectura de las escenas).

## Generación de personajes e interfaz

- `build_lpc_skins.gd` → skins LPC en `assets/lpc/skins/`.
- `build_animal_skins.gd` → skins de animales en `assets/animales/skins/`.
- `build_shield_layers.gd`, `make_hand_icons.gd`, `make_accessory_icons.gd`, `make_bubble_texture.gd`, `make_excalibur_art.gd` → recursos de UI/objetos.

## Pruebas

| Script | Qué comprueba |
|---|---|
| `test_ref_maps.gd` | Carga de los tres mapas y las seis transiciones entre escenas. Con ventana. |
| `test_aldea.gd` | Herrero, forja, mejoras, misiones e inventario de la aldea. |
| `test_desierto.gd` | Seis misiones del desierto, portal, mochila y dragón. Con ventana. |
| `test_castle_quests.gd` | Puerta sellada, misiones del castillo, portal y reaparición. Con ventana. |
| `verify_dungeon.gd` | Colisiones, NPCs, enemigos y pasajes de `Mundo.tscn`. |
| `test_dificultad.gd`, `test_input.gd`, `test_manos.gd`, `test_excalibur.gd`, `test_profundidad.gd` | Sistemas de juego. |

## Utilidades

- `import_map_refs.gd` — importa ilustraciones de referencia a `assets/maps/`.
- `ref_crop.gd` — recorta con cuadrícula para medir coordenadas.
- `dump_layout.gd` / `dump_collision.gd` — vuelcas de nodos y colisiones para revisar un mapa.
- `kenney_map_kit.gd` / `pixel_clean.gd` — bibliotecas compartidas por los generadores.

> El antiguo enfoque de mapas con tiles Kenney/TinyWorld/Sunfield Road fue retirado: sus generadores, TileSets y escenas ya no forman parte del proyecto.
