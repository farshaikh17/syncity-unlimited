# 37: Goose in several chats at once

Start with **three**, not ten: all chats share one free account (NVIDIA users report about 40 requests a minute) and one laptop that must run the tests.

- **A separate copy of the project for each chat** (its own `git clone` folder). Never two chats in one folder.
- One branch per task. No chat touches another's files or branches.
- Run the two test commands (section 8 of `docs/WORKING-TOGETHER.md`) and read the result before every push. If tests cannot run, stop.
- **Only one chat runs tests until chat 1 has had one good run.** Start chats 2 and 3 after that.

| Chat | Work |
|---|---|
| 1 | Fix V3-732/733, 735, 736, 737, 738 on their own branches (merge `main` in first) |
| 2 | Run V3-741 to 754 on their branches, fix each test file that fails |
| 3 | New test files, one branch each, as in the table below |

Chat 3, same rules as brief 34's test tasks (`tests/test_goose_<name>.gd`, `class_name TestGoose<Name>`, at least 6 checks; if the game code looks wrong, drop that check and report it):

| Task | File in `sim/` |
|---|---|
| V3-755 | `policies.gd` |
| V3-756 | `building_registry.gd` |
| V3-757 | `scenarios.gd` |
| V3-758 | `land_value.gd` |
| V3-759 | `city_history.gd` |
| V3-760 | `road_extras.gd` |
| V3-761 | `neighbours.gd` |
| V3-762 | `land_gen.gd` |
