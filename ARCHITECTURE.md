# Kill The Humans — architecture

Updated for the Unbound V integration, tested with Godot 4.7.2. [ROADMAP.md](ROADMAP.md) distinguishes technical results from the open character and navigation playtests. The original review is preserved at `1f57ed8`.

## M4.7 playtest isolation

The [host sheet](PLAYTEST.md) is separate from the player instructions. The first-run kit uses the runtime files at `58d0f19` and a scratch `project.godot` named `KTH First Run 5eb4e9fd`. This changes `user://` without changing the main project. Its Windows Desktop `--export-pack` contains the game, not a standalone executable. Launch `FirstRun.pck` with Godot 4.7.2 `--main-pack`; `Play.cmd` does that on the development PC. Do not run the game twice against the same slot.

The two-process preflight used the extracted pack, injected a separate private `SaveManager` into the menu before tree entry and exercised New Game and Continue through menu input. Verify both save hashes before crossing any new beacon. Returning via the Sanctum beacon legitimately rotates Market into the backup. The player's default playtest slot stays empty until they start a run. No route script or observer notes are included in the pack.

## Running the game

**F5 opens the [title menu](ui/main_menu.tscn).** Use the mouse or arrow keys and Enter. Continue resumes the displayed checkpoint. New Game starts on the Bridge. If a save exists, confirm replacement or press Esc to cancel. Quit closes the game.

**M or Esc** pauses connected gameplay and opens the local map above the region overview. Press either again to resume. The mint dot is at your feet and the arrow shows which way you face. The flag marks your entry, a filled diamond marks your checkpoint and a hollow diamond marks an unlit beacon. A gold key marks the next step back to a known gate.

**Route.** The gate on the left needs the Sun Key. Go right, jump onto the ledge over the guard, clear the gap and walk into the gold arch. In the blue Sanctum, jump onto the dais. Touch the beacon to light it and pick up the Sun Key farther right.

**Village street.** On the Sanctum floor just left of the raised beacon, stand under **E • VILLAGE** and press **E**. Walk right to the Market checkpoint, or jump at the first market sign and cross the striped shop roofs over the guard. Walk left into SANCTUM to return. Neither the Sun Key nor the Belfry is required. Continue right past Market to the Watchyard. Step behind the axe when **CLEAVE** appears, then jump over the low fire when Vesper calls **FIRE / JUMP**.

**Optional Belfry climb.** Walk left from the Sanctum beacon. Jump left up the two gold-edged ledges to the ASCENT arch. Climb the staggered platforms and touch the Crown checkpoint beside the Great Bell. Walk off the right edge, land at the base and go left through SANCTUM to return to the gallery. Drop right from the gallery to rejoin the original route.

Return through the Sanctum's west arch. Cross the Bridge and walk into the west gate to open both shortcut arches. Touch the Lightstep Crest inside. Jump onto the glowing steps to run above the guard and pit in either direction. Walking along the ground still leads through the original encounter.

Pits return locally. Death and Continue restore at the checkpoint with full health. R starts **unsaved practice** on the Bridge without changing the saved run. Relaunch and choose Continue to resume it. To replay the route from scratch without disk access, run `levels/game.tscn` directly.

[project.godot](project.godot) names the application `Shadow`, selects Forward Plus and D3D12 on Windows, enables physics interpolation and uses canvas-item stretching with an expanding aspect. [Effects](effects/effects.gd) remains the only autoload.

[MainMenu](ui/main_menu.gd) is replaced by the following gameplay tree on launch:

```text
SceneTree root
├── Effects                       hitstop, camera shake and Cues
└── Game                          owns checkpoint and RunProgress
    ├── Rooms                     one committed room
    │   └── Bridge, Sanctum, Belfry or Village    levels/rooms/room.gd
    │       ├── Scenery           parallax or a room-specific backdrop
    │       ├── Tiles/LedgeTrim   painted terrain and visible edges
    │       ├── Entries           named Marker2D nodes at foot level
    │       ├── Doors, checkpoints, pickups, gates and light paths
    │       └── Enemies and transient effects
    ├── Player                    one instance for the entire run
    │   ├── CollisionShape2D
    │   ├── Visual                Sword, Blade, Hitbox and Body
    │   ├── Camera2D              smoothed, normally 156 px above feet
    │   └── HUD/HealthDisplay
    ├── Feedback/Notice           temporary directions and unlock messages
    ├── Feedback/SaveStatus       persistent save, recovery or practice message
    ├── Map/Hint and Map/Chart     controls, paused side view and region overview
    └── Preview                   non-rendering SubViewport, separate World2D
```

| Room ID | Valid entry IDs and feet coordinates | Exit and landmarks |
| --- | --- | --- |
| [`bridge`](levels/rooms/bridge.tscn) | `Start` (240, 480), `East` (2224, 480) | EastDoor → `sanctum / West`. The west shortcut → `sanctum / East`. One-way ledge over the guard, then a 160 px gap from x = 1440 to 1600. |
| [`sanctum`](levels/rooms/sanctum.tscn) | `West` (272, 480), `Beacon` (1200, 416), `East` (1664, 480), `Gallery` (480, 160), `Street` (656, 480) | E at VillageDoor → `village / West`. WestDoor → `bridge / East`. The east shortcut → `bridge / Start`. ASCENT → `belfry / Base`. The raised beacon and Sun Key are outside combat. |
| [`belfry`](levels/rooms/belfry.tscn) | `Base` (384, 480), `Crown` (960, -640) | SANCTUM → `sanctum / Gallery`. Seven one-way ledges rise 1,120 px to the Crown. |
| [`village`](levels/rooms/village.tscn) | `West` (272, 480), `Market` (2368, 480) | WestDoor → `sanctum / Street`. Guard under the shop roof, Market checkpoint in the square, Captain Vesper in the eastern Watchyard. |

### Travel and validation

