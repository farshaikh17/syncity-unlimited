# 06. Mega towers (V3-409)

## In the game
The Skyspire (`skyspire`, 6 x 6 tiles) is a city-in-the-sky: several per city (at most 8), stacked levels the player adds, sky bridges between towers. **Sizes are fixed, read `../MEGA-TOWER-SIZES.md`:** 48 m square, 170 m base (16 m glass lobby, tapering shaft, deck), up to 12 levels of 20 m, then a crown of 25 to 45 m; full height 410 m plus crown; bridges 7 m wide, 6 m above the floor of each transport level. Ordinary towers reach about 100 m: these must dwarf everything.

## Parts (each its own stackable piece; ids must stay)
Levels, bottom to top (`FutureLandmarks.SECTIONS`, also `data/extensions.json`): `sky_homes` (balconies, planters, warm mixed windows), `sky_market` (tall glazing, shopfronts, signs of our own), `sky_offices` (tight curtain wall, cool light), `sky_garden` (open terraces with real trees), `sky_industry` (louvres, ducts, vents, freight doors, amber light), `sky_tourism` (observation ring, glass floor edge, lifts), `sky_services` (clinic, school: regular windows, a marked pad), `sky_transport` (platforms, wide openings, bridge ports on all four sides). Crowns (`CROWNS`): `sky_crown`, `sky_needle`, `sky_dome`, three clearly different silhouettes.

## Look
Our own design, inspired by the *ambition* of great towers, never a copy of a real or game building. White shell, tinted glass, structure you can read: mullions every 1.5 m, floor lines every 3.6 m, deep vertical fins, setbacks, so scale is obvious. A grand entrance: steps, canopy, forecourt, fountains, trees, people. Close: framed panes and balcony rails. Normal: each level's use is readable. Far (up to 1,600 m): a sharp, elegant silhouette with light lines; aviation lights blink at night.

## Plugs into
`game/buildinggen/future_landmarks.gd` (replaces its box-and-20-sided stand-in), materials of `building_facade.gdshader`.
## Budget
Whole full tower with crown: under 25,000 triangles close, 6,000 mid, 600 far (8 towers must fit the city budget). Each level under 2,000.
## Done
README checklist; pictures of an empty base, a mixed full tower, two bridged towers, day and night; all level types and crowns stack without gaps.
