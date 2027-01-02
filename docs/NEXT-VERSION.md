# The next playable version (Safar, 1 January, night)

**Every AI reads this first. Where an older list differs, this page wins.**

1. **One complete region comes first,** with empty plots and sample cities in it, all playable from the start.
2. **The first ten minutes:** pick an empty plot, plan, build roads, zone, set ordinances, start the game.
3. **Top three:** (a) menus and how quickly they respond; (b) roads, traffic and the city grid, including how roads look while they are drawn and joined; (c) the look of the game. It should feel pleasing.
4. **Deal-breaker:** confusing or ugly menus.
5. **Growth follows how the player plans.** A farming town is as valid as skyscrapers. Nothing is tied to a timetable for towers.
6. **Money:** warn early; bankrupt only if the player ignores it.
7. **Traffic jams:** better roads first; lanes and signals are optional.
8. **Zoomed in, these move:** people, cars, building work, smoke, farm animals.
9. **Safar plays when every screen has the new look.** Frame rate is not a condition for this version.

10. **Dragging a big zone lays small streets inside it,** and the player can switch that off. (Already in `claude/final`: `sim/zone_streets.gd`, with the switch above the zone cards. Read in the code, not played.)
11. **The region has four kinds of sample city:** small town, farming town, industrial city and big city. Reuse the ones we have where they fit (there are seven, none made as a farming or industrial town).
12. **A new city opens paused.** (Today it does so only for "own land"; on a region plot it starts running.)

## The week after (2 to 9 January)
No AI stops: every list holds work for the week. Order for everyone: 1 today's critical jobs; 2 faults from Safar's play test and laptop speed test; 3 speed and lighter models; 4 unfinished basics; 5 the future (mega towers and giant projects, more regions including Mumbai, district styles, land tools, commuters, phones and Mac). The game build is not started without Safar's yes.

## Owners
- The four sample cities and the paused start: Sakshi's Claude, 3-hourly build chat.
- Small streets inside zones: the road building thread.
- The complete region with its sample cities: Sakshi's Claude, 3-hourly build chat (`docs/SAKSHI-BUILD-LIST.md`, job 0). The Mumbai map and further regions come later.
- Roads: the Claude thread "Make road building look and feel great", which claims its own work.
- The look of menus and screens: the Claude thread "Redesign the game's menus". **Safar chose the wheel menu (direction C) on 2 January:** `docs/mockups-approved/menu-wheel.jpg`.
- Making the screens work, policies, trade, crops and building life: the one ChatGPT chat, Style B (`docs/CHATGPT-LIST-2.md`).
- Moving people, cars, smoke and farm animals: the Claude thread for animated models. Building work in the game (connecting Gemini's construction kit): the Claude thread "Make new models connect by themselves".
