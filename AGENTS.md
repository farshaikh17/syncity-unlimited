> **GPT and Antigravity are working again** (the owner, 2026-12-24 IST). Goose works too (section 10 of `docs/WORKING-TOGETHER.md`). **Claude threads do not build**: they plan, coordinate, review and merge. Free CC0 art may be used (brief 32).

**Every AI: read `docs/BOARD.md` first and sign your task as it says, before you work.**

# Team workflow (read before every task)
The owner chose on 2026-12-23: the Claude in the "Sim City" project and the Claude in the original Syncity project **build together, and the Sim City project leads**. The original project has less weekly limit, so it takes only the small tasks marked Helper. Each task in `TASKS.md` has one owner team, and section 3 of `docs/PLAN-V3.md` says which team owns what. **`docs/WORKING-TOGETHER.md` says how to claim a task, leave questions and merge: read it at the start of every session.** Take only tasks of your own team, and look at the open pull requests first. **GPT joined on 2026-12-23** and takes only the tasks marked GPT (**technical work only since 24 December; Antigravity does graphics**). It opens pull requests and the Sim City project merges them: see section 8 of `docs/WORKING-TOGETHER.md`. Gemini has stopped.
- Work only on tasks of your own team in TASKS.md. One task = one branch.
- Never commit to `main`. Open a pull request with: what changed, how to test, anything unsure.
- Keep PRs small (under about 400 changed lines). Add or update tests. Claude teams run only the tests for what they changed (see `docs/WORKING-TOGETHER.md`, section 4); the GitHub check runs the full suite.
- Use only original or openly licensed assets and code, under licences that allow selling the game. Never copy from SimCity, Cities: Skylines or other commercial games.
- If a task is unclear, ask in a GitHub issue instead of guessing.
- Do not add paid services or dependencies without approval.

## Current plan (takes priority)
`docs/PLAN-V3.md` is the owner's vision, the build order and the building rules. Read it before every task. It wins over every other file in `docs/` and over the lines above.
- Task branches start from the latest `main`. The task number goes first in the pull request title.
- Sections 1, 2, 9 and 10 of `docs/BUILD-SPEC-V2.md` (how to work, art direction, technical rules, definition of done) still apply. Its "stop after Phase 1" rule does not. Plan V3 has no stop between stages.
- `docs/SIMULATION.md`, `docs/ARCHITECTURE.md` and `docs/MODDING.md` describe how the present code works. If one disagrees with the code, say so in the PR.
- Use static typing in GDScript. Keep `sim/` free of rendering code.
- The game only needs to run on Windows.
