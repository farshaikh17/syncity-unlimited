# 48. Painted campus, park and industry areas (V3-883)

The owner wants these (25 December). The worry was that they get complicated, so this is one extra choice on the districts that already exist (`sim/districts.gd`, World window, Districts tab). No new painting tool, no new currency, no levels.

- Each district gets a **kind**: Ordinary (default), Campus, Park or Industry area. One control in today's menu style. Old saves load as Ordinary.
- Each special kind has **one** clear effect, counted from what already stands inside the painted area:
  - **Campus:** with a school or university inside, education in the district is higher.
  - **Park:** with parks or a visitor centre inside, land value and visitors are higher.
  - **Industry area:** with a mine, well or farm and a factory inside, they produce more.
- The district card says in one sentence what the area gives now, or what is missing for it to work. Put the numbers in `data/tuning.json`.
- A help topic that says only what the code does.
- Tests: each kind with and without its buildings, change of kind, removal, save and load.
