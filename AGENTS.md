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
- `escena/juego.tscn` — level. `Nivel1/Entidades` is the y-sorted container for everything that moves/sorts; `Nivel1/Decoracion` (declared before it) holds sprites that must always draw behind the entities; `Generador` (child of `Nivel1`) spawns the enemies into `Entidades` via its `contenedor_ruta` export (`../Entidades`).
- `escena/jugador.tscn` + `jugador.gd` — player `CharacterBody2D`; its `SpriteFrames` are inline in the `.tscn`. Animations are `idle` + `mover_{der,izq,arriba,abajo}`.
- `escena/enemigo.tscn` + `enemigo.gd` — one generic enemy scene (`class_name Enemigo`) reused by every type. It chases the node in group `jugador`. Animations are **not** inline: each type is a `SpriteFrames` `.tres` in `escena/enemigos/` assigned as a per-instance override (`[node name="AnimatedSprite2D" parent="Nivel1/Entidades/<Enemigo>" index="0"]`) or at runtime by `generador_enemigos.gd` through `Enemigo.configurar(frames, escala, vida_maxima, dano)`. Use that instead of reaching into `AnimatedSprite2D` from outside.
- `escena/animaciones.gd` — `class_name Animaciones`. Single place for the direction → animation name mapping (`de_direccion()`) and for `reproducir()`, which only calls `play()` when the animation actually changes. Player and enemies both use it; don't duplicate the `if/elif` chains in `_physics_process`.
- `escena/generador_enemigos.gd` — periodic spawner with `@export` groups `Tipos` / `Ritmo` / `Boss` / `Aparicion` on the `Generador` node. Tune the pacing there, not in code. `vidas` and `danos` are parallel to `tipos`/`pesos`; `vida_boss`/`dano_boss` control the boss.
- `escena/vida.gd` — `class_name Vida`, shared HP node added as a child of player and enemies. `recibir(cantidad)` returns `false` while dead or during i-frames; emits `cambio`, `golpeada`, `murio`. `invulnerabilidad` defaults to `0` (no i-frames) for both player and enemies; the player's blink is only visual feedback.
- `escena/barra_vida.gd` — `class_name BarraVida`, small `Node2D` bar drawn with `_draw()` and `top_level = true` so the boss's 6× scale doesn't deform it. Hidden until the enemy takes its first damage.
- `escena/proyectil.tscn` + `proyectil.gd` — `class_name Proyectil`, syringe `Area2D` (mask 3 = world + enemies) auto-fired by the player at the nearest enemy within `alcance_disparo`; falls back to the last facing direction. It aims at `Enemigo.centro_colision()` (the `CollisionShape2D`, offset +12 y and scaled on the boss), not at the sprite origin, and spawns only 6 px from the player: spawning at 18 px made it appear past a touching enemy. Hit detection is an `intersect_shape` query with the projectile's own shape every physics frame (mask 2), because `body_entered` can miss when it spawns already overlapping a thin/offset hitbox; `body_entered` still stops it against trees.
- `escena/hud.tscn` + `hud.gd` — `CanvasLayer` with the big player health bar at the bottom and the Game Over overlay. `process_mode = 3` so it can restart while the tree is paused. The bar fill is green above 50%, orange at/below 50% and red at/below 20% (`color_alto`/`color_medio`/`color_bajo` exports).
- `escena/limites.gd` — `class_name Limites`. `IZQUIERDA/DERECHA/ARRIBA/ABAJO` = playable area; `CAMARA_*` = camera limits. `limitar()`, `contiene()` and `aplicar_limites_camara()` are static helpers used by player, enemies and the spawner.
- `escena/arbol1|arbolpeq|arbusto.tscn` — reusable `StaticBody2D` obstacles (`CapsuleShape2D`). `arbusto.tscn` is a **single** `Sprite2D` using the pre-composed `graficos/objetos/arbusto.png` (93×151, `centered = false`, origin at its top-left corner offset), not the 24 stacked tiles it used to have.
- `graficos/jugador/{Idle,dying,Fighting_pose}` — 8-way sheets; only `Idle` + 4-direction run animations are wired. `dying`/`Fighting_pose` are unused future assets; don't delete.
- `graficos/enemigos/<tipo>/{north,south,east,west}.png` — 4 directions only, 64×64 (sprite scaled to 0.75 in `enemigo.tscn`). A new enemy type = new folder + a `.tres` + an entry in the generator's `tipos`/`pesos`.

