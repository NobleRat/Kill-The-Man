# Kill The Humans — Progress

## Completed tasks
- Inspected the project configuration, Godot version, input actions, and collision layers.
- Created AGENTS.md and this progress log. Verified that a fresh Hermes session started in `A:\Kill-The-Man` reproduced all ten rules without tool calls.
- Inspected the scripts, scenes, shaders, settings, art references, tests and historical notes at `ef26f45`. The previously reported uncommitted work was committed before this review. The index and working tree were clean at intake.
- Verified a fresh import, all five existing test scripts and 300 headless frames per playable level in an isolated copy with Godot 4.7.2. Also checked traversal, enemy damage, fall recovery, death and restart with temporary probes.
- Completed the initial review on 15 December 2026. [ARCHITECTURE.md](ARCHITECTURE.md) records ownership, mechanics, technical debt, reproductions and repeatable checks. [ROADMAP.md](ROADMAP.md) sequences the next five milestones with acceptance tests. Verified the documented test commands with isolated logs. No gameplay, scene, asset, test or settings changes.

## Current work
- Review complete. Development paused at the requested handoff. No roadmap implementation has started.

## Known bugs
- A released jump can trigger after a pit respawn. Camera smoothing can also leave the player off-screen immediately after the return.
- A translated player parent offsets jump and dash particles. The two current levels have identity transforms.
- Player, melee and heavy attacks reached targets through a 32 px wall in test fixtures. Confirm intended wall behavior before changing combat.

## Remaining objectives
- Recommended next milestone is [M1 in ROADMAP.md](ROADMAP.md). Start by capturing both pit regressions, then test two connected rooms with one player, room-local fall returns and an in-memory checkpoint.
- Follow with backtracking and unlocks, save and continue, a complete playable region, then production and release checks.