1. [Game.travel](levels/game.gd#L93) accepts one request at a time. A sealed door gives directions and leaves the player in place. An open door queues the transfer until the physics step finishes so a lethal hit in that step can take priority.
2. [Room.prepare](levels/rooms/room.gd#L36) checks the scene root, entry and checkpoint references, progression IDs and sole ownership of player and camera. Game locks player input and damage. The source stays in place. [Room.apply_progress](levels/rooms/room.gd#L74) removes collected pickups and the defeated captain, then sets gate, arch and platform states before physics registration.
3. The preview viewport isolates destination physics. [Spawn checks](levels/rooms/room.gd#L93) use the player's rectangle, room bounds, fall line, three floor rays and collision layers for obstacles, enemies, doors, gate approaches and pickups. The requested entrance and all checkpoint markers must pass. On failure the candidate is discarded, the source stays playable and `transition_failed(reason)` reports why. A bad initial entry has no safe source, so startup stays locked and reports the configuration error.
4. Game replaces the old room, binds the new triggers and sets the effect parent, fall depth, camera bounds and spawn. Interactions stay locked through the first batch of area overlaps, which can refer to the player's previous position. Then `room_changed(room_id, entry_id)` signals that control has returned. Contact with a new beacon emits `checkpoint_activated(room_id, entry_id)`.
5. [Camera framing](levels/game.gd#L355) fits views larger than the room and updates on resize. [Placement](player/player.gd#L475) clears transient motion, queued actions, combo and pose state. The camera snaps by resetting smoothing and interpolation, then updating scroll even between rendered frames. Travel clears outgoing shake and high-path framing while leaving hitstop timing intact.

### Permanent unlocks during a run

Each [Game](levels/game.gd) creates one [RunProgress](levels/run_progress.gd). Its five dictionaries act as sets of stable `StringName` IDs. Membership means the key exists; remove a key to clear a flag. The checkpoint pair belongs to Game. HP, remaining jumps, dash timers, combo and protection stay with Player.

| Record | IDs | When it changes |
| --- | --- | --- |
| `collected_ids` | `sun_key`, `lightstep_crest` | The living player touches the corresponding pickup in the active room. A duplicate collection returns false before granting anything. |
| `opened_shortcuts` | `sun_passage` | Contact with WestGate at x = −16 while carrying `sun_key` removes the bars and unseals both ends. The key remains collected. The Sanctum arch alone cannot open the passage. |
| `unlocked_abilities` | `lightstep` | Taking the crest at x = −224 gives the ability and activates the three one-way spans. The ability does not consume a jump or change dash timing. |
| `visited_rooms` | `bridge`, `sanctum`, `belfry`, `village` | [Game._finish](levels/game.gd#L281) records each committed arrival before `room_changed`. Failed requests and previews do not count. |
| `defeated_encounters` | `captain_vesper` | Claims the Watchyard and removes the captain on future visits. Ordinary enemies do not set flags. |

[Contact handlers](levels/game.gd#L183) accept the persistent player only while alive and outside a transition. Only committed rooms receive connections. After a successful grant the active room immediately reapplies progression. Collision changes during overlap callbacks are deferred until physics is safe. The same state is applied before validating rebuilt rooms on travel and revival. [Waymark](levels/rooms/waymark.gd) draws in-world signs and symbols. Feedback/Notice briefly shows the missing requirement, directions or reward.

### M3.1 — progression snapshots

[SaveData](save/save_data.gd) translates between run state and plain JSON-compatible values. It does not read files, start a room or change the active game.

- `SaveData.snapshot(room, entry, progress)` takes the **checkpoint** pair, not the current door or pit return. It returns a detached dictionary with `version: 1`, `checkpoint_room`, `checkpoint_entry` and the five sets above as sorted string arrays. An invalid ID returns an empty dictionary; never write it. Use case-sensitive ASCII identifiers for all IDs (letters, digits and underscores, no leading digit).
- Create `var decoded := SaveData.new()` and pass the parsed JSON value to `decoded.parse(data)`. Only `OK` replaces its `checkpoint_room`, `checkpoint_entry` and `progress`. Duplicate IDs collapse into one set entry. `ERR_UNAVAILABLE` means an unsupported integer version; `ERR_INVALID_DATA` means malformed input, including missing or extra v1 fields. Neither error changes an earlier successful result.
- This checks structure, not whether a room, marker or reward still exists. Continue must validate the catalog and spawn before applying a restored run.

### M3.2 — single-slot file storage

[SaveManager](save/save_manager.gd) is a synchronous `RefCounted` service, not an autoload. `SaveManager.new()` uses `user://`; tests pass an existing private directory instead. Use one writer per slot. Only the persistent launch or an explicitly injected store enables disk access.

- `read_save()` returns `error`, `source` (filename) and `data` (a decoded `SaveData` only on `OK`). Reads never modify files. Missing or malformed candidates allow fallback in order: `save.json`, `save.backup.json`, then `save.tmp.json`. A committed backup outranks a pending write. Tell the player when the source is not the active file.
- `ERR_FILE_NOT_FOUND` means no candidate; `ERR_INVALID_DATA` means damaged data with no usable fallback. Unsupported versions (`ERR_UNAVAILABLE`), files over 1 MiB (`ERR_PARAMETER_RANGE_ERROR`) and I/O errors stop the search rather than silently loading older progress. These conditions in any candidate or the separate staging file block writes.
- `write_save(snapshot)` returns a Godot `Error`. It checks v1 data and existing files, protects a sole recoverable temporary save as backup, then writes and closes `save.stage.json`. Only after byte comparison, JSON parsing and schema validation does it rename staging to `save.tmp.json`. It rotates a good active file to backup and renames the verified temporary file into place.
- Reads ignore staging even if it contains valid JSON or a rename failed. Malformed files and leftover staging files are moved to numbered `.damaged.N` siblings before reuse. If that fails, writing stops.
- A failed final rename can leave no active file. Read through the service to recover the previous checkpoint from backup, then retry. This handles interrupted writes, not concurrent writers or a guarantee against physical disk failure.

### M3.3 — gameplay autosave and resume

- [Startup](levels/game.gd#L49) reads the slot before travel. `run.tscn` opts into the default store only with a rendering display; headless and bare Game launches are transient unless `save_store` is injected before tree entry. Only `ERR_FILE_NOT_FOUND` or an explicitly confirmed replacement starts a fresh persistent run. A failed read blocks play and offers R for practice. Backup recovery is reported without rewriting on load.
- [Catalog validation](levels/game.gd#L389) inspects off-tree room instances, keeps known visits, rebuilds abilities from collected pickups and opens only authored gates whose keys were collected. The `captain_vesper` flag is recognized only if the catalog contains the Watchyard. Any mismatch in these sets allows a read-only run with compatible state, protecting the original file. This scans every catalog scene on resume; reassess when the region grows.
- The saved destination must be the configured start or an actual checkpoint, not just a door marker. Existing room and physics checks run after applying progression. Invalid destinations retry the start once, retaining valid unlocks. If both fail, travel stops and R offers practice. Neither restoration nor fallback alone rotates the save.
- [Autosave](levels/game.gd#L367) writes the checkpoint pair and permanent state on the first committed visit to each room, new beacon activation, pickup, shortcut opening and first victory over Vesper. Revisits, previews, pit returns and normal enemy resets do not save. A write failure leaves play active and shows a separate status until a successful retry. The next permanent change or touching a lit beacon retries the latest state.

### M3.4 — title menu and save protection

- [MainMenu](ui/main_menu.gd) reads without writing. It focuses Continue for a readable slot and identifies backup or pending recovery. Empty slots focus New Game. If no usable save can be read and the slot is not empty, Practice opens [Game](levels/game.tscn) without a writer. [Dusk](ui/dusk.gd) draws the backdrop separately from the controls.
- Replacement defaults to Cancel. Confirming rechecks the selected file and canonical progress; if either changed, the menu refreshes instead. Only confirmed replacement sets `new_run` to skip restoration. The first committed arrival saves the new run through normal backup rotation. No menu action deletes a file.
- Persistent launches pass the same store to [Run](levels/run.tscn), which inherits Game. Headless launches default to practice. For menu tests, inject a private `save_store` **before** adding the menu to the tree, even in another checkout.

### M3.5 — save acceptance

- A missing save permits New Game. Unsupported versions (tested v0 and v2) and a truncated file without a fallback offer Practice without changing the file. No migration is implied. If only the reward set changes during confirmation, even at the same checkpoint in the same file, the menu requires a fresh decision.
- With a valid backup, Continue reports recovery. Revisiting a known room leaves the damaged file untouched. Collecting the crest then writes a new active save, keeps the backup and clears the notice. Reopening must restore the beacon, shortcut and Lightstep without a recovery warning.
- For a cross-process check, inject one fresh private directory into two successive menu instances **in separate Godot processes**. Select New Game, finish the [backtracking route](tests/test_backtracking.gd) before R, and quit. Record both save hashes. Relaunch, select Continue and verify one full-health player at the Sanctum beacon. Return to the Bridge, check the high path and absent rewards, and compare both hashes. Neither file should change.

### M4.1 — pause and discovery

[Map/Chart](ui/region_map.gd) runs while paused on its own CanvasLayer in Game and Run. It opens only in a committed room outside death and travel. It consumes input, pauses the tree and refuses travel. Closing releases held gameplay actions and waits for their physics input edges to expire before unpausing. Removing an open chart also releases its pause. Effects still handles real-time hitstop. Standalone levels and title menu controls are unchanged.

The region overview reads `visited_rooms` in catalog order. It uses live doors in the active room and scans other visited scenes off-tree. It combines reverse exits by endpoints and shortcut ID, preserves the parallel main road and Sun Passage and masks unvisited destinations. Current room and active checkpoint come directly from Game.

### M4.2 — Belfry and vertical routes

The Sanctum adds a separate `GallerySteps` TileMapLayer so the original floor is unchanged. The tower uses the same grey tiles and [ledge trim](levels/rooms/ledge_trim.gd). [GreatBell](levels/rooms/great_bell.gd) draws the fixed landmark and tower frame without adding collisions. The side lane is a safe drop. The Crown uses standard checkpoint validation and revival. Entering the tower saves discovery, not a new respawn point, until the beacon is lit. Existing v1 saves need no migration.

Map/Chart's exported `layout` assigns schematic positions by catalog ID. Only committed rooms and their direct neighbors appear. Separate unnamed destinations keep distinct positions. Both routes to the same neighbor share its marker. Give each added room a distinct map position and verify visibility before and after discovery.

### M4.4 — Village street

[Village](levels/rooms/village.tscn) has a continuous road at y = 480. The only raised surface is the one-way `ShopRoof` TileMapLayer from x = 672 to 1568 at y = 320. Jump near x = 604 on the approach to pass above the guard’s sight. The [market backdrop](levels/rooms/market.gd) has no collision. Only the gold-edged awning is walkable. Discovery and the Market checkpoint use the existing v1 save format.

The [Sanctum arch](levels/rooms/sanctum.tscn) at (784, 480) uses `Door.manual` because the road to the Sun Key passes through it. [Game](levels/game.gd#L77) handles a fresh `interact` press only while the player overlaps a manual door. The map consumes the key while paused. Other doors still use `body_entered`. Return markers are clear of the triggers. Keep manual doors off shortcut endpoints and mark them with a destination sign.

### M4.5 — Captain Vesper and the Watchyard

The [Watchyard](levels/rooms/watchyard.gd) extends the Village road east to x = 4480, not into a new map room. The captain wakes when the player reaches x = 3120 and stays between x = 3200 and 4400, well away from Market. The player can retreat west at any time.

[Captain Vesper](enemies/captain.gd) uses [vesper.tres](enemies/vesper.tres) for health, speed, damage and attack timing. With 12 HP he pursues, locks his facing for a 0.72 s cleave warning, strikes once for 25 damage and recovers. At 6 HP or below, ignition interrupts the current action. After 0.8 s he begins a 0.85 s fire warning. The low fire deals 30 damage and can be jumped. Phase two alternates faster cleaves and fire. Both warnings draw the actual attack rectangle.

Room preparation checks the captain and stats before admitting the scene. Only a committed room activates pursuit and connects victory to [Game](levels/game.gd#L299). A death or fresh visit resets an unfinished fight. Victory changes the banners and watch fires, saves `captain_vesper` once in the v1 defeat set and preserves the active checkpoint. A failed save can be retried at Market. Restoration removes Vesper before preview physics without removing the street guard.

### M4.6 — Visual and audio cues

[Effects/Cues](effects/cues.gd) builds seven short mono PCM motifs at startup. Each has one reusable AudioStreamPlayer, so different cues can overlap without spawning players. This branch pauses with gameplay even though Effects keeps running. The Dummy driver emits `triggered` without starting mixer playback. At autoload shutdown, active voices stop before detaching and the real mixer gets a bounded interval to release them. No gameplay timers wait for audio.

| Trigger | Sound | Visible equivalent |
|---|---|---|
| Guard or heavy windup, Vesper cleave | Steel | Ordinary enemies display a triangular warning until release, interrupt or death. Vesper labels the strike zone. |
| Mage or Vesper cast | Spell | Warning triangle and growing orb, or Vesper’s FIRE / JUMP and low hazard strip. |
| Vesper phase change | Ignition | Phase II label and armor change. |
| Pickup, shortcut opening or victory | Reward | Gold wings and sparks plus a notice. |
| Locked arch or gate | Sealed | Directions for the missing requirement. |
| Successful room change | Arrival | Centered destination banner. Not on boot, rejected travel or revival. |
| New active checkpoint | Beacon | Expanding mint ring, filled diamond and lit label. No repeat on save retry. |

[Room pulses](effects/cue_pulse.gd) expire with the room or after 0.82 s. An accepted room change clears old notices and destination banners, leaving save status separate. Keep visual feedback independent of the audio driver; activation is not a guarantee that a disk write succeeded.

### M4.7a — Directional map

[Map/Chart](ui/region_map.gd) owns input, pause and the regional diagram. On each open it takes a [local snapshot](ui/local_map.gd) of the committed room. The snapshot holds values in room coordinates, with no writes or retained scene nodes. [LocalChart](ui/local_chart.gd) projects that data into a side view. It fits horizontal and vertical distances separately so the whole street and all seven tower ledges remain legible. The position dot stays at the actual feet even when the arrow moves aside for a sign. [Player](player/player.gd) exposes the last movement, dash or sword facing while stationary.

- Discovery is per room as in v1. The local view shows the current room's terrain, landmarks and door locations. Unvisited neighbors stay anonymous even on the signed E arch. The regional highlight follows the next known, usable connection. No second exploration record or save migration is needed.
- The street comes from enabled TileMapLayer collisions. The current grey tiles use one axis-aligned rectangular polygon on physics layer index 0. Runs preserve exposed edges, thin one-way tops, the raised dais and the Bridge pit. The lowest entry defines street height. The bars and magic spans use their actual shapes. Dim dashed wings require the crest. Solid mint spans are active.
- Doors keep their physical side, height, direction, interaction mode and seal. The two main arches share the EAST ARCH and WEST ARCH signs with the world. A flag uses `current_entry`. The checkpoint uses the separate checkpoint pair, including Bridge Start. Pickups disappear on collection. Great Bell and Watchyard use the same anchors as their world art. The Watchyard banner follows the restored victory flag.
- Holding `sun_key` marks the lower West Arch in Sanctum and the bars on the Bridge only when the return is known. From a side room the first step is the Sanctum. Returning via Gallery requires dropping right before turning left. Only the `sun_passage` flag in `opened_shortcuts` clears the seal and return hint. `lightstep` is a separate unlock.

The guidance and illustrated landmarks cover the four connected rooms. When editing routes, check both directions in the local view and overview. New collision shapes, additional streets or new gate types need corresponding map and traversal checks.

### Add a room in the Godot editor

**Settlement layout:** Start with a continuous left-to-right street or courtyard and a way back. Show the next landmark from the approach. Use small changes in elevation for choices: an awning can bypass a crowded street, and a rampart can overlook a gate. Rejoin the main path before the next required exit. The Belfry is an optional excursion, not the template for new districts.

1. Duplicate [Bridge](levels/rooms/bridge.tscn) or [Sanctum](levels/rooms/sanctum.tscn) into `levels/rooms/`. Keep the root at the origin with unit scale and the room script attached. Remove unneeded instances. Game supplies the player, camera and HUD.
2. Paint the Tiles layer with [grey_tiles.tres](world/tiles/grey_tiles.tres). Tiles are 32 px square with solid and one-way variants. [LedgeTrim](levels/rooms/ledge_trim.gd) follows the painted top edges. Set **Camera Bounds** and **Fall Y** on the room root. The latter applies to the player and room enemies.
3. Under **Entries**, add direct `Marker2D` children. Their case-sensitive node names are the entry IDs. Put each origin on flat ground with room for the 42 × 96 collider, clear of door areas and enemy patrols. Leave a safe approach on either side.
4. Add a unique key and the new PackedScene to **Game → Rooms** in the Inspector on [Game](levels/game.tscn). Use the root's exported dictionary, distinct from the Rooms child. Set **Start Room** and **Start Entry** together to test an alternate start.
5. Instance [Door](levels/rooms/door.tscn) at floor height. Choose **Destination Room**, **Destination Entry** and the direction of the arrow. Add the reverse link in the other room. For a checkpoint, instance [Checkpoint](levels/rooms/checkpoint.tscn) and set **Entry Id** to a safe marker in the same room. Keep its activation area separate from doors.
6. Run Game and approach both exits from both sides. Verify the new marker, fall return, death and re-entry. Room files are content scenes. F6 on a room alone does not create a player. The catalog holds PackedScene references, so linked rooms never need to preload each other.

### Author a permanent reward or shortcut

1. Instance [Pickup](levels/rooms/pickup.tscn) at floor height. Give it a globally unique **Item Id** such as `sun_key`. Optionally specify **Ability Id**. The item name is drawn from its ID. Set **Hint** to tell the player where to use it. The 64 × 142 contact area must be clear of arrivals.
2. For a gated branch, instance [Gate](levels/rooms/gate.tscn) on the floor. Fit its 32 × 224 solid bars to the roof, set **Required Item** to the pickup ID, give the gate a **Shortcut Id** and supply a **Locked Hint**. The wider approach area catches the player before the bars. Leave enough space for a stopped dash.
3. Give both [Door](levels/rooms/door.tscn) instances the same **Shortcut Id** as the gate. Set their destinations and **Locked Hint**. An empty shortcut ID keeps a normal door open. Keep an ungated route back to the gate.
4. For an ability, place [LightPath](levels/rooms/light_path.tscn) with the matching **Ability Id**. Position its origin at the center of the walkable edge. **Width** updates its individual one-way collision shape. The editor previews the lit span. In play, only faint wing marks show before the unlock. Set **View Below** on a high span to keep a lower route visible.
5. Test both directions, death, restart and approach from the sealed end. Room preparation rejects empty pickup, gate and path IDs and duplicate pickups in one room. Check uniqueness across rooms and matching references when editing the catalog.

### Original test scenes

[TestLevel](levels/test_level.tscn) and the [tile sandbox](levels/tile_level.tscn) still run directly with F6. Each owns its own player and reloads on death or R. TestLevel contains four patrol enemies, two melee, two ranged and one heavy. Its [Block tool](world/block.gd) keeps drawing and collision sizes synchronized. TileLevel uses [Background](levels/background.tscn) and a painted TileMapLayer. Neither sandbox needs the game manager. [node_2d.tscn](node_2d.tscn) is an unused empty scene.

## Player and controls

[Player](player/player.gd) is a `CharacterBody2D`. On ready it joins the `player` group, caches its global spawn, initializes 100 HP, updates the [health display](player/health_display.gd) and connects two Sword signals. The [scene](player/player.tscn) places the 42 × 96 body collider at `(0, -48)`. The 1.5× model scale belongs to Visual. Facing, stretch and skew also transform the attack area under Visual. The body collider stays fixed.

| Action | Binding | Current behavior |
| --- | --- | --- |
| `move_left`, `move_right` | A/D or Left/Right | Accelerates to 330 px/s. Air control scales acceleration and friction by 0.65. |
| `jump` | Space, W or Up | 100 ms coyote time, 120 ms press buffer, early release cuts ascent, held input auto-jumps on landing. One air jump refreshes dash cooldown. Near-simultaneous presses are filtered. |
| `dash` | Shift | 1800 px/s horizontally for a configured 160 ms, 300 ms cooldown, 150 ms buffer, 200 ms invulnerability. Can repeat in air after cooldown. Wall contact or a valid jump ends it. |
| `attack` | J or left click | Both use cursor aim. Input can queue during a lock. Windup and active phases restrict running and dash start. Recovery allows a dash. |
| `restart` | R | Starts fresh practice from persistent play; reloads practice and standalone levels. |
| `interact` | E | Enter the marked Village arch in Sanctum. |
| `map` / `pause` | M / Esc | Toggle the local map and regional overview together in Game and Run. R and E are blocked while paused. |

Jump presses and restart arrive through `_unhandled_input`. Movement, held/released jump, attack and dash also use global input polling. [The travel lock](player/player.gd#L462) suspends both paths on Player while leaving restart available on Game.

**Physics order matters.** [Player lines 172–203](player/player.gd#L172) queue attack input, tick protection and stun timers, handle dash and attack locking, apply gravity outside dash, process jump and run, then call `move_and_slide()`. Wall cancellation, pose, blinking and the fall check follow. Sword and Body run their own physics callbacks. Starting a dash refreshes the pose immediately.

**Provisional fractured dash.** [FracturedDash](player/fractured_dash.gd) samples the existing timer for ten armor poses. It cancels parent stretch on its own drawing, mirrors at the feet and resets Visual interpolation on entry. It hides Body and Sword without disabling their physics. The plates have no hitboxes. [Dash end](player/player.gd#L340) restores Body on completion, wall, jump or placement. Disable `Visual/FracturedDash.enabled` for a stretched Unbound pose with layered afterimages instead. The toggle does not change speed or protection.

### Traversal measurements for room design

In a headless run at 60 physics ticks/s, the player ran right at full speed on level ground near the start of TestLevel. Distances below track the player origin. Actual reach depends on approach speed, input timing and terrain.

| Input | Peak rise | Horizontal travel |
| --- | ---: | ---: |
| Jump held to apex | ≈206 px | ≈226 px to same-height landing |
| Second jump near first apex | ≈374 px | ≈374 px to same-height landing |
| Unobstructed dash | 0 px | 300 px during 10 active ticks (ground or air, 60 Hz) |

A 150 px gap like the TestLevel pit is within a running single jump. Allow room for takeoff, head clearance and landing. Test intended gates with coyote time, repeated air dashes and the air-jump refresh before treating geometry as a progression lock.

**Intentional shortcuts.** The original upper ledge at y = 320 bypasses the guard before either pickup. The 160 px pit still accepts a running single jump. The west wall and roof close the way to the crest even after jumping from that ledge and chaining three air dashes. Once Lightstep is active, the west step (x = 160–576) and east step (x = 1792–2272) rise 160 px from the floor. A second ordinary jump reaches the high span (x = 416–2016, y = 160). A well-timed double jump from below can skip the step. Both routes let the player run over the guard and the pit.

The [high-path camera](levels/game.gd#L336) frames 384 px below the span on landing so the old route remains visible. It holds that view on descent until the normal camera catches up. Jumping upward restores the normal lead. The original scenes use their existing camera behavior.

## Combat and presentation

[Sword](player/sword.gd) owns `READY → WINDUP → ACTIVE → RECOVERY`. It samples aim at swing start, emits `turn_requested` for facing and `swing_started` for the grounded lunge. Unbound hides Blade and its trail, not the attack controller. Active checks query overlapping bodies and areas and remember targets already hit this swing. `hit_landed` has no current subscriber.

| Swing | Windup | Active | Recovery | Damage |
| --- | ---: | ---: | ---: | ---: |
| First and second | 60 ms | 80 ms | 220 ms | 1 each |
| Third | 240 ms | 80 ms | 220 ms | 2 |

The input buffer lasts 200 ms. Chaining opens 80 ms into recovery and expires 400 ms after active ends. Damage, death and fall recovery cancel the combo.

[Unbound V](player/unbound_visual.gd) is the default `Visual/Body` in [Player](player/player.tscn). Priority: dash, attack, airborne pose, landing, then grounded movement. A push-off leads to a 24-pose run driven by signed travel (132 px per stride). Jump time and vertical speed select air poses. Body reads the independent 12-drawing, 15 fps flame clock from FracturedDash even when the dash is hidden. It layers the flame between the main armor and the near arm using [foot-relative pivots](player/unbound_cels.gd) at two atlas pixels per world pixel. Facing comes from Visual once, including the hands.

The downcut, rising slash and finisher sample Sword's phase and phase time. Local strike keys 5, 21 and 48 begin their active windows. Exposure rounding cannot show contact or recovery before its phase. Only the loose plates and trails rotate and scale about Sword's pivot. The peak active tips fit the 84 px forward reach from that pivot (93 px from the player origin on a level, horizontal strike). Scattering fragments in recovery do not damage targets. Unchained attacks have separate recalls. No new hit area, movement, hitstop or damage is baked into the animation.

### Archived walking implementation (not the live player)

The [spectral renderer](player/combo_visual.gd) remains available to the historical mesh and grip tests. It is not instantiated during normal play.

**M4.7b walking.** [WalkPose](player/walk_pose.gd) advances two steps per 156 world pixels of signed horizontal travel at the default setting. The boot rolls from heel to toe around a stationary contact point. The other leg swings forward, the belt dips under load and the sword arm swings opposite the near leg. Two-segment joint solves place the knees and elbow. The controller starts on the forward idle boot, follows actual momentum through a turn and stops cycling on wall contact. The 0.10 s transfer into or out of the stance is visual. Jump, attack and dash interrupt it immediately.

[WalkSkin](player/walk_skin.gd) uses one `MeshTexture` at a time on the existing Body sprite. The mesh samples the original `spectral_walk_idle.png` armor and eight flame cells. Its vertices update between physics ticks using a separate render pose. The sword grip and hitbox remain on the physics clock. The original 12-pose sheet, motion field, [walk shader](player/walk_interpolation.gdshader), earlier [rig](player/walk_rig.gd) and [interpolation notes](WALK-INTERPOLATION-README.md) are preserved for comparison outside the live walk.

[Effects](effects/effects.gd) slows global time to 0.05 for hitstop, keeps the latest real-time expiry and restores 1.0. It also writes the active camera offset each frame. Body inherits the [flash shader](effects/flash.gdshader) from Visual during every pose, including walking. [Afterimages](effects/afterimage.gd) fade under the active room, or under the player’s parent in the standalone scenes. Dust, jump puffs, hit sparks and death bursts use [self-freeing particles](effects/one_shot_particles.gd).

### Collision and enemy contracts

Values below are bit masks. The four named layers are world (1), player (2), enemies (4) and doors (8). Layer 8 also marks interactions that must stay clear of spawn points.

| Object | Layer | Mask | Interaction |
| --- | ---: | ---: | --- |
| Doors, gate approaches and pickups | 8 | 2 | Detect the persistent player. Entry clearance checks include these areas. |
| Checkpoint areas | 0 | 2 | May share a safe marker. |
| Gate bars and light paths | 1 | 0 | Solid until opened, or one-way only while the required ability is active. |
| Block / tile terrain | 1 | 1 / 0 | Solid surfaces and tile one-way tops |
| Player / enemy bodies | 2 / 4 | 1 | Move against terrain. Contact alone causes no damage. |
| Player attack area | 0 | 4 | Ordinary enemy bodies, projectile areas and the captain’s hurtbox |
| [Captain body](enemies/captain.tscn) | 0 | 1 | Terrain movement only; the sword cannot hit both body and hurtbox |
| [Hurtbox](combat/hurtbox.gd) | 4 | 0 | Passes sword damage to [Health](combat/health.gd) |
| [Hitbox](combat/hitbox.gd) | 0 | 2 | Checks player overlap and attack path once per impact |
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

On an [accepted hit](player/player.gd#L401), Player updates the HUD, flashes, cancels the combo and applies knockback. The 250 ms stun blocks running, dashing and attack starts. Jump handling still runs during stun. Damage protection lasts 800 ms and uses a separate timer from dash protection. In isolated encounters the default melee, ranged and heavy attacks removed 15, 20 and 40 HP respectively. An immediate second hit was rejected in each case.

## State lifetime

| Event | Preserved | Reset or updated |
| --- | --- | --- |
| Door | Player identity, HP, HUD, camera, configured moves, damage protection, checkpoint and progression | Room actors and effects are replaced. Incoming entry becomes the local fall return. |
| Pit | HP, room, enemy state, death checkpoint and progression | [Player](player/player.gd#L489) returns to the local marker. The last touched beacon in this room can replace the entrance as the local return. |
| Beacon contact | HP and encounter state | Game records and autosaves the checkpoint in persistent play. Re-entry updates the local return and retries a failed save without a second activation event. |
| Lethal damage | Player identity, active checkpoint and progression | [Death](player/player.gd#L426) locks attacks. After 0.8 real seconds Game rebuilds the checkpoint room, revives the player at full HP and clears death feedback. Before a beacon is activated the start is the checkpoint. |
| R | Effects autoload, existing disk save | [Game](levels/game.gd#L77) switches to fresh practice. [Standalone levels](levels/level.gd#L5) reload as before. |
| Quit | Last successful autosave | Normal relaunch restores the saved checkpoint and progression, not HP, timers or exact position. Practice is discarded. |

If a checkpoint link breaks, [Game](levels/game.gd#L308) reports it and retries the initial entry once. If that link is also broken it revives at the current room's previously validated entrance. Original test scenes use Player's standalone death reload.

### Terrain and combat rules for room design

| Attack | Solid terrain | One-way ledge | Timing and protection |
| --- | --- | --- | --- |
| Player sword | Blocks hits on enemies and shots without consuming the swing | Allows hits | An exposed target can register once per swing. |
| Melee guard | Blocks damage | Allows hits | After a 500 ms warning the guard lunges. Its 120 ms swing retries a protected contact until the first accepted hit (15 HP). A hit during windup cancels it. |
| Heavy hammer | Blocks damage | Allows hits | A 1.1 s warning precedes a 100 ms downswing. One impact checks for 40 HP; a dodge avoids the whole slam. Ordinary hits cannot push or interrupt it. A finisher pushes without cancelling it. |
| Mage projectile | Bursts on contact | Also bursts on contact | Interrupting the 500 ms charge resets the first-shot delay to 1 s. A shot passes through a protected player, bursts on an accepted hit (20 HP) or sword strike, and expires after 4 s if it misses. |

For the default enemy scenes, initial detection uses the difference in feet height: up to 90 px for guards, 130 px for heavies and 160 px for mages. A roof 200 px above the street avoids initial detection by all three. This is not immunity after an attack starts. Check actual hitbox overlap and the line to each target when adding cover.

## Review follow-up and limitations

The pit camera, stale jump and wall damage findings were fixed at `577709e`. [AttackPath](world/attack_path.gd) checks terrain before registering overlapping player, melee and heavy hits. One-way platforms preserve attack reach. M1 fixed translated particles and moved travel and death policy into Game.

- The room catalog uses direct scene references. One room is active and at most one destination is staged. Large catalogs may eventually need measured loading budgets.
- Validation checks the actual destination before each transfer. It does not prove that every path in an authored room is reachable. Test links and enemy reach when changing layouts.
- The schematic uses authored positions for four rooms, not automatic graph layout. No in-game return to the title menu yet.
- Body reads internal player timers, Blade positioning and rotation depend on two scripts, and enemy variants share node paths. Preserve the existing physics order when editing these systems.

## Verification baseline

Unbound V and the doubled dash passed all 30 suites at 60 fps and five 300-frame scenes on a clean Godot 4.7.2 import. Unbound, fractured dash, movement, combo, combat, replay, walk/idle, placement, unlocks and Lightstep also passed at 30, 120 and 144 fps with 60 Hz physics. Unbound and fractured dash passed in Forward Plus. A 496-tick Village input sequence at 1152 × 648 showed two full combos in opposite directions, an angled single strike and three clear 300 px dashes including one airborne. The recording used a private SubViewport for local mouse input and no save writer. Technical verification does not establish visual acceptance.

Before doubling the distance, the provisional dash passed all 29 suites at 60 fps and five 300-frame scenes after a clean import. Dash, movement, placement, replay, walk/idle, combat and combo also passed at 30, 120 and 144 fps. In Forward Plus the dash test passed and a 340-tick Village recording matched `5a2ce4e` for player and camera positions, velocity, facing, grounded state, dash and invulnerability.

M4.7b passed all 28 suites at fixed 60 fps and five 300-frame scene checks after a clean Godot 4.7.2 import. Ten movement, combat and walk suites also passed at 30, 120 and 144 fps with physics at 60 Hz. Forward Plus footage at 1152 × 648 showed that the original rear boot stayed behind with interpolation both enabled and disabled. The revised legs alternate. Matched 515-tick replays against `550d280` preserved position, velocity, facing, jump, sword phases, hitbox and dash timing. Mouse position affects aim, so compare like-for-like cursor positions.

M4.7a passed all 26 suites at fixed 60 fps after a clean Godot 4.7.2 import. The menu, Run, Game and both standalone levels ran for 300 headless frames each. Map, navigation, backtracking, Belfry and Village also passed at 30, 120 and 144 fps. Forward Plus map captures were inspected at 1152 × 648, 1024 × 768 and 1680 × 720. A separate two-process menu check used a fresh private slot. Continue restored the key with the gate still sealed. Opening the map left both save hashes unchanged, then the return through the West Arch reached the gate and Crest.

Godot 4.7.2 imported clean M4.5 and M4.6 trees. All 24 baseline and 25 candidate suites passed at fixed 60 fps. The menu, Run, Game and both original levels completed 300 headless frames each. The cue suite also passed at 30, 120 and 144 fps and under Forward Plus at 1152 × 648. A separate WASAPI check captured non-silent output from all seven motifs on the Master bus at 48 kHz.

In M4.3 the wall and combat suites also passed at 30, 120 and 144 fps. Projectile timeouts use simulation time because hitstop can carry over between fixtures.

In M4.2, the Belfry and map suites also passed at 30, 120 and 144 fps and rendered at 1152 × 648 and 1024 × 768. The M3.5 menu and autosave suites also passed at 30, 120 and 144 fps. Two separate Forward Plus processes saved and resumed the reward route with an isolated slot. Both file hashes were unchanged after Continue. The two playthroughs share a [movement and capture driver](tests/route_driver.gd) and set HP to 10 so the next guard hit is lethal. M2 Forward Plus captures checked the signs, approach to the gate, high crossing, descent, shortcut, checkpoint and revival.

| Test | Coverage |
| --- | --- |
| [test_cues.gd](tests/test_cues.gd) | Event order, pause, muted rewards, beacon re-entry, blocked and rejected exits, revival, interrupted attacks, two cleave/fire cycles and one victory cue |
| [test_captain.gd](tests/test_captain.gd) | Market retry, sword contact, both attack warnings, fire damage and evasion, permanent victory, revisit, reload, failed save retry and malformed encounter rejection |
| [test_village.gd](tests/test_village.gd) | Walk through the junction, ignore E while paused, enter with E, save discovery, alert the guard, reach and reload Market, return on foot and bypass via the awning |
| [test_belfry.gd](tests/test_belfry.gd) | Continue from a private two-room v1 fixture, climb via ASCENT, check camera and discovery, restore at Crown, drop, return and revive after death |
| [test_navigation.gd](tests/test_navigation.gd) | Live terrain and edited tile, position and facing, arrival and checkpoint, masked signs, key-only reload, private file hashes, return detours, gallery drop, gate contact, high crossing, pit recovery and claimed yard |
| [test_map.gd](tests/test_map.gd) | Input isolation, guard freeze, restart and travel rejection, fresh controls, checkpoint changes, masked rooms, gate state, teardown and private-slot restore |
| [test_main_menu.gd](tests/test_main_menu.gd) | F5 scene, keyboard and mouse, initial focus, Continue, recovery, Practice, cancellation, changed slot and confirmed replacement |
| [test_autosave.gd](tests/test_autosave.gd) | Private slot, first visits, reward route, full-health resume, stale markers and IDs, failed writes, backup and unsupported saves, retry and R |
| [test_save_data.gd](tests/test_save_data.gd) | V1 JSON round trip, snapshot isolation, duplicate IDs, unsupported versions, malformed fields and rejection without partial mutation |
| [test_save_storage.gd](tests/test_save_storage.gd) | Private test directory, backup rotation, interrupted writes, damaged and incompatible files, size limits, blocked staging, mismatched read-back, failed rename and retry |
| [test_backtracking.gd](tests/test_backtracking.gd) | Complete movement-driven M2 route, both arches, high crossing, pit, guard death, revisit and R |
| [test_unlocks.gd](tests/test_unlocks.gd) | Locked gate, reverse seal, single collection, dead or unrelated bodies, checkpoint reload before and after opening, and fresh run |
| [test_lightstep.gd](tests/test_lightstep.gd) | Ability grant, independent one-way shapes, early release, both directions, coyote jumps, camera clearance, attempted aerial bypass and dash chains in all three levels |
| [test_rooms.gd](tests/test_rooms.gd) | Ten round trips, alternate start, persistent identity, HP, camera bounds at three aspect ratios and projectile cleanup |
| [test_room_validation.gd](tests/test_room_validation.gd) | Unknown room, absent entry, duplicate player, unsafe spawns, pickup overlap, missing IDs, duplicate pickup, concurrent requests, valid retry and committed visits only |
| [test_checkpoint.gd](tests/test_checkpoint.gd) | Initial checkpoint, competing damage and travel, hitstop, reuse, broken checkpoint and restart during death |
| [test_playthrough.gd](tests/test_playthrough.gd) | Movement-driven Bridge → Sanctum → Bridge, pit, actual guard attack and full-health revival at the lit beacon |
| [test_placement.gd](tests/test_placement.gd) | Translated effects, travel lock, transient resets, HUD and revival |
| [test_respawn.gd](tests/test_respawn.gd) | Pit camera, released jump, held auto-jump and normal buffering |
| [test_attack_walls.gd](tests/test_attack_walls.gd) | 2 and 32 px walls, simultaneous shot contact, raised targets, pass-through ledges versus solids, exposed targets and sword cleanup |
| [test_combat.gd](tests/test_combat.gd) | Rooftop versus street detection, interrupts, hit windows, dash and damage protection, heavy resistance, shot dodge and expiry |
| [test_combo.gd](tests/test_combo.gd) | Phases, pose anchors, buffering, cancellation and one two-damage finisher against a synthetic physics target |
| [test_movement.gd](tests/test_movement.gd) | Collider, facing, jump, dash, recovery and pose reset |
| [test_unbound.gd](tests/test_unbound.gd) | Default player, animated idle and flame, full stride both ways, two directed combos, peak tip positions in hitbox space, timing and return to movement |
| [test_fractured_dash.gd](tests/test_fractured_dash.gd) | Both directions, ten poses over 300 px, flame changes, hitbox separation, wall and jump interruption, air dash, travel freeze and placement |
| [test_gait.gd](tests/test_gait.gd) | Archived gait: 1,000 phase samples for planted heels and toes, swing clearance, limb reach, weight transfer, grip and seam |
| [test_smooth_walk.gd](tests/test_smooth_walk.gd) | Archived mesh, flame animation, grip travel, stationary hitbox, afterimage and atlas transitions |
| [test_walk_idle.gd](tests/test_walk_idle.gd) | Archived walk: signed travel, wall contact, interrupted stops, idle, pose priority and turns |
| [test_walk_interpolation.gd](tests/test_walk_interpolation.gd) | Archived mesh: render samples between physics poses, planted foot, loop continuity, shared flash and tint |
| [test_walk_replay.gd](tests/test_walk_replay.gd) | Village input sequence with exact acceleration, braking, jump, three-hit combo and dash checks |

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
& $godot --headless --path . --log-file "$logs/menu.log" --fixed-fps 60 --quit-after 300
if ($LASTEXITCODE) { throw 'Failed main menu' }
foreach ($level in 'run', 'game', 'test_level', 'tile_level') {
    & $godot --headless --path . --log-file "$logs/$level.log" --fixed-fps 60 --quit-after 300 "res://levels/$level.tscn"
    if ($LASTEXITCODE) { throw "Failed $level" }
}
Get-ChildItem -LiteralPath $logs -Filter '*.log' | Select-String 'ERROR|WARNING|TESTS: (PASS|FAIL)'
```

Check for engine errors and each suite's PASS line. The following command records the Village walk, stop, reversal, jump, combo and dash with the real player and camera. Enemy processing is disabled for this replay. It creates no game save. To compare another revision, use the same replay script and a fresh output path.

```powershell
& $godot --path . --windowed --resolution 1152x648 --fixed-fps 60 --disable-vsync --write-movie "$logs/walk.avi" --log-file "$logs/walk-movie.log" --script res://tests/test_walk_replay.gd
if ($LASTEXITCODE) { throw 'Walk replay failed' }
```

To replay the routes with graphics, use the commands below from the same PowerShell session. Omit `-- --capture-route` to skip PNG output. Captures go to the ignored `.godot/route_*.png` paths and a repeat run replaces them. The M2 run uses the prefix `route_m2_`.

```powershell
& $godot --path . --log-file "$logs/cues.log" --resolution 1152x648 --fixed-fps 60 --script res://tests/test_cues.gd -- --capture-route
& $godot --path . --log-file "$logs/captain.log" --resolution 1152x648 --fixed-fps 60 --script res://tests/test_captain.gd -- --capture-route
& $godot --path . --log-file "$logs/village.log" --resolution 1152x648 --fixed-fps 60 --script res://tests/test_village.gd -- --capture-route
& $godot --path . --log-file "$logs/belfry.log" --resolution 1152x648 --fixed-fps 60 --script res://tests/test_belfry.gd -- --capture-route
& $godot --path . --log-file "$logs/map.log" --resolution 1152x648 --fixed-fps 60 --script res://tests/test_map.gd -- --capture-map
& $godot --path . --log-file "$logs/navigation.log" --resolution 1152x648 --fixed-fps 60 --disable-vsync --script res://tests/test_navigation.gd -- --capture-route
& $godot --path . --log-file "$logs/render.log" --resolution 1280x720 --fixed-fps 30 --script res://tests/test_playthrough.gd -- --capture-route
& $godot --path . --log-file "$logs/backtracking.log" --resolution 1152x648 --fixed-fps 60 --script res://tests/test_backtracking.gd -- --capture-route
```
