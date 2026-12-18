# Kill The Humans — Development and handoff rules

These instructions apply to every development session in this project.

- Save progress regularly.
- Create Git checkpoints after each successfully implemented and tested feature.
- Maintain a PROGRESS.md file containing completed tasks, current work, known bugs and remaining objectives.
- Update PROGRESS.md before starting and after completing major tasks.
- Keep the project in a runnable state whenever possible.
- When resuming an interrupted session, read PROGRESS.md and inspect existing changes before continuing.
- Do not redo completed work.
- Test implemented features before marking them as completed.
- Never overwrite or discard my existing changes without permission.
- Avoid unnecessary token consumption and repetitive analysis.

Scope each checkpoint to the work just tested. Leave unrelated changes out of the commit.

## Step handoff

After each completed development step, update all four files before the Git checkpoint: `AGENTS.md` (working rules and handoff), `ARCHITECTURE.md` (current behavior and tests), `ROADMAP.md` (acceptance and next step), and `PROGRESS.md` (results and open work).

Keep `save/save_data.gd` independent of disk and scene access. Add a migration test for each schema change. For progression or storage changes, run both `tests/test_save_data.gd` and `tests/test_save_storage.gd`.

Never treat unverified staging files as recovery candidates, even if cleanup fails. Use one `SaveManager` writer per slot. Pass a fresh private directory to every storage test, including gameplay tests once autosave is connected. A separate project checkout or log file does not isolate `user://`. Check every write result, and never start a replacement run just because loading failed.

## M4.7a handoff

Keep the map read-only. Use the live room for terrain and signs, and committed visits for destination names. When changing routes, check `tests/test_map.gd`, `tests/test_navigation.gd` and the affected room tests. Inspect the return from the Gallery and check the separate Sun Key, gate and Lightstep states in Forward Plus.

Technical checks passed. The remaining map check needs an unfamiliar player navigating unaided.

## M4.7b handoff

Keep gait changes on the visual side of the player. Compare the same [Village replay](tests/test_walk_replay.gd) before and after at gameplay zoom. Check foot contact against street features, short taps, stops, turns and the sword grip. Run the gait, walk, movement and combo suites. The replay uses a disposable Village instance with enemy processing disabled and no save writer.

M4.7b is complete. Further milestones need a separate request.
