# Kill The Humans — architecture

Updated 15 December 2026 for M1, tested with Godot 4.7.2. [ROADMAP.md](ROADMAP.md) records acceptance results and future work. The original review is preserved at `1f57ed8`.

## Running the game

**F5 starts [Game](levels/game.tscn) on the Bridge.** Go right. Jump onto the upper path to bypass the guard, clear the gap and walk into the gold arch. In the blue Sanctum, jump onto the dais and touch the beacon. The diamond fills and the label changes to “CHECKPOINT LIT”. Walk left through the west arch to return. A pit now returns you to the Bridge's east entrance. Losing all HP returns you to the Sanctum at full health. R starts a fresh run. Checkpoints are in memory only.

[project.godot](project.godot) names the application `Shadow`, selects Forward Plus and D3D12 on Windows, enables physics interpolation and uses canvas-item stretching with an expanding aspect. [Effects](effects/effects.gd) remains the only autoload.

```text
SceneTree root
├── Effects                       hitstop and camera shake
└── Game                          levels/game.gd, inherits levels/level.gd
    ├── Rooms                     one committed room
    │   └── Bridge or Sanctum     levels/rooms/room.gd
    │       ├── Background        shared parallax, room-specific palette
    │       ├── Tiles/LedgeTrim   painted terrain and visible edges
    │       ├── Entries           named Marker2D nodes at foot level
    │       └── Doors, checkpoints, enemies and transient effects
    ├── Player                    one instance for the entire run
    │   ├── CollisionShape2D
    │   ├── Visual                Sword, Blade, Hitbox and Body
    │   ├── Camera2D              smoothed, 156 px above feet
    │   └── HUD/HealthDisplay
    └── Preview                   non-rendering SubViewport, separate World2D
```

| Room ID | Valid entry IDs and feet coordinates | Exit and landmarks |
| --- | --- | --- |
| [`bridge`](levels/rooms/bridge.tscn) | `Start` (240, 480), `East` (2224, 480) | EastDoor → `sanctum / West`. One-way path over a melee guard, then a 160 px gap from x = 1440 to 1600. |
| [`sanctum`](levels/rooms/sanctum.tscn) | `West` (272, 480), `Beacon` (1200, 416) | WestDoor → `bridge / East`. The raised beacon is outside combat. |

### Travel and validation

