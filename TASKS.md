# Task board
Status: todo / in-progress / in-review / done. Owner: AG = Antigravity (junior), CL = Claude (senior reviewer).

## T-001 Choose engine and scaffold project (in-review, owner: CL decides, AG builds)
Goal: empty window that runs on Windows/Mac/Linux, with a test command.
Acceptance: README has run + test instructions; CI runs the tests.
Files: project root, `.github/workflows/ci.yml`.

## T-002 Terrain grid and camera (todo, owner: AG)
Goal: 128x128 tile heightmap rendered, orbit/pan/zoom camera.
Acceptance: unit tests for grid indexing; runs at 60 fps on a normal laptop.

## T-003 Simulation core skeleton (todo, owner: AG)
Goal: tick loop, city state, zone enum, no rendering dependency.
Acceptance: tests for tick determinism (same seed, same result).
