# Syncity Unlimited

An original city-building game inspired by SimCity 4 Deluxe (deep simulation, regions, zoning, terrain), Cities: Skylines (modern road tools, districts, policies, transit) and SimCity 2013 (specializations, modular services, readable visuals), with updated modern graphics.

**Legal rule:** all code, art, audio, names and data are original or openly licensed. Never copy or extract assets, code or file formats from EA, Maxis or Paradox games.

## Status
Pre-alpha, for Windows. **Current plan: `docs/PLAN-V3.md`.** Background: `docs/GDD.md` (design), `docs/SIMULATION.md` (rules and formulas), `docs/ARCHITECTURE.md` (code layout), `docs/ART.md`, `docs/BACKLOG.md` (ordered tasks). `TASKS.md` tracks status.

## Requirements
- [Godot Engine 4.x](https://godotengine.org/) (free and open source; tested with 4.8-stable, standard GDScript build).

## Running
1. Open Godot 4 and import `project.godot`, then press **F5** (Play).
2. Or run from a terminal in the repository root:
   - **Windows:** `godot --path .`
   - **macOS:** `/Applications/Godot.app/Contents/MacOS/Godot --path .`
   - **Linux:** `godot --path .`

## Windows build
With the Godot 4.8 export templates installed, add a "Windows Desktop" preset (embed the PCK, include `data/*.json`), then run
`godot --headless --path . --export-release "<preset name>" Syncity.exe`.

## Testing
Run the headless test suite from the repository root:
```bash
godot --headless --path . --script res://tests/test_runner.gd
```

