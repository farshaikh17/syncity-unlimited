# Brief 50: the new interface ("Daylight")

The owner approved this design on 2026-12-25 and asked that other AIs build it. It replaces the dark look in `docs/LOOK.md` section 2 for all screens. You do not need to ask anything to start: if something is not covered, follow the nearest screen in the pictures.

**Suggested builder:** Antigravity, after its environment work, because it can look at its own pictures. **Reviewer:** Gemini and the owner.

**Stop rule:** do step 1 only, open its pull request with **light and dark side by side**, and wait for the owner's approval before step 2.

## The pictures
In `docs/design/ui2/`. The mock-up source is `source/m.py` (HTML, with every size in its CSS) and `source/s.js`. Where this text and the CSS differ, this text wins. Text, numbers and the city in the pictures are examples; show what the game really knows, and do not invent a figure the game does not have (leave it out and say so in the pull request).

`1-main-screen.jpg`, `2-build-menu.jpg`, `3-city-hall.jpg`, `4-building.jpg`, `5-start-menu.jpg`, `6-dark-mode.jpg` (dark mode; its night city is faked by darkening a day picture).

## Dark mode direction (the owner, 25 December)
Dark is approved, but it looks a little off and less premium than light. Where this section differs from the table, the picture or the rules below, **this wins**, for dark mode only.
- **Neutral graphite, not navy.** Three clear layers: floating panel `#16181D` at 78% with the blur, window `#1B1E24`, cards `#252932`.
- A thin bright line along each panel's top edge (white, about 18%) and a softer, wider shadow (offset 0,18, blur 48, black 40%).
- Headline figures white `#FFFFFF`; labels a quieter grey `#A3ABB9`.
- Blue only on the selected item and the main button, a little brighter (`#3D68F0`, white text).
- Fuller bars: homes `#3DD67F`, shops `#4A9BFF`, industry `#FFB524`.
- More empty space than in the picture.
- The city behind stays clear: no grey wash or dimming over it.
- Text must still reach 4.5 to 1 over a bright city. If it does not, raise panel opacity (up to 84%) or lighten the grey, and say which.

## Rules
- Bright or dark frosted panels float over the city with a lot of room around them. One strong blue marks what is selected and the main button, nothing else.
- Fewer things on screen. Every feature and keyboard key that exists today stays; things are regrouped, never removed. Before you start a step, list what the old screen does, and tick each item in the pull request.
- Words: sentence case, plain, no internal names.
- Our own line icons (`ui/tool_icon.gd`: 24 grid, 1.8 line, round ends, no fill). 28 in the dock, 22 in the top bar. An icon has its word under or beside it, except the clock buttons.
- Font: Figtree (`source/figtree.ttf`, SIL Open Font License, may be sold with the game). Copy it and the licence to `assets/fonts/`, add it to `assets/CREDITS.md`. Sizes: 52 title, 40 headline number, 22 window title, 16 section, 14 body, 12.5 smallest.
- Radius: 24 start panel, 18 panels, 12-14 buttons and cards. Spacing in steps of 4; 14 from the screen edge. Shadow: offset 0,12, blur 32, black-blue at 22% (dark: 40%). 1 px panel edge.
- Every panel gets its colours from the theme (`ui/ui_theme.gd`). No colour written in a screen's own file.

## Colours
| Name | Light | Dark | Use |
|---|---|---|---|
| Panel | `#F8FAFD` 86% | `#16181D` 78% | floating panels, over a 22 px blur |
| Window | `#F8FAFD` 95% | `#1B1E24` | City Hall and other large windows |
| Panel edge | white 90% | white 10% | 1 px |
| Card | `#FFFFFF` | `#252932` | cards and inner blocks |
| Ink | `#142033` | `#EEF2F8` | text, icons |
| Quiet ink | `#56667E` | `#A3ABB9` | secondary text |
| Well | ink 7% | white 9% | secondary buttons |
| Track, divider | ink 11% | white 12% | |
| Blue (fill) | `#2F5BEA`, white text | `#3D68F0`, white text | selected, main button |
| Blue text | `#2F5BEA` | `#8AA8FF` | links |
| Hover wash | blue 12% | `#5B82FF` 22%, text `#A9BFFF` | |
| Good | `#177A4F` | `#5FD39A` | always with a word or icon |
| Problem | `#B8401A` | `#FF9878` | always with a word or icon |
| Homes, Shops, Industry | `#2E9E57` `#2F7DE1` `#C98A10` | `#3DD67F` `#4A9BFF` `#FFB524` | zones only |

The colour-blind setting keeps swapping good and problem to blue and orange, in both modes. Text on a panel must reach a contrast of 4.5 to 1 over both a bright and a dark city.

