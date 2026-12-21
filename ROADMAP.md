# Kill The Humans — development roadmap

## M4.7b — Player walk (reopened)

**Unbound V is integrated; human review is open.** The user rejected the earlier walk at `6c8f8ef` as unnatural and practically unchanged despite passing tests. Keep that version recoverable but out of review videos. The current review covers the whole player and the longer dash.

- [x] Compare the original gait with interpolation on and off. Both kept the same leg forward. The revised walk alternates support, rolls through contact, shifts the player's weight and keeps the sword attached to the gauntlet.
- [x] Inspect the [Village replay](tests/test_walk_replay.gd) at gameplay zoom across 30, 60, 120 and 144 fps. Check starts, stops, reversals, foot placement and loop seams. Preserve the response to movement, jump distance, combo phases and dash duration. [Technical verification](ARCHITECTURE.md#verification-baseline) passed.

- [x] Select a direction from the Unbound V studies: C / The Unbound, with floating fragments. This is a concept choice, not combat approval.
- [x] Art direction for attacks: user rejected VI and selected Unbound V / C for an isolated animation test.
- [x] User approved the Unbound V / C downcut, rising slash and finisher study. The in-game presentation follows the original combat windows and aim. Approval of the study is separate from approval in play.
- [x] Keep the eyes-only face and animate the green flame independently. Verified the continuous 12-drawing cycle through idle, movement, jump, dash and all three attacks in the Village recording.
- [x] Demonstrate an isolated Unbound V / C run and living flame beside the current walk on the same Village path (`Kindle-xg6ad38x`). The study uses the recorded controller speed, not new movement tuning.
- [x] First run review: user liked the moving fragments but rejected the open palms and insufficient flame motion. Keep the fragment path and attack animations.
- [x] Corrected Unbound V run (`Fists-39sgw24o`) accepted for now as the locomotion reference.
- [x] User accepted the Unbound V hands (`Facet-xx0j6t2l`), including the simpler angular fingers on the non-attacking hand. Preserve both thumbs, the fists on reversals and the casting hand.
- [x] Render the isolated fractured dash (`Wisp-9yobgakh`) at normal speed, Village scale and quarter speed. Check both directions, flame continuity, armor reassembly and return to running against the recorded controller timing.
- [x] Integrate the fractured dash provisionally. The user requested refinement later. A non-fractured Unbound dodge with afterimages remains available.
- [x] Integrate the selected character, idle, run, jump, landing and aimed three-hit combo. Verify attack timing, visible reach in both directions, interrupted movement and the return to idle. Run full regressions and record actual gameplay.
- [x] Double clear dash distance from 150 to 300 px on the ground and in the air. Keep duration, cooldown and protection unchanged. Check wall contact, the sealed passage and the triple air-dash route.
- [ ] Revisit the dash after playtesting: track the flame at normal speed, distinguish leading plates from a damaging attack, and smooth reassembly into the chosen run. Visual quality and gameplay feel remain open.
- [ ] Get human feedback at normal speed on running, starts and stops, attack range, the non-damaging finisher scatter and control on short platforms. Do not mark M4.7b accepted on automated results. M4.7c and later revisions are not authorized.

## M4.7a — Directional map

- [x] Implement and verify the local terrain view alongside the regional overview. Show position, facing, entry, checkpoint, landmarks, exits and lock requirements. Mask unvisited destinations. Guide the Sun Key holder back to the known west gate and show the passage opening on contact. [Technical checks](ARCHITECTURE.md#verification-baseline) passed.
- [ ] Observe an unfamiliar player identify their location and the exit back, reach the gate without coaching, then explain what changed when it opened. Record which signs and map cues they used. M4.7 remains open pending human feedback.

### Planning summary before M4.7a

M1 and M2 completed on 15 December 2026. [ARCHITECTURE.md](ARCHITECTURE.md) covers the running game, [room setup](ARCHITECTURE.md#add-a-room-in-the-godot-editor), [unlock setup](ARCHITECTURE.md#author-a-permanent-reward-or-shortcut) and [test commands](ARCHITECTURE.md#verification-baseline). M3 passed acceptance. M4.1 through M4.6 passed technical review. M4.7 remains open after the first playtest. The [revision plan](#first-playtest-revisions) prioritized navigation first. The status above supersedes that initial plan.

## M1 — two connected rooms and a checkpoint • complete

**Run [Game](levels/game.tscn) directly for a fresh practice route.** The Bridge and Sanctum have independent tile maps, bounds, exits and named entrances. The game keeps a single player, camera and HUD across both rooms. All existing moves remain available.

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

**M1 handoff.** The checkpoint belongs to the current run. M2 builds on the room IDs, safe entries and recovery rules above.

## M2 — make backtracking rewarding • complete

**The Sun Key opens a branch on the Bridge.** The branch contains the Lightstep Crest and a second connection to the Sanctum. Both rewards, the open passage and Lightstep survive room changes, pits and death during the run.

| Acceptance criterion | Verified outcome |
| --- | --- |
| Discover the lock and reward | The west gate and crest are visible from the Bridge start. The bars stop a dash. The roof stops an approach from the upper ledge with an air jump and three dashes. Contact gives directions to the key beyond the Sanctum beacon. |
| Make the return matter | Taking the Sun Key leaves the east Sanctum arch sealed. Returning through the original route and touching the Bridge gate opens both shortcut arches. Either direction lands clear of the opposite door. |
| Record permanent changes once | [RunProgress](levels/run_progress.gd) separately tracks collected IDs, unlocked abilities and opened shortcuts. Repeated grants do nothing. A dead body, unrelated actor or preview cannot take an item. The first overlap batch on revival cannot grant a pickup at the old position. |
| Change how the Bridge plays | The Lightstep Crest turns three sets of faint wings into one-way platforms. Both directions work with two 160 px climbs. Camera framing shows the guard and pit below. The original ledge, ground encounter, pit and door remain playable. |
| Preserve movement | Early release stays below the step. Coyote jumps preserve the extra jump. The air jump restores dash and a third dash works after cooldown. Both original test scenes passed the same air sequence. |
| Recover and revisit | The [input playthrough](tests/test_backtracking.gd) takes the shortcut both ways, crosses above the pit, falls on the lower route, dies to the guard, revives at the beacon and returns through the cleared branch. R restores the lock, both pickups and dormant platforms. |
| Verify the milestone | Clean Godot 4.7.2 import, fifteen automated suites and 300 headless frames in each playable scene. Both playthroughs and the new tests passed at fixed 30, 60, 120 and 144 fps. Reviewed Forward Plus captures at 1152 × 648 and 1024 × 768. A separate 50-round-trip shortcut check retained one player, one active room and stable node counts. |

### Repeat the backtracking playtest

1. Run `levels/game.tscn` directly for practice. Walk left into the gate to read the hint. Follow the original route right to the Sanctum and light the beacon.
2. Walk farther right to take the Sun Key. Check that the arch there still directs you to the Bridge. Jump back onto the dais, leave through the west arch and retrace the Bridge to its west end.
3. Walk through the gate to take the Lightstep Crest. Keep going left through the newly opened arch. Walk right through its partner to return to the Bridge start.
4. Jump right onto the first glowing step, then onto the high path. Run above the guard and gap. Cross back in the other direction or take the original east door. On the lower route, fall into the pit and then let the guard exhaust your HP.
5. From the lit beacon, take the shortcut on the right. Confirm that the bars are open, both rewards are gone and the glowing path still works. Press R and confirm that the gate locks again.

**Intentional shortcuts.** The original guard bypass and running pit jump remain available immediately. After the crest, a timed double jump from below either end can skip the first light step. See [traversal measurements](ARCHITECTURE.md#traversal-measurements-for-room-design).

**M2 handoff.** Original transient behavior remains available in practice. F5 opens the [main menu](ui/main_menu.tscn); R in gameplay starts unsaved practice.

## M3 — resume safely after quitting • acceptance passed

Target: one versioned save in `user://`. [Run](levels/run.tscn) connects Game to the [file service](save/save_manager.gd). The menu passes its store to Run only for persistent play.

- [x] **M3.1 — Data model.** [SaveData v1](save/save_data.gd) round-trips the checkpoint IDs, collected items, abilities, shortcuts, visited rooms and unique encounter flags through JSON. Only committed rooms count. [Tests](tests/test_save_data.gd) cover duplicate IDs, malformed data, unsupported versions and independent restoration. Clean import, 16 suites and three 300-frame scene checks passed. Keep live nodes, paths, timers, particles, transient enemies and positions out of saves.
- [x] **M3.2 — Safe file storage.** Verified staged bytes and schema before rotation, last-known-good recovery, preservation of damaged and unsupported files, and error returns. [Isolated tests](tests/test_save_storage.gd) include failed quarantine and retry. Two Godot processes wrote and reopened the same snapshot. All 17 suites and three scene checks passed. Add migration tests whenever the schema changes.
- [x] **M3.3 — Gameplay integration.** Autosave on new visits, checkpoints, rewards and shortcuts. Resume with catalog checks, safe fallback, visible errors and retry. R starts unsaved practice. [Gameplay tests](tests/test_autosave.gd) passed at 30, 60, 120 and 144 fps. Two graphical processes verified persistence using a private slot. Independent review passed.
- [x] **M3.4 — New Game and Continue.** [Menu tests](tests/test_main_menu.gd) cover Continue, recovery, protected Practice, cancellation and changed saves. The clean candidate passed 19 suites, five scene checks, a two-process graphical relaunch and independent review. The original levels remain playable.
- [x] **M3.5 — Acceptance.** The [save acceptance checks](ARCHITECTURE.md#m35--save-acceptance) passed on private slots, including the full route across two graphical launches, damaged and unsupported files, removed markers and write retry. Independent review passed. No runtime changes required.

**Exit test.** Quit and relaunch after the M2 route. Continue at the correct checkpoint with the same unlock and shortcut. Test missing, truncated, older and newer saves, removed markers and failed writes. Recover without trapping the player or silently erasing valid progress.

## M4 — prove one complete region

**World direction: expand horizontally.** Build the main route through village streets, city districts and castle courtyards. Keep the Belfry as an optional landmark. Use short climbs for alternate approaches, overlooks and rewards, not as the default link between settlements.

- [x] **M4.1 — Discovery map and pause.** M or Esc pauses the two-room route. The [map](ui/region_map.gd) displays committed visits, current room, active checkpoint and locked or open paths. [Tests](tests/test_map.gd) cover input isolation and persisted progress. All 20 suites, five scene checks and independent review passed.
- [x] **M4.2 — Vertical branch.** [Belfry](levels/rooms/belfry.tscn) adds the Great Bell, Crown checkpoint and a drop to the return arch. [Route tests](tests/test_belfry.gd) verify the climb, three-room map, backtracking, prior saves and revival. All 21 suites, five scene checks and independent review passed.
- [x] **M4.3 — Terrain and combat regression tests.** Documented [terrain rules](ARCHITECTURE.md#terrain-and-combat-rules-for-room-design). [Wall](tests/test_attack_walls.gd) and [combat](tests/test_combat.gd) tests cover thin walls, one-way platforms, elevation, interrupts, protection, heavy resistance and projectile cleanup. All 22 suites, five scene checks and independent review passed. No balance or timing changes.
- [x] **M4.4 — Village street.** [Village](levels/rooms/village.tscn) connects to the Sanctum with a marked E arch. [Route tests](tests/test_village.gd) cover the road in both directions, optional shop roof, Market checkpoint reload and map without entering the Belfry. All 23 suites, five scene checks and independent review passed.
- [x] **M4.5 — Unique encounter.** [Captain Vesper](enemies/captain.gd) guards the Watchyard east of Market. [Encounter tests](tests/test_captain.gd) cover both phases, retry, revisit, saved victory (`captain_vesper`) and the returning street guard. All 24 suites, five scene checks and independent review passed.
- [x] **M4.6 — Visual and audio cues.** [Seven motifs](effects/cues.gd) accompany attack warnings, rewards, blocked exits, arrivals and beacon activation. [Cue tests](tests/test_cues.gd) cover muted play, timing and duplicate suppression. All 25 suites, five scene checks and independent review passed.
- [ ] **M4.7 — First playtest and revision.** First player feedback received. The scripted route and cross-process Continue passed on the original build, but the map did not provide direction. The report does not confirm an unaided clear or resume. Keep the milestone open for revisions and a fresh [observed playtest](PLAYTEST.md).

### First playtest revisions

**Priority: make one village worth exploring before building more settlements.** The checks above record what worked technically on the original build. They do not establish that the walk looks natural, navigation is clear or combat is satisfying. The decisions below supersede earlier design targets where they conflict.

#### First — fix the basics on the current route

- [ ] **M4.7a — Directional map (implemented; human check pending).** Keep the regional overview, but give M a local view of the current stretch. Show the player's position and facing, actual left/right exits, landmarks, checkpoint, blocked routes and what opens them. Distinguish having the Sun Key from opening the gate. Once the key is collected, point back to the known west gate without revealing unexplored rooms. Use the same names and symbols on signs and map. **Pass:** a new player can say where they are, which exit leads back and what changed after the unlock, then reach the gate without coaching.
- [ ] **M4.7b — Unbound V (integrated; human review pending).** Check foot contact, weight transfer, both hands, starts, stops, reversals and the loop seam. **Pass:** explicit user approval at gameplay zoom and normal speed, including the three-hit combo and 300 px dash. Preserve input response, attack timing and jump distance.
- [ ] **M4.7c — Solid overhead surfaces.** Jump-through ledges were deliberate. Change the rule: a platform overhead stops an upward jump. Prototype the shop roof first. Give each upper path a reachable edge, stair or side approach before changing its collision. Audit Bridge, Sanctum, Belfry and active Lightstep spans individually. Do not flip the shared tileset globally. **Pass:** head contact stops ascent, landing from above works, both directions and checkpoint escapes remain possible, and new ceilings neither trap the player nor let attacks pass through solid cover.
- [ ] **M4.7d — More responsive enemies.** Start with the common guard: a quick close strike and a longer committed lunge selected by distance. Vary follow-ups and recovery based on the player's positioning. Give each attack a distinct tell, a dodge and a punish window. Then test Vesper's fixed cleave/fire sequence and add a positional alternative if the same response still wins every exchange. **Pass:** players must adapt, can explain why they were hit and can evade with sound off. Avoid a global speed increase or random, unreadable hits. Check interrupts, repeated windups and death during a warning.

#### Next — improve the Village before expanding the world

- [ ] **M4.7e — Village layout and landmarks.** Block out a longer horizontal route: **entrance street → market stalls → public square with a statue fountain → broad steps → raised Watchyard entrance**. Give the square a side lane that loops back before the steps. Place carts, shopfronts and laundry where they distinguish streets, not as filler. Keep Market safe and the boss arena level. Stairs should work by walking in either direction, without repeated jumps. **Pass:** two distinct approaches rejoin, the fountain helps players orient themselves on M and in the world, and players can return from the Watchyard. Test the layout before final art.
- [ ] **M4.7f — Fleeing villagers.** Populate the market and square with a small group of noncombatants. Give them ordinary activities, visible alarm on seeing the monster, a flight route to shelter and a calm state when safe. Place escape routes after the street layout works. **Pass:** villagers react to sight, not through solid walls; they never attack, jam stairs, block exits or crowd the boss fight. Defer schedules, dialogue and a full town simulation.
- [ ] **M4.7g — Retest before M5.** Check navigation and movement as soon as their revisions are playable. Then use a newly packaged, isolated build for the full route with an unfamiliar player. Record wrong turns, coaching, response to attack tells, ability to describe the village by landmarks, and the actual quit/Continue result. Keep unresolved blockers visible.

**Room scope.** `test_level.tscn` and `tile_level.tscn` are standalone sandboxes. Bridge, Sanctum and Belfry are connected playable rooms, not confirmed final geography. Keep them available for regression testing and existing saves; do not remove or fully dress them yet. Use the Village as the first candidate for a finished settlement. Keep the Belfry optional.

**Exit test.** A player can discover the gate, find the reward, navigate back using the map, finish the encounter, quit and resume without repeating a permanent reward or getting locked in.

## M5 — scale production and release checks

Start wider production after the revised region passes the human exit test. Do not extend the world to compensate for a street that still feels empty.

**Deferred progression, not prerequisites for M4.** Keep the Sun Key and Lightstep Crest as progression pickups. First prototype one additional active monster ability with a meaningful combat or traversal use. Design a broader ability set, collectible and usable items, equipment and an inventory only once there are real choices to manage. Review controls, balance and save compatibility before expanding those systems. Larger enemy rosters, deeper civilian behavior and additional cities and castles also wait until the Village works.

| Workstream | Evidence to require before expanding |
| --- | --- |
| Room creation | A reusable room template and validator catch duplicate IDs, missing destinations, unreachable required entries, obstructed spawns and broken return paths. A new room needs no edits to Player or enemy scripts. |
| Content and tuning | Reuse the background and tile resources. Extract shared stats, behavior or UI only where repeated edits justify it. A second region uses the same travel, reward, encounter and save contracts. |
| Usability | Test remapping, controller aim alongside mouse aim, shake reduction, audio levels, pause and readable HUD at supported resolutions. Verify gameplay input cannot leak through menus. |
| Performance and delivery | Profile representative rooms, transitions and repeated visits on target hardware. Check frame time, memory and node counts before adding streaming or pooling. Add export presets and run import, tests and an exported build from a clean checkout. |

**Release check.** Complete a new run and an upgraded save in an exported build. Test every mandatory gate in both travel directions, checkpoint recovery around major encounters and a full quit/continue cycle.

## Working agreement

Update [PROGRESS.md](PROGRESS.md) before major tasks and all four [handoff documents](AGENTS.md#step-handoff) after each completed step. Run the [baseline checks](ARCHITECTURE.md#verification-baseline) plus the milestone's acceptance tests. Save a scoped Git checkpoint for each verified feature. Keep unrelated changes out. Revisit the roadmap after each playable milestone, using observed failures and playtest feedback to set priorities.
