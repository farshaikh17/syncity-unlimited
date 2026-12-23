# 23. People are born, grow up and grow old (V3-702)

## Today
Residents are only a count per building (`residents`, `sim/demand.gd`, `sim/housing.gd`). Schools and colleges have places (`sim/services.gd`); parks, playground upgrade, sports field, stadium and events exist. No elderly care.

## Build
- Three groups per home or district, as numbers, not individuals: **children, adults, elderly** (keep it cheap for 200,000 people). Monthly: births, children become adults, adults become elderly, deaths; newcomers are mostly adults with some children. A city can grow too old (worker shortage) or too young (school shortage). Time should be gentle: tune so a generation takes about 20 game years.
- Needs: children: schools, playgrounds, sports; adults: jobs, entertainment (cinema, theatre, stadium, events); elderly: care home and day centre (new buildings), clinics, quiet parks. Unmet needs lower that group's happiness; health lengthens life.
- Deaths feed cemeteries (brief 27). Show the age mix on the happiness page and the neighbourhood view.
- Old saves start with a balanced mix.

## Files
new `sim/ages.gd`, `sim/demand.gd` (workers from adults), `sim/civics.gd`, `sim/neighbourhoods.gd`, `data/services.json`, `data/tuning.json`, `sim/save_load.gd`, the happiness page, `tests/`.
## Done
- [ ] 50 game years in a unit test without the population collapsing or exploding.
- [ ] A small starting town is not harder than today.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
