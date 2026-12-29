# Living services (owner: Claude, branch `claude/living-services`)

Safar's aim: one hospital or police station can serve the whole city because it keeps being upgraded, and that has a price: distance, traffic and money. Public buildings need staff, staff and service vehicles drive on real roads, and a jam slows the service.

## In 10 lines
1. Police, fire, clinic, hospital and schools get an upgrade with no last level.
2. Each level holds 20% more people than the one before and reaches 8 tiles further.
3. One huge building costs about 30% more to build and 10% more to run than many small ones.
4. Every level adds a part you can see on the building.
5. Each public building needs workers who live in the city and drive to it.
6. Too few workers means a weaker service, never less than 40% strength.
7. Police cars, fire engines and ambulances drive out on the roads and add traffic.
8. How fast help arrives depends on the real road distance and how jammed it is.
9. A service view shows who is covered and, if not, why: too far, jam, full, no staff, no road.
10. Old saved cities load as before, and the city must stay fast at 50,000 people.

## Which buildings
- Upgrade levels: `police_station`, `police_hq`, `fire_station`, `fire_hq`, `health_clinic`, `hospital`, `med_spire`, `elementary_school`, `high_school`, `college`, `university`, `learning_spire`. Library not included.
- Staff: the buildings above, the library, then care, burial, rubbish and utility buildings. Parks belong to another chat and need none. Homes are not workplaces; shops, offices and factories already have jobs.

## Upgrade levels
One new entry per building family in `data/extensions.json`, with `"stack": true` (takes no land) and no maximum. Today's extensions (wings, helipad, garages) stay as they are, with their limits.

For level n, with `base` the building's own numbers:
- places added = 20% of base × 1.2^(n-1); this covers `capacity` and the school and hospital places
- price = base cost × 20% × 1.2^(n-1) × 1.3
- monthly upkeep added = base upkeep × 20% × 1.2^(n-1) × 1.1
- reach added = 8 tiles (was 4; see "One station for the whole city")

Example, not yet played: a police station needs about 24 levels for 50,000 people, about $122,000 against about $100,000 for 83 small stations. All numbers are first guesses, kept in data so they can be tuned.

Visible parts: levels 1 to 8 add floors, then every few levels adds roof equipment (mast, helipad, lights, extra garage door). The model stops growing at a fixed size, so level 100 draws as cheaply as level 20; the panel still shows the level.

## One station for the whole city
Measured headless on a 256 x 256 map covered in avenues, 52,000 people, one building in the middle. "Covered" means at least a quarter of full help. At 4 tiles a level a police station needed level 60 and $88 million to cover 85%, so reach was raised to 8.

| Level | Police: cost so far, upkeep a month, homes covered | Hospital: cost so far, upkeep a month, homes covered |
|---|---|---|
| 10 | $8,000, $540, 0% | $81,000, $4,200, 27% |
| 20 | $58,000, $3,400, 14% | $582,000, $26,000, 74% |
| 24 | $122,000, $7,000, 63% | $1.2 million, $54,000, 82% |
| 30 | $369,000, $21,000, 85% | $3.7 million, $162,000, 88% |

No level reaches 100%: far corners stay weak, which is the distance trade-off. Not yet played to see whether a city can afford these.

## Staff
- Needed = 1 worker for every 40 places, at least 4. Tunable.
- Staff are ordinary job openings at the road beside the building, so the existing commute search fills them, and their drive is real traffic with no new route search.
- Strength = 40% + 60% × (filled ÷ needed). It scales places and reach. Full strength until the first traffic count, so a loaded city does not drop on day one.
- The jobs count toward home demand, like other workplaces.

## Vehicles and response time
- A few sample trips per building per month to the places it covers, added to the traffic like deliveries, with a hard city-wide cap (first guess: 2 per building, 48 in all).
- Once a month each building works out road travel time outward from its own door, with the traffic on it. Buildings take turns, one or a few per day.
- Help within the target time counts in full; beyond it the service fades. A jam therefore shrinks what a building covers. The reach circle stays as the outer limit.
- A building with no road still serves nobody, as today.

## Trade-offs
- Distance: far homes get slower help.
- Traffic: all staff and vehicles start from one door and can jam it.
- Money: the big building costs more per person served.
- Staff: one large building needs many workers within commuting time.

