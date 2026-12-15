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

## Current work
- Requested bug fixes complete. Stopped before starting the next milestone.

## Known bugs
- A translated player parent offsets jump and dash particles. The two current levels have identity transforms.

## Remaining objectives
- [M1 in ROADMAP.md](ROADMAP.md) remains pending. Keep the pit regressions in the baseline. Address translated effects when working on room placement, then test two connected rooms with one player, room-local fall returns and an in-memory checkpoint.
- Follow with backtracking and unlocks, save and continue, a complete playable region, then production and release checks.
