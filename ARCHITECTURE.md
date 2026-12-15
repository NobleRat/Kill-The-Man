# Kill The Humans — architecture review

Reviewed 15 December 2026 against `ef26f45` with Godot 4.7.2. This describes the running project. [ROADMAP.md](ROADMAP.md) covers proposed changes.

**Keep the player and encounter systems. Add a world lifecycle before building more levels.** Both playable scenes are self-contained. Each creates a new player with full health, its own camera and HUD, and a fresh enemy population. No object currently remembers where the player entered, what they earned or what changed in another room. This is the main obstacle to a full Metroidvania.

## What runs

[project.godot](project.godot) names the application `Shadow`, selects Godot 4.7 Forward Plus with D3D12 on Windows, enables physics interpolation and uses canvas-item stretching with an expanding aspect. The one autoload is [Effects](effects/effects.gd). The startup scene is [test_level.tscn](levels/test_level.tscn).

```text
SceneTree root
├── Effects                       persists across scene reloads
└── TestLevel                     levels/level.gd
    ├── Sky, FarLayer, MidLayer   gradient and repeating parallax
    ├── Blocks                    nine instances of world/block.tscn
    ├── Enemies                   four patrol, two melee, two ranged, one heavy
    └── Player                    player/player.tscn
        ├── CollisionShape2D      feet at the player origin
        ├── Visual                shared flash material for this instance
        │   ├── Sword             Blade and Hitbox/CollisionShape2D
        │   └── Body              animated Sprite2D
        ├── Camera2D              smoothed, 156 px above feet
        └── HUD/HealthDisplay     CanvasLayer and Control
```

| Scene | Authoring model | Important details |
| --- | --- | --- |
| [TestLevel](levels/test_level.tscn) | [Block](world/block.tscn) instances use an [editor tool script](world/block.gd) to synchronize drawing and a scene-local rectangle collider. | Spawn `(0, 480)`. The floor ends at x = 2400 and resumes at 2550. Enemy instances override some health, damage and patrol values. |
| [TileLevel](levels/tile_level.tscn) | Separate playable scene using [Background](levels/background.tscn), a `TileMapLayer` and [grey_tiles.tres](world/tiles/grey_tiles.tres). | Spawn `(64, 480)`, one patrol enemy. Of 679 painted cells, 667 use solid tiles and 12 use one-way tops. Tiles are 32 px square. |
| [node_2d.tscn](node_2d.tscn) | Empty Node2D. | No startup or gameplay reference found. |

The levels share [level.gd](levels/level.gd), which only handles restart. TestLevel embeds a backdrop also represented in Background. Neither level connects to the other. Keep TestLevel as a reference for movement and encounters. TileLevel provides a working basis for hand-painted rooms.

## Player and controls

[Player](player/player.gd) is a `CharacterBody2D`. On ready it joins the `player` group, caches its global spawn, initializes 100 HP, updates the [health display](player/health_display.gd) and connects two Sword signals. The [scene](player/player.tscn) places the 42 × 96 body collider at `(0, -48)`. The 1.5× model scale belongs to Visual. Facing, stretch and skew also transform the attack area under Visual. The body collider stays fixed.

| Action | Binding | Current behavior |
| --- | --- | --- |
| `move_left`, `move_right` | A/D or Left/Right | Accelerates to 330 px/s. Air control scales acceleration and friction by 0.65. |
| `jump` | Space, W or Up | 100 ms coyote time, 120 ms press buffer, early release cuts ascent, held input auto-jumps on landing. One air jump refreshes dash cooldown. Near-simultaneous presses are filtered. |
| `dash` | Shift | 900 px/s horizontally for a configured 160 ms, 300 ms cooldown, 150 ms buffer, 200 ms invulnerability. Can repeat in air after cooldown. Wall contact or a valid jump ends it. |
| `attack` | J or left click | Both use cursor aim. Input can queue during a lock. Windup and active phases restrict running and dash start. Recovery allows a dash. |
| `restart` | R | Reloads the current scene. |

