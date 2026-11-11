# AGENTS.md

## Project
Godot **4.7.2** 2D top-down prototype "Contagio". No tests/CI/lint/build pipeline — do not invent them. Naming (nodes, input actions, variables, comments) is in **Spanish**; keep it consistent.

## Run / verify
- No `godot` on PATH. Editor: `C:\Users\varus\Desktop\Godot_v4.7.2-stable_win64.exe`; use `..._console.exe` to see stdout.
- Quick runtime check without the editor: `& "C:\Users\varus\Desktop\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit-after 120`
- After adding/renaming a script with `class_name`, run `--headless --path . --import` once so the global class cache registers it (also imports new assets).
- **`--import`/`--editor` can overwrite hand-edited `.tscn` with the version the editor has in memory** (it silently reverted `juego.tscn` once). Check `git diff` afterwards and re-apply anything lost.
- Ad-hoc behavior tests: write a temporary `extends SceneTree` script and run `--script res://tmp.gd` (connect to `physics_frame` to advance physics, `Input.action_press` to fake input), then delete it.
- Main scene: `escena/juego.tscn`, referenced from `project.godot` by UID `uid://h8dhu7ofqvqk` (not by path).

## Layout
- `escena/juego.tscn` — level. `Nivel1/Entidades` is the y-sorted container for everything that moves/sorts; `Generador` (child of `Nivel1`) spawns the enemies.
- `escena/jugador.tscn` + `jugador.gd` — player `CharacterBody2D`; its `SpriteFrames` are inline in the `.tscn`.
- `escena/enemigo.tscn` + `enemigo.gd` — one generic enemy scene reused by every type. It chases the node in group `jugador`. Animations are **not** inline: each type is a `SpriteFrames` `.tres` in `escena/enemigos/` assigned as a per-instance override (`[node name="AnimatedSprite2D" parent="Nivel1/Entidades/<Enemigo>" index="0"]`) or at runtime by the generator.
- `escena/generador_enemigos.gd` — periodic spawner with `@export` groups `Ritmo` / `Boss` / `Aparicion` on the `Generador` node. Tune the pacing there, not in code.
- `escena/limites.gd` — `class_name Limites`, map bounds shared by player and enemies.
- `escena/arbol1|arbolpeq|arbusto.tscn` — reusable `StaticBody2D` obstacles (`CapsuleShape2D`).
- `graficos/jugador/{Idle,dying,Fighting_pose}` — 8-way sheets; only `Idle` + 4-direction run animations are wired. `dying`/`Fighting_pose` are unused future assets; don't delete.
- `graficos/enemigos/<tipo>/{north,south,east,west}.png` — 4 directions only, 64×64 (sprite scaled to 0.75 in `enemigo.tscn`). A new enemy type = new folder + a `.tres` + an entry in the generator's `tipos`/`pesos`.

## Collision layers (non-obvious)
- **1** = world (trees/bushes), **2** = enemies, **3** = player (`collision_layer = 4`). The player is deliberately off layer 1 so it walks through enemies instead of being blocked.
- Enemies: layer 2, mask 3 → collide with obstacles and each other, never with the player.
- Player: layer 4, mask 1 → obstacles only. Enemy contact is detected by the `DetectorEnemigos` `Area2D` (mask 2), which applies `factor_ralentizacion` (0.7 → 140 px/s, kept above the enemies' 128 so escape is possible).
- Enemies stop at `distancia_contacto` (10 px) from the player to avoid jittering on top of them.
- If you add bodies or change masks, preserve this mapping or the no-blocking/slowdown behavior breaks silently.

## Gotchas
- Map bounds live in `Limites` (`escena/limites.gd`) and must stay in sync with the `Camera2D` limits in `jugador.tscn` — only those two places.
- Enemies are never pre-placed: they are instantiated at runtime (one every 2.5 s at first, ramping down to 0.8 s, boss at 60 s then every 45 s). An empty `Entidades` at start is normal.
- The boss is the same `enemigo.tscn` with `scale = 2` and its own timer; it is excluded from the weighted type draw.
- Add new world entities under `Nivel1/Entidades`; the root and that container are y-sorted, so depth ordering depends on the hierarchy.
- `Roca*` nodes are bare `Sprite2D` without collision; trees/bushes are `StaticBody2D`.
- Input actions: `izquierda`/`derecha`/`arriba`/`abajo` (WASD + arrows). `pausa` is defined but unused.
- `.tscn`/`.tres` are plain text and hand-editable, but keep existing `uid://` and `unique_id=` values intact; moving/renaming assets outside the editor breaks references.
- `.godot/` and `*.import` files are generated — never hand-edit them; `.godot/` is git-ignored.
- Pixel art: nearest-neighbor filtering and no mipmaps in imports. Don't change filtering.
