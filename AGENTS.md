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

M3.1 established the v1 snapshot contract. Keep `save/save_data.gd` independent of disk and scene access. Run `tests/test_save_data.gd` for changes to progression or storage, add a migration test for each schema change, and isolate storage tests from the player's saves.