1. [Game.travel](levels/game.gd#L38) accepts one request at a time. Doors listen for the persistent player. The request is deferred until the current physics step finishes so a lethal hit in that step can take priority.
2. [Room.prepare](levels/rooms/room.gd#L27) checks the scene root, entry and checkpoint references and rejects embedded players and cameras. Game locks physics input, jump-event buffering and damage while staging the incoming room. The source stays in place.
3. The preview viewport isolates destination physics. After registration, [spawn checks](levels/rooms/room.gd#L57) use the player's actual rectangle, room bounds, fall line, three floor rays and layers for obstacles, enemies and doors. The requested entrance and all checkpoint markers must pass. An invalid destination is discarded, the original room stays playable and `transition_failed(reason)` reports why. A bad initial entry has no safe source, so startup stays locked and reports the configuration error.
4. On success Game frees the previous room, reparents the prepared scene into Rooms, binds its triggers, sets the player's effect parent and fall depth, applies camera bounds and places the player. After the swap `room_changed(room_id, entry_id)` signals that control has returned. Contact with a new beacon emits `checkpoint_activated(room_id, entry_id)`.
5. [Camera framing](levels/game.gd#L157) fits views larger than the room and updates on resize. [Placement](player/player.gd#L470) clears transient motion, queued actions, combo and pose state. The camera snaps by resetting smoothing and interpolation, then updating scroll even between rendered frames. Travel clears outgoing shake while leaving hitstop timing intact.

### Add a room in the Godot editor

1. Duplicate [Bridge](levels/rooms/bridge.tscn) or [Sanctum](levels/rooms/sanctum.tscn) into `levels/rooms/`. Keep the root at the origin with unit scale and the room script attached. Remove unneeded instances. Game supplies the player, camera and HUD.
2. Paint the Tiles layer with [grey_tiles.tres](world/tiles/grey_tiles.tres). Tiles are 32 px square with solid and one-way variants. [LedgeTrim](levels/rooms/ledge_trim.gd) follows the painted top edges. Set **Camera Bounds** and **Fall Y** on the room root. The latter applies to the player and room enemies.
3. Under **Entries**, add direct `Marker2D` children. Their case-sensitive node names are the entry IDs. Put each origin on flat ground with room for the 42 × 96 collider, clear of door areas and enemy patrols. Leave a safe approach on either side.
4. Add a unique key and the new PackedScene to **Game → Rooms** in the Inspector on [Game](levels/game.tscn). Use the root's exported dictionary, distinct from the Rooms child. Set **Start Room** and **Start Entry** together to test an alternate start.
5. Instance [Door](levels/rooms/door.tscn) at floor height. Choose **Destination Room**, **Destination Entry** and the direction of the arrow. Add the reverse link in the other room. For a checkpoint, instance [Checkpoint](levels/rooms/checkpoint.tscn) and set **Entry Id** to a safe marker in the same room. Keep its activation area separate from doors.
6. Run Game and approach both exits from both sides. Verify the new marker, fall return, death and re-entry. Room files are content scenes. F6 on a room alone does not create a player. The catalog holds PackedScene references, so the two rooms never need to preload each other.

### Original test scenes

[TestLevel](levels/test_level.tscn) and the [tile sandbox](levels/tile_level.tscn) still run directly with F6. Each owns its own player and reloads on death or R. TestLevel contains four patrol enemies, two melee, two ranged and one heavy. Its [Block tool](world/block.gd) keeps drawing and collision sizes synchronized. TileLevel uses [Background](levels/background.tscn) and a painted TileMapLayer. Neither sandbox needs the game manager. [node_2d.tscn](node_2d.tscn) is an unused empty scene.

## Player and controls

[Player](player/player.gd) is a `CharacterBody2D`. On ready it joins the `player` group, caches its global spawn, initializes 100 HP, updates the [health display](player/health_display.gd) and connects two Sword signals. The [scene](player/player.tscn) places the 42 × 96 body collider at `(0, -48)`. The 1.5× model scale belongs to Visual. Facing, stretch and skew also transform the attack area under Visual. The body collider stays fixed.

| Action | Binding | Current behavior |
| --- | --- | --- |
| `move_left`, `move_right` | A/D or Left/Right | Accelerates to 330 px/s. Air control scales acceleration and friction by 0.65. |
| `jump` | Space, W or Up | 100 ms coyote time, 120 ms press buffer, early release cuts ascent, held input auto-jumps on landing. One air jump refreshes dash cooldown. Near-simultaneous presses are filtered. |
| `dash` | Shift | 900 px/s horizontally for a configured 160 ms, 300 ms cooldown, 150 ms buffer, 200 ms invulnerability. Can repeat in air after cooldown. Wall contact or a valid jump ends it. |
| `attack` | J or left click | Both use cursor aim. Input can queue during a lock. Windup and active phases restrict running and dash start. Recovery allows a dash. |
| `restart` | R | Reloads the current scene. |

Jump presses and restart arrive through `_unhandled_input`. Movement, held/released jump, attack and dash also use global input polling. [The travel lock](player/player.gd#L457) suspends both paths on Player while leaving restart available on Game.

**Physics order matters.** [Player lines 171–202](player/player.gd#L171) queue attack input, tick protection and stun timers, handle dash and attack locking, apply gravity outside dash, process jump and run, then call `move_and_slide()`. Wall cancellation, pose, blinking and the fall check follow. Sword and Body run their own physics callbacks. Starting a dash refreshes the pose immediately so the first afterimage captures it.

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

[Effects](effects/effects.gd) slows global time to 0.05 for hitstop, keeps the latest real-time expiry and restores 1.0. It also writes the active camera offset each frame. The [flash shader](effects/flash.gdshader) handles tint and hit feedback. Walking copies these parameters to its own material. [Afterimages](effects/afterimage.gd) fade under the active room, or under the player’s parent in the standalone scenes. Dust, jump puffs, hit sparks and death bursts use [self-freeing particles](effects/one_shot_particles.gd).

### Collision and enemy contracts

Values below are bit masks. The four named layers are world (1), player (2), enemies (4) and doors (8).

| Object | Layer | Mask | Interaction |
| --- | ---: | ---: | --- |
| Door / checkpoint areas | 8 / 0 | 2 | Detect the persistent player. Entry clearance checks also detect doors. |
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

The common call is `take_hit(damage, direction, knockback)`. Player returns a boolean, rejecting hits while dead, travel-locked or protected. Enemies and projectiles return void. Enemy attacks depend on that boolean. Sword checks method presence and emits hit feedback without checking acceptance. This distinction matters when introducing shields, breakables or environmental hazards.

On an [accepted hit](player/player.gd#L396), Player updates the HUD, flashes, cancels the combo and applies knockback. The 250 ms stun blocks running, dashing and attack starts. Jump handling still runs during stun. Damage protection lasts 800 ms and uses a separate timer from dash protection. In isolated encounters the default melee, ranged and heavy attacks removed 15, 20 and 40 HP respectively. An immediate second hit was rejected in each case.

## State lifetime

| Event | Preserved | Reset or updated |
| --- | --- | --- |
| Door | Player identity, HP, HUD, camera, configured moves, damage protection and current checkpoint | Room actors and effects are replaced. Incoming entry becomes the local fall return. |
| Pit | HP, room, enemy state and death checkpoint | [Player](player/player.gd#L484) returns to the local marker. The last touched beacon in this room can replace the entrance as the local return. |
| Beacon contact | HP and encounter state | Game stores the room ID and marker ID in memory. Re-entering a lit beacon updates the local return without a second activation event. |
| Lethal damage | Player identity and active checkpoint | [Death](player/player.gd#L421) locks attacks. After 0.8 real seconds Game rebuilds the checkpoint room, revives the player at full HP and clears death feedback. Before a beacon is activated the start is the checkpoint. |
| R | Effects autoload | [Level](levels/level.gd#L5) reloads the current scene, discarding the current run and its checkpoint. |
| Quit | No run data | A new session starts from the configured start marker. |

If a checkpoint link breaks, [Game](levels/game.gd#L138) reports it and retries the initial entry once. If that link is also broken it revives at the current room's previously validated entrance. Original test scenes use Player's standalone death reload.

## Review follow-up and limitations

The pit camera, stale jump and wall damage findings were fixed at `577709e`. [AttackPath](world/attack_path.gd) checks terrain before registering overlapping player, melee and heavy hits. One-way platforms preserve attack reach. M1 fixed translated particles and moved travel and death policy into Game.

- The room catalog uses direct scene references. One room is active and at most one destination is staged. Large catalogs may eventually need measured loading budgets.
- Validation checks the actual destination before each transfer. It does not prove that every path in an authored room is reachable. Test links and enemy reach when changing layouts.
- Only the checkpoint and live player state persist during a run. No inventory, gate progression, world-state save, map or disk persistence has been implemented.
- Body reads internal player timers, Blade positioning and rotation depend on two scripts, and enemy variants share node paths. Preserve the existing physics order when editing these systems.

## Verification baseline

Godot 4.7.2 imported the project from a clean copy. All twelve suites passed. The default route and both original levels completed 300 headless frames each. A rendered playthrough also checked the first frame after travel, the pit return and revival. The test deliberately reduces HP to 10 so the next successful guard hit is lethal.

| Test | Coverage |
| --- | --- |
| [test_rooms.gd](tests/test_rooms.gd) | Ten round trips, alternate start, persistent identity, HP, camera bounds at three aspect ratios and projectile cleanup |
| [test_room_validation.gd](tests/test_room_validation.gd) | Unknown room, absent entry, duplicate player, unsafe positions, rejected overlapping requests and a valid retry |
| [test_checkpoint.gd](tests/test_checkpoint.gd) | Initial checkpoint, competing damage and travel, hitstop, reuse, broken checkpoint and restart during death |
| [test_playthrough.gd](tests/test_playthrough.gd) | Movement-driven Bridge → Sanctum → Bridge, pit, actual guard attack and full-health revival at the lit beacon |
| [test_placement.gd](tests/test_placement.gd) | Translated effects, travel lock, transient resets, HUD and revival |
| [test_respawn.gd](tests/test_respawn.gd) | Pit camera, released jump, held auto-jump and normal buffering |
| [test_attack_walls.gd](tests/test_attack_walls.gd) | Block and tile occlusion, one-way reach, projectiles and exposed targets |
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
    & $godot --headless --path . --fixed-fps 60 --log-file "$logs/$($test.BaseName).log" --script "res://tests/$($test.Name)"
    if ($LASTEXITCODE) { throw "Failed $($test.Name)" }
}
foreach ($level in 'game', 'test_level', 'tile_level') {
    & $godot --headless --path . --log-file "$logs/$level.log" --fixed-fps 60 --quit-after 300 "res://levels/$level.tscn"
    if ($LASTEXITCODE) { throw "Failed $level" }
}
Get-ChildItem -LiteralPath $logs -Filter '*.log' | Select-String 'ERROR|WARNING|TESTS: (PASS|FAIL)'
```

Check for engine errors and each suite's PASS line. To replay with graphics, run the command below from the same PowerShell session. Omit `-- --capture-route` to skip PNG output. Captures go to the ignored `.godot/route_*.png` paths and a repeat run replaces them.

```powershell
& $godot --path . --log-file "$logs/render.log" --resolution 1280x720 --fixed-fps 30 --script res://tests/test_playthrough.gd -- --capture-route
```
