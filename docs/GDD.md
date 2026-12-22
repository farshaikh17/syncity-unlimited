# Syncity Unlimited: Game Design Document (v1)

> **Out of date in places.** `docs/PLAN-V3.md` is the current plan and wins wherever the two disagree.

Status: approved for building. Owner: Claude (senior). Builder: Gemini in Antigravity (junior).
Rule: everything here is an ORIGINAL design. We take *ideas* from other games, never their code, art, audio, names, text or file formats.

## 1. Vision
A single-player 3D city builder with SimCity 4 depth, Cities: Skylines road and district tools, and SimCity 2013 readability and specialization, built in Godot 4.8 with modern lighting.

Target: runs at 60 fps on a mid-range laptop with a 50,000-population city on a 256x256 tile map.

## 2. Feature sources (what we borrow as ideas)
| Feature | Inspired by | Version |
|---|---|---|
| R/C/I zoning, 3 densities, demand bars | SimCity 4 | MVP |
| Wealth tiers (low/mid/high) for residential and commercial | SimCity 4 | MVP |
| Industry types: agriculture, dirty, manufacturing, high-tech | SimCity 4 | v1.1 |
| Desirability and land value drive what grows | SimCity 4 | MVP |
| Education and health raise wealth and clean industry | SimCity 4 | v1.1 |
| Commute time limit: no job reachable in time = abandonment | SimCity 4 | MVP |
| Road hierarchy: street, road, avenue, one-way, highway | SimCity 4 Rush Hour, Skylines | MVP (street/road/avenue), v1.1 (rest) |
| Power plants + power lines, water pumps + pipes (underground view) | SimCity 4 | MVP |
| Budget, taxes per zone/wealth, monthly cash flow, loans | SimCity 4 | MVP |
| Ordinances / policies | SimCity 4, Skylines | v1.1 |
| Mayor rating | SimCity 4 | v1.1 |
| Terraforming before founding a city ("god mode") | SimCity 4 | v1.2 |
| Regions of neighbor cities, trading power/water/workers | SimCity 4, SimCity 2013 | v2 |
| Curved and free-angle road drawing, road upgrade tool | Skylines, SimCity 2013 | v1.1 (MVP is grid) |
| Zoning along roads, auto-sized lots | Skylines | MVP |
| Districts painted with a brush, per-district policies and taxes | Skylines | v1.1 |
| Info views / heatmaps (power, water, traffic, land value, pollution, crime, coverage) | Skylines, SimCity 4 | MVP (5 views) |
| Milestones that unlock buildings by population | Skylines | MVP |
| Public transit lines with stops (bus first, then metro, rail) | Skylines, SC4 | v1.1 bus, v1.2 metro/rail |
| Garbage and deathcare as services | Skylines | v1.2 |
| Modular service buildings (add wings/modules to a school, clinic, power plant) | SimCity 2013 | v1.1 |
| City specializations (tourism, high-tech, trade, education) | SimCity 2013 | v1.2 |
| Visible simulation: smoke = pollution, cars = real trips | SimCity 2013 | MVP (cars), v1.1 (effects) |
| Disasters (fire, tornado, flood), toggleable | SimCity 4 | v1.2 |
| Day/night cycle, weather, seasons | Modern | v1.1 day/night, v1.2 weather |
| Save/load, autosave | All | MVP |
| Modding via data files (JSON building definitions) | Skylines | MVP data-driven, v2 mod loader |

## 3. Core loop
1. Build roads. 2. Zone along roads. 3. Provide power and water. 4. Buildings grow when demand, desirability and services allow. 5. Collect taxes, pay upkeep. 6. Fix problems shown by info views (traffic, pollution, crime, low education). 7. Hit milestones, unlock bigger tools. 8. Grow density and wealth.

## 4. Map and grid
- Tile = 8 m x 8 m. Default map 256x256 tiles (about 2 km x 2 km). Heightmap per tile corner.
- Zones and lots snap to tiles. Roads in MVP snap to tile edges/centres on a grid; v1.1 adds curved roads as splines that still mark the tiles they cover.
- Water: tiles below sea level are water. Rivers are painted in god mode (v1.2).

## 5. Zones and growth
- Zones: Residential, Commercial, Industrial, each Low/Medium/High density.
- Lots: 1x1 to 4x4 tiles, must touch a road on one edge.
- A lot grows a building when: zone demand > 0, lot has road + power (+ water for medium/high), desirability >= threshold for that density and wealth tier.
- Wealth tier of a new building = highest tier whose desirability threshold the lot meets AND whose demand is positive.
- Buildings can level up (replace with a bigger one) when conditions improve, and become abandoned when they fail conditions for 3 consecutive months.

## 6. Services (MVP set)
Power, water, police, fire, health clinic, elementary school. Each has a coverage radius measured along the road network (not straight line), capacity, monthly upkeep. v1.1 adds high school, hospital, parks, bus. v1.2 adds university, garbage, deathcare.

## 7. Economy
Monthly tick: income = sum of taxes; expense = service upkeep + road upkeep + loan payments. Tax rates set per zone type and wealth tier, 0 to 20 %. Higher tax lowers demand for that group.

## 8. UI
- Bottom toolbar: Roads, Zones, Utilities, Services, Parks, Bulldoze, Info views.
- Top bar: money, population, date, speed (pause, 1x, 2x, 4x), RCI demand bars.
- Click a building: info panel (type, residents/jobs, wealth, happiness, problems).
- Info views recolor the map as heatmaps.

## 9. Graphics direction
Low-poly stylised realism with modern lighting: Forward+ renderer, SDFGI or baked GI off by default for performance, SSAO, soft shadows, day/night via WorldEnvironment + DirectionalLight3D, MultiMeshInstance3D for repeated buildings, trees and cars. See `docs/ART.md`.

## 10. Out of scope (until owner approves)
Multiplayer, online services, paid assets, procedural interiors, first-person driving.
