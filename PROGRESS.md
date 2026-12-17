# Kill The Humans — Progress

## Completed tasks
- Inspected the project configuration, Godot version, input actions, and collision layers.
- Created AGENTS.md and this progress log. Verified that a fresh Hermes session started in `A:\Kill-The-Man` reproduced all ten rules without tool calls.
- Inspected the scripts, scenes, shaders, settings, art references, tests and historical notes at `ef26f45`. The previously reported uncommitted work was committed before this review. The index and working tree were clean at intake.
- Verified a fresh import, all five existing test scripts and 300 headless frames per playable level in an isolated copy with Godot 4.7.2. Also checked traversal, enemy damage, fall recovery, death and restart with temporary probes.
- Completed the initial review on 15 December 2026. [ARCHITECTURE.md](ARCHITECTURE.md) records ownership, mechanics, technical debt, reproductions and repeatable checks. [ROADMAP.md](ROADMAP.md) sequences the next five milestones with acceptance tests. Verified the documented test commands with isolated logs. No gameplay, scene, asset, test or settings changes.
- Reproduced the off-screen camera and queued jump at the TestLevel pit. Reset the camera and jump buffer in `_respawn()`. New `test_respawn.gd` passed at normal speed and fixed 30, 60, 120 and 144 fps, including immediate visibility and held auto-jump.
- Blocked player, melee and heavy hits through solid terrain. [AttackPath](world/attack_path.gd) checks each overlapping target before damage or hit registration. The current one-way platforms remain passable to these attacks. Ranged shots already stopped at walls and their code is unchanged.
- Verified the three fixes against `1f57ed8` on 15 December 2026. Both [respawn](tests/test_respawn.gd) and [wall](tests/test_attack_walls.gd) regression suites failed on that baseline and passed after the fixes, including ordinary landing buffers, projectile interactions and exposed targets. Both passed at fixed 30, 60, 120 and 144 fps.
- Clean Godot 4.7.2 import, all seven automated suites and 300 headless frames each of TestLevel and TileLevel passed without errors or warnings. Separate input and AI checks matched the review's jump heights, dash distance and unblocked enemy damage. Behind the 32 px wall the player retained 100 HP.

- M1 placement stage from `577709e`. Unified player placement, travel input lock, optional death handoff and room-owned effects. Fixed particle placement under translated parents. All eight suites and both original level smoke checks passed on a fresh import.

- M1 travel stage. `levels/game.tscn` owns one player and a room catalog. Bridge and Sanctum use editable tile layers, entry markers and bidirectional doors. A separate physics world checks clearance, floor, triggers and bounds before replacement. All ten suites and three scene smoke tests passed, including ten round trips, three viewport shapes, projectile cleanup and invalid destinations.

- M1 recovery stage. F5 now starts the connected route. The Sanctum beacon stores an in-memory death return. Pits keep room state, lethal hits rebuild the checkpoint room and R starts over. All twelve suites and all three headless scene checks passed. The 1152 × 648 rendered playthrough confirmed the bypass, pit, doors, beacon and lethal guard encounter.

- M1 visual checks. The Sanctum now has its own palette. Ledge trim follows tile edits and marks the pit. A 30 fps check caught a stale viewport transform between physics ticks, fixed by updating camera scroll immediately. All placement, respawn, room, checkpoint, validation and playthrough checks passed at fixed 30, 60, 120 and 144 fps. Reviewed Forward Plus captures at 1024 × 768 and 1280 × 720.

- Updated [ARCHITECTURE.md](ARCHITECTURE.md) with editor setup and repeatable checks, and [ROADMAP.md](ROADMAP.md) with M1 acceptance results. Verified all twelve suites, default launch and both standalone levels on Godot 4.7.2.

- M2 gate and shortcut stage from clean `8c46db2`. Added the Sun Key beyond the beacon, the sealed west branch and a two-way passage. Each Game owns collected IDs and opened shortcuts. A regression caught a key granted at the previous position during revival. Keeping interactions locked through the first physics overlap batch fixed it. Clean Godot 4.7.2 import, all thirteen suites and 300 frames each of Game, TestLevel and TileLevel passed. Unlock, room and checkpoint tests also passed at fixed 30, 120 and 144 fps.

