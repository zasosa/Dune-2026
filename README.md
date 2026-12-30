# Dune-2026
Dune RTS Remake

**Sunrift** is a desert strategy game with its own names, art and maps, made with Godot 4.8.
Installers are under [Releases](https://github.com/zasosa/Dune-2026/releases).

## Folders
- `game/` the Godot project. Open `game/project.godot` in Godot 4.8.
  - `data/catalog.gd` every name, price and strength. Menus read their texts only from here.
  - `sim/` the rules, without pictures. `view/` what you see. `ui/` menus and the sidebar.
  - `data/maps/` what the rules know about each map; `art/ground/` its painted ground, loaded in pieces.
- `art-source/` the original pictures. `tools/make_assets.py` turns them into game sheets, `tools/paint_map.py NAME` paints a map
  from the land described in `tools/maps.py`. `tools/make_voices.py` and `tools/make_music.py` make the voices and the music,
  `tools/take_anim.py` takes in new moving parts
  (Python 3 with numpy, scipy, numba, opencv and Pillow).
- `packaging/` and `.github/workflows/godot.yml` build and test the installers. To publish, raise `packaging/VERSION` and the
  versions in `game/export_presets.cfg`, and put `[release]` in the commit message.

## Why nothing overlaps
`make_assets.py` measures the largest box each unit's picture can fill and the outline of each building. A unit may only
drive to a tile if that box, along the whole way, is free of every other unit and building. A building may only be placed
where its picture covers no other building and all doors stay reachable.

## Tests
    godot --headless --path game --import
    godot --headless --path game -s res://tests/run.gd
