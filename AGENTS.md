# Kill The Humans — Development and handoff rules

These instructions apply to every development session in this project.

- Save progress regularly.
- Create Git checkpoints after each successfully implemented and tested feature.
- Maintain a PROGRESS.md file containing completed tasks, current work, known bugs and remaining objectives.
- Update PROGRESS.md before starting and after completing major tasks.
- Keep the project in a runnable state whenever possible.
- When resuming an interrupted session, read PROGRESS.md and inspect existing changes before continuing.
- Do not redo completed work.
- Run focused checks while developing. Run full regression tests before accepting a completed feature. A technical pass is not human acceptance.
- Never overwrite or discard my existing changes without permission.
- Avoid unnecessary token consumption and repetitive analysis.

Scope each checkpoint to the work just tested. Leave unrelated changes out of the commit.

## Agent and session recommendations

- Hermes is the primary development environment and agent. Do not routinely suggest Codex Persistent. Recommend an external tool or specialist only for a concrete advantage; explain tradeoffs and when staying here is better. Never switch agents or models, delegate project work or start implementation without user approval. Check for other active writers first.
- Every Codex recommendation must include a ready-to-paste, self-contained prompt for an agent with only this directory. Give one objective, relevant files, acceptance checks, allowed edits, non-goals and a clear stopping point. Respect the user's current scope (planning or review is read-only unless edits are requested). Ask for evidence, unresolved risks and a handoff before the next task.
- Include safeguards in the prompt: read project instructions and current plans, inspect Git status and diffs including untracked work, preserve existing edits and saves, isolate tests and follow the checkpoint rules below. No destructive Git operations, unrelated edits, pushes or approval bypasses. Do not run two writers in the same working tree. If the expected baseline or plan is missing, stop and ask rather than guess.
- Offer timely workflow advice when useful: checkpoints before risky edits, branches for experiments, independent review and human playtests for subjective changes. Recommend a fresh project chat at a clean task boundary, after a long or confused thread, or when switching agents. For an unfinished task, prefer keeping useful context or summarizing it first. Never reset a session automatically.
- When suggesting a new chat, provide a short, self-contained, paste-ready restart prompt with the project root, verified checkpoint, outstanding edits, last results, blockers and next authorized action. Mention any active jobs. Distinguish proposed work from permission to implement it.

## Visual and gameplay acceptance

- Track technical correctness, visual quality, gameplay feel and human acceptance separately. Record rejections even when all tests pass. Explain when a different approach would serve the game better.
- Diagnose the problem, agree on observable visual and gameplay goals, then compare alternatives and risks. Keep the working version recoverable. With permission, prototype in isolation before spending time on integration or broad tests.
- Show actual gameplay comparisons at normal speed and zoom. Animation requires video, GIFs or a playable demonstration, not stills alone. Obtain explicit user approval of animation and major artistic changes before integrating. Then run regressions, confirm the result in play, update the handoff and checkpoint only verified work.

## Step handoff

After each completed development step, update all four files before the Git checkpoint: `AGENTS.md` (working rules and handoff), `ARCHITECTURE.md` (current behavior and tests), `ROADMAP.md` (acceptance and next step), and `PROGRESS.md` (results and open work).

Keep `save/save_data.gd` independent of disk and scene access. Add a migration test for each schema change. For progression or storage changes, run both `tests/test_save_data.gd` and `tests/test_save_storage.gd`.

Never treat unverified staging files as recovery candidates, even if cleanup fails. Use one `SaveManager` writer per slot. Pass a fresh private directory to every storage test, including gameplay tests once autosave is connected. A separate project checkout or log file does not isolate `user://`. Check every write result, and never start a replacement run just because loading failed.

## M4.7a handoff

Keep the map read-only. Use the live room for terrain and signs, and committed visits for destination names. When changing routes, check `tests/test_map.gd`, `tests/test_navigation.gd` and the affected room tests. Inspect the return from the Gallery and check the separate Sun Key, gate and Lightstep states in Forward Plus.

Technical checks passed. The remaining map check needs an unfamiliar player navigating unaided.

## M4.7b handoff

Keep gait changes on the visual side of the player. Use the [Village replay](tests/test_walk_replay.gd) for internal checks at gameplay zoom. Check foot contact against street features, short taps, stops and turns. Run the gait, walk, movement and combo suites. The replay uses a disposable Village instance with enemy processing disabled and no save writer.

Show Unbound V alone in character reviews, not against the old in-game character. Preserve the accepted `Facet-xx0j6t2l` hands through reversals. For the fractured dash, check both directions at normal speed before judging slow-motion poses. Label composited footage explicitly.

M4.7b is reopened. The user rejected the walk visually despite passing technical checks at `6c8f8ef`. Preserve it as the comparison baseline. A prototype, integration and later milestones each require separate approval.
