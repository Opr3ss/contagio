# AGENTS.md

## Project
Godot **4.7.2** 2D top-down prototype named "Contagio". One level, one script, no tests/CI/lint/build pipeline — do not invent such commands. Naming (nodes, input actions, variables, comments) is in **Spanish**; keep it consistent.

## Run / verify
- No `godot` on PATH. On this machine the editor is `C:\Users\varus\Desktop\Godot_v4.7.2-stable_win64.exe` (console variant `..._console.exe` for stdout).
- Headless parse/import check: `& "C:\Users\varus\Desktop\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit`
- Main scene: `escena/juego.tscn`, set in `project.godot` by UID `uid://h8dhu7ofqvqk` (not by path).

## Layout
- `escena/juego.tscn` — level: `Mapa` background, `Nivel1/Entidades` y-sorted container for everything that moves/sorts.
- `escena/jugador.tscn` + `jugador.gd` — `CharacterBody2D`; all `SpriteFrames` animations are defined inline in the `.tscn`, not in separate files.
- `escena/arbol1|arbolpeq|arbusto.tscn` — reusable `StaticBody2D` obstacles (`CapsuleShape2D`).
- `graficos/jugador/{Idle,dying,Fighting_pose}` — 8-way rotation sheets; only `Idle` + 4-direction run animations are wired up. `dying`/`Fighting_pose` are unused but intentional future assets; don't delete.

## Gotchas
- Map bounds are duplicated and must be kept in sync: `LIMITE_*` constants in `jugador.gd` (movement clamp) and `Camera2D` limits in `jugador.tscn`.
- Add new world entities under `Nivel1/Entidades`; the root and that container have `y_sort_enabled`, so depth ordering depends on this hierarchy.
- `Roca*` nodes are bare `Sprite2D` without collision; trees/bushes are `StaticBody2D` with collision.
- Input actions: `izquierda`/`derecha`/`arriba`/`abajo` (WASD + arrows). `pausa` is defined but unused.
- Edit `.tscn` files in the Godot editor. Nodes carry `unique_id=` and resources are referenced by `uid://`; moving/renaming assets outside the editor breaks those references.
- `.godot/` and `*.import` files are generated — never hand-edit them; `.godot/` is git-ignored.
- Pixel art: nearest-neighbor filtering by default and imports have no mipmaps. Don't change filtering.
