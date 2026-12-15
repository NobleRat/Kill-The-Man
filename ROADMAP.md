# Kill The Humans — development roadmap

M1 completed on 15 December 2026. [ARCHITECTURE.md](ARCHITECTURE.md) covers the running game, [room setup](ARCHITECTURE.md#add-a-room-in-the-godot-editor) and [test commands](ARCHITECTURE.md#verification-baseline). M2 and later milestones remain proposals.

## M1 — two connected rooms and a checkpoint • complete

**F5 starts [Game](levels/game.tscn).** The Bridge and Sanctum have independent tile maps, bounds, exits and named entrances. The game keeps a single player, camera and HUD across both rooms. All existing moves remain available.

```text
Bridge                                      Sanctum
Start → high path → pit → EastDoor    ↔    WestDoor → raised beacon
        guard below       East marker       West marker
```

| Acceptance criterion | Verified outcome |
| --- | --- |
| Safe recovery and effects | Placement clears motion, input requests, combat, poses and interpolation. Held auto-jump and ordinary jump buffering still work. Translated particles appear at the player's feet. |
| One owner | Both start pairs work. One player, camera, HUD and active room remain after ten round trips. The two original levels still run directly. |
| Bidirectional travel | Contact with each arch activates its configured destination. HP and player configuration persist. Old actors, projectiles and effects leave with their room. No immediate return trigger. |
| Reject broken links | Unknown rooms, missing entries, duplicate players, obstructed or unsupported spawns, out-of-bounds markers and door overlaps were rejected. The source remained playable and a valid retry succeeded. |
| Distinct recovery paths | Pits return locally with HP and encounter state intact. Touching the Sanctum beacon records a death return without healing. Death restores full HP and rebuilds the encounter. R starts fresh. |
| Competing events | Tested lethal damage on the exit step, nonlethal damage during hitstop, restart during death, broken checkpoint fallback and repeated beacon contact. |
| Camera and playthrough | Headless camera checks at 16:9, 4:3 and ultrawide. Rendered the route with Forward Plus at 1024 × 768 and 1280 × 720. Reviewed the bypass, pit, return trip, activation and revival. |
| Regression baseline | All twelve suites passed after clean import in Godot 4.7.2. Game, TestLevel and TileLevel each passed 300 headless frames. |

### Repeat the acceptance playtest

1. Start at `bridge / Start`. Jump onto the one-way path over the guard, jump the gap and walk into the right arch.
2. From `sanctum / West`, jump onto the raised platform. Touch the diamond. It turns cyan and reads “CHECKPOINT LIT”.
3. Walk left through the arch. Fall into the gap. Confirm the player returns to `bridge / East` with unchanged health and the same guard.
4. Jump back over the gap and let the guard exhaust the player's HP. Confirm the player returns at `sanctum / Beacon` with full health. Restart with R and confirm the run begins back on the Bridge.

**Stopping point.** The checkpoint belongs to this run only. Disk saves, progression gates and further regions have not been started.

## M2 — make backtracking rewarding

Depends on M1's IDs, safe entries and recovery rules.

- Add a visible blocked branch in A. Put one permanent unlock in B that makes the branch usable on return. A simple key or switch proves the world-state path while leaving current movement intact.
- Add an interaction or pickup contract, clear feedback for unmet requirements and a session record for collected IDs, unlocked abilities and opened shortcuts. Keep these facts separate from temporary dash cooldowns and remaining air jumps.
- Follow the key or switch with one traversal unlock that changes how the player crosses a familiar space. For example, let the pickup activate lift platforms in previously visited shafts. Keep the baseline jump and dash available. Tune with the [measured jump and dash examples](ARCHITECTURE.md#traversal-measurements-for-room-design). Check both directions, early release, coyote jumps, air-jump dash refresh and repeated air dashes. Record intentional shortcuts.

**Exit test.** See the blocked route, reach B, unlock it, return, open the shortcut, die and revisit. The reward cannot be duplicated, the return path remains usable and a fresh run starts locked. The original test levels retain every ability.

## M3 — resume safely after quitting

Depends on M2 defining durable state. Start with one versioned save in `user://`.

- Store checkpoint room/entry IDs, permanent unlocks, collected item IDs, shortcut and unique encounter flags, and visited rooms. Keep live nodes, scene paths, timers, particles, transient enemies and raw world positions out of the save.
- Choose save moments explicitly. Start with checkpoint activation and permanent rewards. Write a temporary file, validate it and retain a last-known-good copy before replacing the active save. Handle failed writes visibly.
- Add New Game and Continue. Validate IDs against the room catalog, define safe fallback placement, and preserve unsupported or damaged files for recovery. Use a migration test whenever the schema changes.

**Exit test.** Quit and relaunch after the M2 route. Continue at the correct checkpoint with the same unlock and shortcut. Test missing, truncated, older and newer saves, removed markers and failed writes. Recover without trapping the player or silently erasing valid progress.

## M4 — prove one complete region

Depends on reliable traversal and persistence. Expand the route into a small interconnected region with a vertical branch, a landmark, a shortcut and one distinct encounter reward.

- Derive a discovery map from the same room IDs, connections and visited flags. Mark current room, checkpoints and blocked paths. Add pause and map controls that suppress gameplay input.
- Set a terrain rule for each attack type. Cover thin walls, one-way platforms, vertical separation, interrupted windups, protected hits and projectile cleanup with tests. Preserve current hit timing and heavy enemy resistance unless a deliberate balance change is approved.
- Give a unique encounter a stable defeat ID. Check entry, failure, retry and revisit. Add readable visual and audio cues for threats, rewards, exits and checkpoint activation.
- Playtest the route with someone unfamiliar with it. Watch where they lose orientation or miss the reason to return.

**Exit test.** A player can discover the gate, find the reward, navigate back using the map, finish the encounter, quit and resume without repeating a permanent reward or getting locked in.

## M5 — scale production and release checks

Start wider production after the region survives a full playthrough.

| Workstream | Evidence to require before expanding |
| --- | --- |
| Room creation | A reusable room template and validator catch duplicate IDs, missing destinations, unreachable required entries, obstructed spawns and broken return paths. A new room needs no edits to Player or enemy scripts. |
| Content and tuning | Reuse the background and tile resources. Extract shared stats, behavior or UI only where repeated edits justify it. A second region uses the same travel, reward, encounter and save contracts. |
| Usability | Test remapping, controller aim alongside mouse aim, shake reduction, audio levels, pause and readable HUD at supported resolutions. Verify gameplay input cannot leak through menus. |
| Performance and delivery | Profile representative rooms, transitions and repeated visits on target hardware. Check frame time, memory and node counts before adding streaming or pooling. Add export presets and run import, tests and an exported build from a clean checkout. |

**Release check.** Complete a new run and an upgraded save in an exported build. Test every mandatory gate in both travel directions, checkpoint recovery around major encounters and a full quit/continue cycle.

## Working agreement

Update [PROGRESS.md](PROGRESS.md) before and after major tasks. Run the [baseline checks](ARCHITECTURE.md#verification-baseline) plus the milestone's acceptance tests. Save a scoped Git checkpoint for each verified feature. Keep unrelated changes out. Revisit the roadmap after each playable milestone, using observed failures and playtest feedback to set priorities.