- M2 traversal stage after `83f9105`. The Lightstep Crest in the west branch grants an ability that activates one-way steps and a high span in both directions. All fourteen suites and three 300-frame scene checks passed after a clean import. At fixed 30, 60, 120 and 144 fps the traversal tests covered early release, both coyote jumps, midair dash refresh, three air dashes, the closed roof and both original levels.

- M2 acceptance at `1fb6934`. [The new playthrough](tests/test_backtracking.gd) exercises the key, both directions of the shortcut, Lightstep, local fall, lethal guard hit, recovery, revisit and restart. Reviewed Forward Plus renders at 1152 × 648 and 1024 × 768. The first high-path render hid the pit. The camera now shows the lower route from that span and restores the normal lead on takeoff or travel. All fifteen suites passed at normal speed after clean import, along with three 300-frame headless checks. Both playthroughs and all new suites passed at fixed 30, 60, 120 and 144 fps.

- Verified direct double-jump access to the unlocked high span from x = 464 and 1910. A 50-round-trip shortcut probe retained one player, one active room and 80 nodes at each Bridge return. Updated [ARCHITECTURE.md](ARCHITECTURE.md) with the run state, editor instructions and checks, and [ROADMAP.md](ROADMAP.md) with M2 acceptance and replay steps.

- M3.1 from clean `3554291`: added [v1 snapshots](save/save_data.gd) and visited-room and unique encounter sets. Successful arrivals count as visits; rejected previews do not. The new [save data suite](tests/test_save_data.gd) verifies JSON round trips, independent state, duplicate IDs, malformed records and unsupported versions. Failed parses leave the previous result intact. Clean Godot 4.7.2 import, all 16 suites at fixed 60 fps and 300 headless frames in each of Game, TestLevel and TileLevel passed without errors or warnings.

- M3.2 from clean `fbc97d6`. [SaveManager](save/save_manager.gd) and [storage tests](tests/test_save_storage.gd) cover staged verification, backup recovery, protected files and reported failures. Baseline 16/16 and final candidate 17/17 suites passed on clean Godot 4.7.2 imports at fixed 60 fps, with three 300-frame scene checks each. Two separate headless processes wrote and reopened a Sanctum beacon snapshot with the key, shortcut, Lightstep and both visited rooms in isolated storage.
- Fixed the first-write issue caught in review: an unverified checkpoint can no longer load or become the backup when archiving fails. The regression failed before the fix and passed after it. Independent re-review passed.

- M3.3 gameplay integration from clean `16e1757` passed independent review. Game now autosaves progress, checks catalog IDs and restores safe checkpoints. The isolated baseline passed 17 suites and three scene checks; the candidate passed 18 suites and four 300-frame scenes. Autosave also passed at 30, 120 and 144 fps. Two Forward Plus processes shared a private slot; the second resumed the Sanctum beacon, restored the unlocked Bridge and entered practice with R.

- M3.4 menu tree `8c58a6aaee3694ad66fcedff200bb60889e647d9` passed independent review. [MainMenu](ui/main_menu.tscn) adds Continue, New Game with confirmation, protected Practice and Quit. Clean baseline: 18 suites and four scenes. Candidate: 19 suites and five 300-frame scenes passed. Rendered menu tests and Quit passed. Checked 1152 × 648 and 1024 × 768 layouts. Two Forward Plus processes used one private slot: New Game completed the route; Continue restored full health at the beacon, both rewards, both visits, the shortcut and high path.

- M3.5 acceptance tree `c2c092d84a2fa54ad61a8bc9458dcfa41690c405` passed independent review. Only [menu](tests/test_main_menu.gd) and [autosave](tests/test_autosave.gd) tests changed beyond M3.4 in executable scope. Both clean trees passed 19 suites and five 300-frame scene checks. Both expanded suites passed at 30, 60, 120 and 144 fps. Disposable copies failed as expected with a stale confirmation check, a stuck recovery notice or a wrong truncated-slot label. Two graphical processes selected New Game and Continue using UI input. The restored route matched the beacon, visits, rewards, shortcut and high path. Active and backup SHA-256 hashes were unchanged by Continue.