## Collision layers (non-obvious)
- **1** = world (trees/bushes), **2** = enemies, **3** = player (`collision_layer = 4`, set on the instance in `juego.tscn`, not in `jugador.tscn`). The player is deliberately off layer 1 so it walks through enemies instead of being blocked.
- Enemies: layer 2, mask 1 → they only collide with obstacles, **not with each other** (mask used to be 3). Enemy-vs-enemy crowd control is done in code instead: every enemy joins the `enemigos` group and `_separacion()` pushes it apart from its neighbours (soft separation, tuned by `RADIO_SEPARACION`/`FUERZA_SEPARACION`/`SOLAPE_TOLERADO`), so they filter past each other instead of queueing behind the one in front.
- Player: layer 4, mask 1 → obstacles only. Enemy contact is detected by the `DetectorEnemigos` `Area2D` (mask 2), which keeps a counter (`enemigos_en_contacto`) from `body_entered`/`body_exited` and applies `factor_ralentizacion` (0.8 → 160 px/s, kept above the enemies' 128 so escape is possible). The melee `Golpe` `Area2D` (mask 2) is enabled for 0.1 s per swing; the auto-fired syringe (`Proyectil`) uses mask 3 (world + enemies) and frees itself on the first hit.
- Enemies stop at `distancia_contacto` (10 px) from the player to avoid jittering on top of them. Scaled-up enemies (the boss, `escala_boss` in the generator) ignore that export and stop when the visible edge of their sprite touches the player's (`_distancia_contacto()` in `enemigo.gd`, which reads the PNG's used rect and subtracts `PENETRACION`). They attack within `_distancia_contacto() + MARGEN_ATAQUE` (10 px extra). The attack timer (`_tiempo_ataque`) charges continuously, even while out of range, and starts full in `_ready()`, so the first hit lands immediately when the enemy enters range; it then resets and recharges every `intervalo_ataque` (1.5 s).
- If you add bodies or change masks, preserve this mapping or the no-blocking/slowdown behavior breaks silently.

## Gotchas
- Map bounds live **only** in `Limites` (`escena/limites.gd`): the playable area (`IZQUIERDA`… `ABAJO`) and the camera limits (`CAMARA_*`, which follow the map edges). The `Camera2D` no longer stores numbers in `jugador.tscn`; `jugador.gd` calls `Limites.aplicar_limites_camara()` in `_ready()`. Change the numbers in `Limites` and nothing else.
- Enemies are never pre-placed: they are instantiated at runtime (one every 2.5 s at first, ramping down to 0.8 s, boss at 60 s then every 45 s). An empty `Entidades` at start is normal.
- Spawn points are the perimeter of the camera's visible rect (plus `margen_fuera_pantalla`) computed from `get_canvas_transform()`, so they account for window stretch and zoom. Points that fall outside `Limites` are rejected and the opposite side is tried; if all 10 attempts fail the spawn is skipped that tick (normal when the player is pinned in a corner).
- The boss is the same `enemigo.tscn` with `scale = 2` and its own timer; it is excluded from the weighted type draw.
- Add new world entities under `Nivel1/Entidades`; the root and that container are y-sorted, so depth ordering depends on the hierarchy. Decor that must **never** occlude entities (rocks, floor details) goes under `Nivel1/Decoracion`, which is declared before `Entidades` so it always draws behind everything that y-sorts.
- `Decoracion/Roca*` nodes are bare `Sprite2D` without collision; trees/bushes are `StaticBody2D` and stay in `Entidades` so the player can walk behind them.
- Input actions: `izquierda`/`derecha`/`arriba`/`abajo` (WASD + arrows), `atacar` (Space + left click). `pausa` is defined but unused.
- `.tscn`/`.tres` are plain text and hand-editable, but keep existing `uid://` and `unique_id=` values intact; moving/renaming assets outside the editor breaks references.
- A node-typed `@export var x: Node2D` written by hand in a `.tscn` as `x = NodePath("...")` is **not** resolved on instantiate (it stays `null`). Use `@export_node_path("Node2D")` and `get_node_or_null()` instead — that's what the generator does with `contenedor_ruta`.
- `Vida` is a plain `Node` child; connect to `cambio`/`murio` after `_ready`. `Enemigo.configurar()` runs before `add_child()` (so `@onready` vars are still null): use `$Vida`/`$BarraVida` there, as the generator does.
- The enemy health bar is a `top_level` `Node2D` that follows its parent in `_process`; don't parent it to `AnimatedSprite2D` or the boss's 6× scale will stretch it.
- On player death the HUD waits 0.5 s (player fade), then pauses the tree and shows the overlay; restart with `ui_accept`.
- Scene scales are uniform (X == Y): map 1.2, `arbol1` 3.5, `arbolpeq` 1.5, `Roca1` 1.5. They are not integers because that would change the art size, but keep both axes equal when touching them.
- `.godot/` and `*.import` files are generated — never hand-edit them; `.godot/` is git-ignored.
- Pixel art: nearest-neighbor filtering and no mipmaps in imports. Don't change filtering.
