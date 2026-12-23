# 14. Cars use flyovers and slip ramps (V3-600), owner: Antigravity

## In the game
A flyover is a two-lane deck above an existing road (`sim/flyovers.gd`: levels low 5 m and high 9.5 m in `HEIGHT_M`, ends climb over `RAMP_TILES` 2 or 3 tiles, turns follow bends). The player clicks the deck to add a **slip ramp** (bit `RAMP`, `RAMP_BACK` says it comes down toward west or north). A ramp adds `RAMP_ROOM` (300 cars) to that stretch in the numbers, **but no car is ever drawn on it**, so ramps look unused.

## What to build
- Some drawn cars (`game/car_sampler.gd`, where "two cars in three that go straight on take the flyover", near line 546) leave the deck by a slip ramp or join it by one, when their route turns near it.
- They follow the ramp's slope (no jumping in height, no driving through the deck or piers), face the way they move, queue like other cars, and keep left as the rest of the traffic does.
- Cars stay on the deck round bends and over a crossing flyover at the right level.
- **Pictures of traffic only.** Do not change routes, traffic numbers, costs or saves.

## Read first
`sim/flyovers.gd` (all of it), `game/car_sampler.gd`, and how `game/road_mesh_builder.gd` draws the ramp (**read only**: that file belongs to GPT's road task, so take heights from the same numbers rather than editing it).

## Files you may change
`game/car_sampler.gd`, a new helper in `sim/flyovers.gd` if the ramp's path needs one, and `tests/`.

## Done
- [ ] A test builds a flyover with a ramp in a small world and checks that a car path through it rises and falls smoothly between ground and deck height.
- [ ] No ramp: cars behave exactly as before.
- [ ] Straight and bending roads, both levels, both ramp directions, a crossing flyover.
- [ ] No new cost per frame worth noticing (state how you know).
- [ ] The pull request says what you could not check on screen.