- M4.1 tree `96eb17461791c719121ae531cd8b5bc0bf9c5439` passed independent review for the two-room region. M and Esc toggle the [discovery map](ui/region_map.gd). Fixed a dash leaking through resume by waiting for the last physics input edge. [Map tests](tests/test_map.gd) cover keyboard and mouse, discovery, gate and checkpoint changes, teardown and private-slot restoration. Clean baseline: 19 suites. Candidate: 20 suites. Both passed five 300-frame scene checks. Map passed at 30, 60, 120 and 144 fps and rendered at 1152 × 648 and 1024 × 768.

- M4.2 tree `398fe313bb06e93311e52e49c6c747c71e79248b` passed independent review. Added the Belfry, Great Bell, Crown checkpoint and return arch, three-room map with distinct unknown branches and route tests keyed by gate ID. A private two-room v1 fixture continued at the Sanctum, climbed all seven ledges, reopened at Crown, returned via Gallery and revived at Crown after death. Clean baseline: 20 suites. Candidate: 21 suites. Both passed five 300-frame scenes. Belfry and map passed at 30, 60, 120 and 144 fps and rendered at 1152 × 648 and 1024 × 768.

- M4.3 tree `e0502d78d9a4556f4ed2122579613a45bfcfbf0c` passed independent review. Clean import: 21 baseline suites, 22 candidate suites and five 300-frame scene checks each passed. Both combat suites passed at 30, 60, 120 and 144 fps. Seven deliberate regressions in disposable copies triggered the intended assertions. No gameplay changes.

- M4.4 tree `835747a5b7cfee8215780be3bb89701d14d8a86c` passed independent review. Input-driven Bridge → Sanctum → Village via E, street guard, Market reload, ground return, optional roof and four-room map passed. Clean import: all 23 suites and five 300-frame scenes. Village, Belfry and map passed at 30, 60, 120 and 144 fps. After one graphical timeout, the clean Forward Plus replay passed at 1152 × 648 / 120 fps with vsync disabled. Also checked the map at 1024 × 768.

- M4.5 tree `5b2eb478f10f0107f1f2497c304e387330e42c4d` passed independent review. Captain Vesper guards the Watchyard east of Market. The two-phase fight, death and retry, permanent defeat, ordinary patrol respawn, v1 reload and failed-save retry passed in private slots. Clean import: 24 suites and five 300-frame scene checks passed. The captain suite passed at 30, 60, 120 and 144 fps and in Forward Plus at 1152 × 648. A separate input-only run won with 50 HP.

- M4.6 tree `3fde207f0d97e278efdd4e3fac6e3359fd54b9a4` passed independent review. Added seven audio cues with on-screen equivalents. Tested muted rewards, beacon retries, exits, interrupts, two phase-two cleave/fire cycles with evasion and one victory event. Fixed stale exit hints and audio shutdown warnings. Clean import: 25 suites and five 300-frame scenes passed. The cue suite passed at 30, 60, 120 and 144 fps and under Forward Plus at 1152 × 648. WASAPI Master capture confirmed all seven sounds at 48 kHz.

## Current work
- Checkpoint `9d45d2c` includes M4.4 and M4.5. M4.6 remains in the working tree pending approval for the protected `AGENTS.md` handoff before checkpointing.

## Known bugs
- No outstanding reproduced bugs in the tested single-writer scope.

## Remaining objectives
- Prioritize horizontal settlement routes. Keep climbs and rooftops optional and preserve ground-level return paths.
- Next: M4.7 first-time player route playtest. Observe gate discovery, reward, backtracking, encounter, quit and resume. A scripted route does not replace an unfamiliar player.
- Optional regression coverage: repeat WINDUP without changing state and kill a guard during WINDUP to verify the sound does not repeat and the warning clears.