Jump presses and restart arrive through `_unhandled_input`. Movement, held/released jump, attack and dash also use global input polling. A future menu or transition must account for both paths.

**Physics order matters.** [Player lines 166–197](player/player.gd#L166) queue attack input, tick protection and stun timers, handle dash and attack locking, apply gravity outside dash, process jump and run, then call `move_and_slide()`. Wall cancellation, pose, blinking and the fall check follow. Sword and Body run their own physics callbacks. Starting a dash refreshes the pose immediately so the first afterimage captures it.

### Traversal measurements for room design

In a headless run at 60 physics ticks/s, the player ran right at full speed on level ground near the start of TestLevel. Distances below track the player origin. Actual reach depends on approach speed, input timing and terrain.

| Input | Peak rise | Horizontal travel |
| --- | ---: | ---: |
| Jump held to apex | ≈206 px | ≈226 px to same-height landing |
| Second jump near first apex | ≈374 px | ≈374 px to same-height landing |
| Unobstructed dash | 0 px | 150 px during 10 active ticks |

A 150 px gap like the TestLevel pit is within a running single jump. Allow room for takeoff, head clearance and landing. Test intended gates with coyote time, repeated air dashes and the air-jump refresh before treating geometry as a progression lock.

## Combat and presentation

[Sword](player/sword.gd) owns `READY → WINDUP → ACTIVE → RECOVERY`. It samples aim at swing start, emits `turn_requested` for facing and `swing_started` for the grounded lunge. The blade animates through an arc while the hit area holds the chosen aim. Active checks query overlapping bodies and areas and remember targets already hit this swing. `hit_landed` has no current subscriber.

| Swing | Windup | Active | Recovery | Damage |
| --- | ---: | ---: | ---: | ---: |
| First and second | 60 ms | 80 ms | 220 ms | 1 each |
| Third | 240 ms | 80 ms | 220 ms | 2 |

The input buffer lasts 200 ms. Chaining opens 80 ms into recovery and expires 400 ms after active ends. Damage, death and fall recovery cancel the combo.

[Body](player/combo_visual.gd) reads movement state and Sword's animation frame. Priority is dash, attack, airborne pose, landing or dash recovery, then walking or idle. The hand anchors move Blade independently of Hitbox. Walking uses 12 full-body poses over 210 px of actual horizontal travel. The [walk shader](player/walk_interpolation.gdshader) uses `player/art/walk_motion.res` and interpolates neighboring poses. Idle uses eight flame frames. The older [walk rig](player/walk_rig.gd) and `player/body.png` are outside the live scene path. [WALK-INTERPOLATION-README.md](WALK-INTERPOLATION-README.md) describes the current approach. Earlier walk notes describe superseded revisions.

[Effects](effects/effects.gd) slows global time to 0.05 for hitstop, keeps the latest real-time expiry and restores 1.0. It also writes the active camera offset each frame. The [flash shader](effects/flash.gdshader) handles tint and hit feedback. Walking copies these parameters to its own material. [Afterimages](effects/afterimage.gd) fade as player siblings. Dust, jump puffs, hit sparks and death bursts use [self-freeing particles](effects/one_shot_particles.gd).

### Collision and enemy contracts

Values below are bit masks. The three named layers are world (1), player (2) and enemies (4).

| Object | Layer | Mask | Interaction |
| --- | ---: | ---: | --- |
| Block / tile terrain | 1 | 1 / 0 | Solid surfaces and tile one-way tops |
| Player / enemy bodies | 2 / 4 | 1 | Move against terrain. Contact alone causes no damage. |
| Player attack area | 0 | 4 | Enemy bodies and projectile areas |
| Melee and heavy attack areas | 0 | 2 | Player body |
| [Projectile](enemies/projectile.gd) | 4 | 3 | World and player. Can be destroyed by a player attack. |

[Enemy](enemies/enemy.gd) provides patrol, forward floor rays, gravity, stun, health bars, damage feedback and death. Derived scripts override behavior while their scenes separately define expected child paths. Detection uses axis distances to the first cached member of the `player` group. Chase retention uses horizontal distance even when the player moves vertically.

| Actor | Behavior | Hit response |
| --- | --- | --- |
| Base | Patrols and turns at walls, ledges and patrol limits. | Knockback and stun, no attack. |
| [Melee](enemies/melee_enemy.gd) | Chases, telegraphs, lunges, checks overlap until a hit succeeds, recovers. | Hit interrupts its attack. |
| [Ranged](enemies/ranged_enemy.gd) | Maintains distance, winds up and spawns a projectile under its parent. | Hit interrupts charge and resets shot delay. |
| [Heavy](enemies/heavy_enemy.gd) | Telegraphs a forward zone and checks it once at impact. | Ordinary hits do not interrupt. Strong knockback can push it. |

The common call is `take_hit(damage, direction, knockback)`. Player returns a boolean, rejecting hits while dead or protected. Enemies and projectiles return void. Enemy attacks depend on that boolean. Sword checks method presence and emits hit feedback without checking acceptance. This distinction matters when introducing shields, breakables or environmental hazards.

On an [accepted hit](player/player.gd#L389), Player updates the HUD, flashes, cancels the combo and applies knockback. The 250 ms stun blocks running, dashing and attack starts. Jump handling still runs during stun. Damage protection lasts 800 ms and uses a separate timer from dash protection. In isolated encounters the default melee, ranged and heavy attacks removed 15, 20 and 40 HP respectively. An immediate second hit was rejected in each case.

## State lifetime

| Event | What survives | What resets |
| --- | --- | --- |
| Player falls below global y = 1300 | Same player, HP, enemies and level. Some timers and input buffers continue. | [Respawn](player/player.gd#L443) cancels the attack, resets movement animation, ends any dash, restores the initial position, zeroes velocity and resets physics interpolation. |
| Player reaches zero HP | Effects autoload | [Death](player/player.gd#L414) locks attacks and reloads the entire scene after 0.8 real seconds. The player and enemies start fresh. |
| R pressed | Effects autoload | [Level](levels/level.gd#L5) immediately requests a full reload. |
| Enemy dies or falls | Rest of this scene | Death disables collision and frees the enemy after feedback. Falling past its own global limit frees it directly. Neither records a defeat beyond the scene. |

## Findings in priority order

### Reproduced in TestLevel

1. **High — the player can return off-screen.** Fall through the gap near x = 2475. At the first return to `(0, 480)`, the smoothed camera center was still near `(2267, 992)` in a 60 Hz probe. [Player](player/player.gd#L443) resets interpolation but leaves [camera smoothing](player/player.tscn#L62) active. Snap smoothing after placement and check that the first controllable frame shows the player.
2. **High — a released jump crosses the fall reset.** Fall in the same gap, spend the air jump, then tap and release jump just above the limit, near y = 1265. About 87 ms remained in the [jump buffer](player/player.gd#L216) on return. Four ticks later the player was at y ≈ 416 with jump released. Without the tap they stayed at 480. This also happened with auto-jump disabled. Clear pending movement requests at teleport and test held input separately from released presses.

### Reproduced in isolated fixtures

3. **Decide before authoring adjacent encounters — damage crosses solid partitions.** With a 32 px thick, 320 px tall Block between actors on the same floor, melee and heavy attacks reduced HP from 100 to 85 and 60 respectively in separate trials. A horizontal player attack reduced a stationary patrol target from 5 to 4. The ranged shot stopped. [Melee](enemies/melee_enemy.gd#L141), [heavy](enemies/heavy_enemy.gd#L163) and [Sword](player/sword.gd#L204) query overlaps without terrain occlusion. Decide which attacks should cross walls and one-way platforms before changing reach or targeting.
4. **Medium — player particles assume an untransformed parent.** [Player](player/player.gd#L368) assigns global coordinates to local position before parenting. Under a translated parent at `(250, 100)`, a puff for a player at `(340, 240)` appeared at `(590, 340)`. Current level roots hide this. [Enemy](enemies/enemy.gd#L194) already converts with `to_local()`.

### Architectural risks and maintenance costs

| Priority | Constraint | Consequence and smallest useful response |
| --- | --- | --- |
| Before connecting rooms | Player owns spawn, death reload, HUD and camera. Level also reloads. Both actor types use absolute fall limits. | A room swap can refill HP or return to an old spawn. Give one owner responsibility for travel, room bounds and recovery. Keep one player group member. |
| Before adding progression | No room IDs, entry markers, checkpoint, unlock record, visited map, persistent entity flags or save format. Dash and the air jump are available by default. | Separate durable world facts from live nodes. Prove one return route and a save round trip before scaling content. |
| Before adding camera modes or pause | [Effects](effects/effects.gd#L35) zeroes idle camera offset and restores time scale to 1.0. A test offset of 30 px vanished on the next update. | Compose shake with the camera's base framing. Define ownership of pause and slow motion before adding more writers. |
| As actors expand | Body reads private Player fields, Blade has two writers, and enemy scripts rely on repeated scene paths and cached targets. Ranged windup assumes its target remains valid. | Keep the existing timing. Test scene contracts and unload old actors before invalidating targets. Introduce narrow accessors or signals where a second consumer needs them. |
| During content production | Background, health bar subtrees and parts of the enemy state loops repeat. Historical setup notes disagree. | Reuse Background for new rooms. Consolidate shared pieces when a change needs duplicating. Preserve legacy assets until their status is decided. |

## Verification baseline

An isolated Godot 4.7.2 environment imported a fresh Git archive of `ef26f45`. Both playable scenes completed 300 headless frames at fixed 60 fps. All five test scripts reported zero failures.

| Test | Coverage |
| --- | --- |
| [test_combo.gd](tests/test_combo.gd) | Phases, pose anchors, buffering, cancellation and one two-damage finisher against a synthetic physics target |
| [test_movement.gd](tests/test_movement.gd) | Collider, facing, jump, dash, recovery and pose reset |
| [test_smooth_walk.gd](tests/test_smooth_walk.gd) | Full-body frames, afterimage texture and atlas transitions |
| [test_walk_idle.gd](tests/test_walk_idle.gd) | Gait by distance, wall contact, idle, pose priority and grip |
| [test_walk_interpolation.gd](tests/test_walk_interpolation.gd) | Motion texture dimensions, material parameters and continuity across the loop |

To repeat from the repository root in PowerShell, set `$godot` to the Godot 4.7.2 console executable. The commands keep separate logs in a temporary directory so the tests do not rotate the game's normal logs.

```powershell
$logs = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $logs | Out-Null
& $godot --headless --path . --log-file "$logs/import.log" --import
if ($LASTEXITCODE) { throw 'Import failed' }
foreach ($test in Get-ChildItem -LiteralPath tests -Filter 'test_*.gd') {
    & $godot --headless --path . --log-file "$logs/$($test.BaseName).log" --script "res://tests/$($test.Name)"
    if ($LASTEXITCODE) { throw "Failed $($test.Name)" }
}
foreach ($level in 'test_level', 'tile_level') {
    & $godot --headless --path . --log-file "$logs/$level.log" --fixed-fps 60 --quit-after 300 "res://levels/$level.tscn"
    if ($LASTEXITCODE) { throw "Failed $level" }
}
Get-ChildItem -LiteralPath $logs -Filter '*.log' | Select-String 'ERROR|WARNING|TESTS: (PASS|FAIL)'
```

Check the output for engine errors and each suite's PASS line. Several scripts disable callbacks and manipulate internal state. The traversal, respawn, death, restart, enemy and transformed-parent observations came from temporary probes outside the repository. They are candidates for regression coverage. Headless checks do not establish rendered shader quality, controller feel or export performance.
