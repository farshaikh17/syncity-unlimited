# 42. An automatic check for models (24 December)

The free OpenCode chats pushed models and pictures that are plainly broken (a tree lying on its side, grey boxes without windows, roofs in pieces, white land). Their own looking did not catch it. This check is a test that fails on such faults. **A pass does not mean a model looks good**: a person or an AI that can see still decides.

## Build: `tests/test_models.gd` (and helpers in `tests/model_check.gd`)
For every `.glb` under `assets/models/blender/` (skip `_mid` where a rule says close only):
1. **Stands on the ground:** the lowest point is within 0.15 m of 0.
2. **Upright:** trees are taller than 0.8 times their width; buildings are taller than 3 m.
3. **Nothing loose:** group triangles whose boxes touch within 0.05 m; every group must connect to the group on the ground.
4. **Roof closed (buildings):** rays straight down on a 1 m grid, 1 m inside the walls: at least 90% hit something above half the height.
5. **Windows on every side (buildings):** rays at each of the four sides on a 1 m grid: at least 8% of hits have a colour or material clearly different from the side's main one.
6. **Not one flat colour:** at least three clearly different colours or textures in the model.
7. **Limits** of brief 38 for triangles and file size.

## Rules
- Every model already on `main` must pass, and so must `home_house_in` from `oc/V3-811-homes`. If a good model fails, the measure is wrong: adjust it and say what you changed and why. Never skip a model by name to get green.
- Run it in the pull request against the three broken roofs and the grey civic boxes and report that they **fail**.
- Once merged, no model builder may change this test.
