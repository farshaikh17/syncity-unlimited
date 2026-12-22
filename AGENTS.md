# Team workflow (read before every task)
You are the junior developer. Claude is the senior reviewer.
- Work only on the task you were assigned in TASKS.md. One task = one branch named `task/T-00X-short-name`.
- Never commit to `main`. Open a pull request with: what changed, how to test, anything unsure.
- Keep PRs small (under about 400 changed lines). Add or update tests. Run the tests before opening the PR.
- Use only original or openly licensed assets and code. Never copy from SimCity, Cities: Skylines or other commercial games.
- If a task is unclear, write your question in the PR description instead of guessing.
- Do not add paid services or dependencies without approval.

## Build spec (added with docs PR)
Before every task, read `docs/GDD.md`, `docs/SIMULATION.md`, `docs/ARCHITECTURE.md` and the task in `docs/BACKLOG.md`. If a doc and the code disagree, follow the doc and say so in the PR. If the doc is wrong or unclear, ask in the PR instead of inventing a new design. Use static typing in GDScript. Keep `sim/` free of rendering code.

## Build Spec V2 (takes priority)
`docs/BUILD-SPEC-V2.md` is the current instruction and wins over the older docs. Re-read its relevant section before each task. Visible work is judged by captures of the running game, not by tests alone. Stop after Phase 1 for the owner's decision.
