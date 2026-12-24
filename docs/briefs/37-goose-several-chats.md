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

## After the first lists (24 December)

- Chat 1: the five red branches (V3-732/733, 735 to 738).
- Chat 2: V3-741 to 743, 745 to 747, 750 and 751 are merged: skip them. Fix V3-744, 753, 754 and any of 748, 749, 752 that fails (753 and 754 need at least 6 checks that show a change). Then V3-763 and V3-764.
- Chat 3: V3-757 to 762 (755 and 756 are merged). Then V3-765 and V3-766.

Saving tests (`tests/test_goose_save_<name>.gd`): build something through the command bus, save, load into a new world, check it is still there. One file each: V3-763 roads and zones, V3-764 services and power and water, V3-765 money, loans and taxes, V3-766 transit lines. If something is lost, drop that check and report it: it is a real fault.

## Running Godot on a shared laptop (Goose and OpenCode)

- **Give your own copy's full path after `--path`** in every Godot command, and check `project.godot` is there first. Never run Godot from a parent folder.
- **Never close Godot by name** (no `taskkill` by image name, no `Stop-Process -Name`). Stop only the process you started yourself, by its process id.