## Light, dark, automatic
Setting "Menu colours" in Settings, saved in `sim/game_settings.gd`: **Automatic** (default), **Light**, **Dark**.

Automatic follows the game's sun (`game/day_night.gd`, `time_of_day` 0 to 1; a whole day is 12 minutes at normal speed):
- Becomes dark when `time_of_day` passes **0.76**, light when it passes **0.27**. One switch at dusk and one at dawn; nothing in between changes it, so weather and clouds cannot flicker it. Do not use `is_night()` for this.
- Changes by cross-fading all theme colours over **2 s**. No flash, no sound, no notice.
- Waits while a window or build tray is open or the mouse is over a panel, and switches when that ends.
- Never switches twice within 60 s.
- With a fixed time of day (morning, noon, sunset, night) it takes that time's colours at once: only night is dark.
- On loading a city, takes the right mode at once, with no fade.
- The start menu follows the city behind it.

## Blur
A shader on the panel background that reads the screen behind it. Setting "Frosted panels" (on by default; off on the lowest graphics quality): off means the same colours at 97% with no blur. Measure the frame time with it on and off and write both in the pull request.

## Movement
- Hover: blue wash; dock buttons and cards rise 3 px in 120 ms ease-out. Press: scale 97% in 60 ms.
- Windows and trays fade in and rise 12 px in 180 ms; close in 120 ms. Money counts to its new value in 300 ms.
- Keyboard focus: 2 px blue ring, 2 px outside. A focused button keeps its own text colour.
- A "Reduce motion" setting turns movement and counting off.

## Touch ready (phones and Macs later, brief 49)
- Nothing is reachable only by hovering: a tap or long press shows the same tip and card details.
- Touch targets at least 44 px.
- Panels are laid out with containers so they can stack; on a narrow screen a side panel becomes a bottom sheet. You do not build the phone layout now, you only avoid fixed positions that block it.

## Layout
- Designed at 1280x720 layout size (the game stretches it), checked at 1366x768 and 1920x1080, and at 125% interface size.
- Top left: city name, people, money, monthly change; under it "City wants" (Homes, Shops, Industry, with words); under that the advisers as one "tips" chip that opens the list. Top middle: date, speed, weather. Top right: City Hall, Graphs, World, Menu.
- Bottom middle, 9 groups: Select, Roads, Zones, Utilities, Services, Transport, Parks, Landmarks, Bulldoze. Traffic joins Roads; Homes, Shops, Industry join Zones; Power, Water join Utilities; Schools joins Services; Rewards, Special, Future join Landmarks. Anything newer in today's dock goes into the nearest group; say where in the pull request.
- Bottom left: Map (small map and map views). Bottom right: Undo, with Redo beside it when there is something to redo, and Plan while it applies. Cheats moves into Menu. News and save messages become short notices that leave by themselves.
- Build tray: sub-tabs, at most six cards a page with page arrows, a detail column for the card under the mouse or finger. A locked card is grey and says what unlocks it.
- City Hall: six pages in place of today's long list (Money, Services, City rules, Neighbours, Homes and land, Projects and goals). Each opens with the answer in one large figure. Every old page's content lives on in one of them.
- Building window: right side; picture, one-line verdict, two meters, what it is connected to, then "What would make it better" with a button that does it.
- Start menu: the city fills the screen, a 380 wide panel at the left with a "Continue" card (city picture, name, people, year), then the other actions. The crash note is a small notice at the bottom right.
- Screens not drawn (New City, Load, Settings, Help, World, Graphs, Traffic, Transport, region map, the small windows) use the same window, list, card and button pieces.

## Steps, one pull request each
Task numbers are given in TASKS.md by the plan thread. Each pull request changes `ui/` (plus the few named files), runs the full tests, clicks through what it changed, and attaches pictures at 1366x768 in light and dark beside the design picture.

1. **Theme and main screen:** font, colours for both modes, automatic switching, blur and its setting, button states, top cards, 9-group dock with today's trays restyled, notices, bottom corners. Test: the mode switches once at dusk and once at dawn; every dock group reaches every tool it used to. **Then stop for review.**
2. Build tray with sub-tabs, cards and the detail column.
3. City Hall frame and Money page.
4. The other City Hall pages.
5. Building window and the other small windows (person, vehicle, road, lane).
6. Start menu, New City, Load.
7. Settings, Help, Controls, Mods, Music, AI player.
8. World, region map, Graphs, demand, Traffic, Transport.
9. Cheats, guide, milestone and event cards, loading screen; update `docs/LOOK.md` section 2 to this design; remove the old theme.

Until step 9, old screens take the new colours and font through the theme, so the game never looks half broken.

## Do not
Touch `sim/` rules, delete a feature, add a paid or unclear-licence asset, or weaken a test to make it pass.