## Service view
The Police, Fire, Health and Schools map views now paint each building: covered (green), too far (red), slow because of a jam (cyan), full (purple), short of staff (pink), or station has no road (dark brown). The open ground keeps the old colours. Clicking a police, fire or health building also shows its usual driving time; level and staff were already shown.

## Speed (estimates, nothing measured yet)
- Levels: nothing per day; coverage for a long reach scans up to the whole map, once when something changes.
- Staff: a few more job openings; expected to be too small to notice.
- Vehicles: up to 48 more route searches a month, inside the existing per-day limit.
- Response time: one road search per building per month, spread over days. This is the main risk.
- Gate: measure at 50,000 people before and after each step (`tests/test_performance.gd` plus a timing of the new work alone). The daily limits there stay as they are.

## Old saves
Every new field has a default: level 0, fully staffed, no response times yet. A test loads a city saved without these fields.

## PR 618 (upgrade previews, not on `main` yet)
It adds `Extensions.side_spots`, a `spot` argument to `problem`, and `ExtensionView.show_preview`. Levels take no land, so they can use its stacked-section preview. This branch starts from `main` and does not copy that code; when 618 is merged, merge `main` here and hook the level preview into it.

## Steps (one per run)
1. This plan. **Done.**
2. Upgrade levels: rules, data, save and load, tests, visible parts. **Done** (rules in `sim/extensions.gd`, part in `game/level_parts.gd`).
   Measured headless at 53,000 people with 238 services, 4 police stations among them: working out all coverage takes 158 ms at level 0, 166 ms at level 12, 200 ms at level 30 (spread over days in the game). One station: 0.6, 4.3 and 12.9 ms. Several level-30 stations in the same day's share could pass the 33 ms day budget (since fixed, see step 3).
3. Staff. **Done** for police, fire, clinic, hospital, schools, library, care, burial, rubbish, power, water and sewage buildings. Mines, farms and mills ask too (short of staff they make down to 75%). Parks and landmarks do not.
   Care, burial, rubbish and utility buildings ask for a fixed number each (`STAFF_POSTS` in `sim/services.gd`, 2 for a wind turbine up to 60 for a nuclear plant). Short of staff, care places, burials, cremations and rubbish taken away fall to 40% when empty; power, water and sewage fall only to 75%, so that an old city does not black out.
   Very high levels are now worked out over more days (`AREA_PER_DAY`): the worst day for one station dropped from about 65 ms to 30 ms.
   Rules as built (`sim/services.gd`): 1 worker per 40 places, at least 4, never more than the city's people could use; nothing is asked for under 1,000 people (volunteers); posts filled to the nearest tenth; empty building = 40% of places and reach. The numbers are constants in the code, not in data.
   Measured headless on the 52,700-person test city with 234 such buildings (far more than a player would build): 3,510 posts, 113 buildings short, average 52% filled. Listing the posts takes 2 ms; a whole month's traffic took 287 ms with staff (spread over days), no slower than a run without the posts (431 ms, a noisy comparison).
4. Commutes, vehicles, response time. **Done** (`sim/response_times.gd`).
   As built: police, fire and health only (schools are not slowed); full service within 1 minute's drive, fading to 25% at 4 minutes, also where there is no way through; homes more than 4 tiles from a road are left as before; 2 trips a month per station to homes in reach, at most 16 in the city (48 made the month's traffic too slow); vehicle size grows with the level. Coverage is worked out again when jams change.
   Changes from before: a far or jammed street now gets less service, also in old saves.
   At 50,000 people the speed test passes, but with little to spare: its slowest day was 89 ms against a 90 ms limit in one run.
5. Service view. **Done** (`sim/service_gaps.gd`).
   As built: "covered" means at least a quarter of full help; otherwise the biggest loss at the best station names the reason; "jam" means the drive is over a quarter longer than on empty roads, and a long way round counts as "too far". Schools have no jam reason. A home with no station of that kind at all is red too.
   Measured headless with 52,000 people and 48 police stations: opening the view takes about 175 ms once (another map view takes 20 ms), and the monthly redraw, spread over frames, takes at most 13 ms in a frame.
