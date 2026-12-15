# Kill The Humans — development roadmap

Planning baseline for `ef26f45`, 15 December 2026. [ARCHITECTURE.md](ARCHITECTURE.md) documents existing mechanics, reproduced issues and the test baseline. Everything below is proposed work.

## M1 — two connected rooms and a checkpoint

**Recommended next milestone.** Leave one room, activate a checkpoint in the other, return through the correct entrance, then die and recover at that checkpoint with one player, one camera and one HUD.

Build a small greybox route using existing tiles. Give A a pit and an optional melee encounter away from both entry markers so the player can test lethal damage on return. Keep all current moves available. Today the scene being replaced owns the player, HUD, camera, enemies and spawn. Every later unlock, map marker and save depends on deciding what survives a room change.

```text
Room A                                  Room B
start → safe ledge → pit → east exit ↔ west entry → checkpoint
            ↓                                           ↑
      melee encounter                       death return once lit
```

### Build order

Each row is a small, separately testable checkpoint. Keep both existing levels independently runnable. Use a separate playable scene for the route while these contracts settle.

| Step | Change | Acceptance check |
| --- | --- | --- |
| 1. Protect recovery | First capture the two pit failures in tests. Give teleport a single path for placement, velocity, queued input, combat cancellation, animation, interpolation and camera smoothing. Handle translated particle parents. | A released jump near the fall limit never fires at spawn. The player is visible on the first controllable frame. Normal held auto-jump, double jump, dash and combos still work. Effects appear at the feet with a translated parent. |
| 2. Establish ownership | Add a persistent game scene with one existing Player instance and a replaceable room child. Keep Camera2D and HUD under Player. New rooms own terrain, bounds, hazards, enemies, transient effects and named `Marker2D` entries. | Start in either room. Exactly one player group member, active camera and HUD exist. No room contains a second Player. The original scenes still start directly. |
| 3. Connect the two exits | Give rooms stable IDs and each exit a destination room and entry ID. Resolve and validate the destination before removing the current room. Lock input and overlapping triggers, swap outside the physics callback, apply bounds, place the player safely, then unlock. | Cross A → B → A ten times. HP follows the player. No bounce back, duplicate callbacks or stale enemy targets. Repeat with a projectile in flight to check cleanup. A bad destination leaves the source playable and reports the broken link. |
| 4. Separate falls, death and restart | Give the game scene authority over room travel and recovery. Let Player request death recovery once. Replace global depth assumptions in new rooms with authored hazard areas or room-relative limits for player and enemies. | Fall in A after activating B's checkpoint, then die in A. The fall returns locally and the death returns to B. Test restart during death, damage at a doorway, and entering during hitstop. Exactly one recovery wins. |
| 5. Prove the route | Add a headless route test and a rendered playthrough. Validate spawn clearance with the 42 × 96 collider, camera limits at two aspect ratios and safe re-entry from both directions. | Existing five suites, both original level smoke checks and new recovery and route tests pass. No softlock, off-screen spawn, residual attack or unexpected HP refill. |

### Proposed state rules for the prototype

| Event | Player and world behavior |
| --- | --- |
| New run | Start at A's safe marker with full HP, all current moves and A as the fallback checkpoint. |
| Doorway | Keep HP and earned progress. Reset transient motion and action requests. Spawn outside the return trigger. Recreate ordinary enemies on room entry. |
| Pit | Keep current HP and enemy state, as in TestLevel. Return to the current room's last safe marker. Never replace the active death checkpoint with a pit return. |
| Checkpoint | Remember the room and marker in memory. Place it outside enemy reach. |
| Death | Return at full HP to the active checkpoint. Rebuild ordinary encounters. Retain earned permanent progress once introduced. |
| R | Preserve full scene restart in the original levels. Treat R as an explicit debug reset of the new route. Keep it separate from future save deletion. |

Use one transition owner. A small room catalog can map stable IDs to `PackedScene` resources. Place new rooms at a consistent origin and set camera limits from room metadata. Scope projectiles and particles to the departing room or clear them explicitly. Disable both input polling and event buffering while transferring control. Restore play on a failed transfer. Keep the checkpoint in memory until the route is reliable.

**M1 is complete when the entire playtest works from a cold start.** No disk save, new move, combat rewrite or finished environment art is needed for that proof.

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
