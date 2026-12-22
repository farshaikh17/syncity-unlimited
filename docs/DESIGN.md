# Design (v0, to be refined)

> **Out of date in places.** `docs/PLAN-V3.md` is the current plan and wins wherever the two disagree.

## Pillars
1. **Deep simulation (from SC4):** zones (R/C/I, three densities), land value, pollution, traffic, power, water, taxes, demand, regions with neighbor cities.
2. **Modern tools (from Skylines):** curved and grid road drawing, districts with policies, public transit lines, service coverage heatmaps.
3. **Readable, modular cities (from SC2013):** service buildings with add-on modules, city specializations (e.g. tourism, industry, tech).
4. **Modern graphics:** 3D, day/night, weather, shadows, zoom from street to region.

## Technology (proposal, open for change)
- Engine: Godot 4 (free and open source, no royalties) with C# or GDScript for the simulation. Alternative: web (TypeScript + Three.js).
- Simulation core kept separate from rendering so it can be tested without graphics.

## Milestones
- M0: Repo, build runs, empty map window.
- M1: Terrain grid, camera, road placement.
- M2: Zoning, buildings grow, demand model.
- M3: Power/water, budget and taxes.
- M4: Traffic and transit.
- M5: Districts, policies, regions.
- M6: Graphics pass, audio, save/load.
