# First hour of play (branch claude/first-hour, draft PR 815 into claude/final)

Task from Sakshi, 1 Jan 2027. Parts A to E. Never merged into main, no force-push, no test weakened or deleted (tests that expected
locked tools were changed to the new "no levels" rule, see Part C). Anything not run is marked "not run".

How to run the tools used here (software renderer, slow: about 30 s per picture):
- Headless new player: `godot --headless --path . --script res://tools/first_hour.gd -- <bare|services|big|rich|idle> <months> [region seed]`
- Real mouse input through the menus: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --fixed-fps 60 --script res://tools/new_player.gd -- /tmp/np`
- Tests: import first (`godot --headless --path . --import`), then `TEST_PART=1/3 godot --headless --path . --script res://tests/test_runner.gd` for parts 1 to 3.

## Status by part

### Part C (done so far)
- S3 music: the game did start music (the status bar says "Now playing: After the Rain" at the start of a city). The tracks are
  recorded quietly (about -22 dB on average); at the default sliders (master 0.8, music 0.6) they came out at about -28 dB.
  The Music channel now lifts them by 10 dB with a limiter (`audio/audio_mixer.gd`), test added in `tests/test_audio.gd`.
  Not heard on real speakers (no sound device here): the level is measured with ffmpeg, not listened to.
- Part 2, no levels and no unlocking: `MilestonesSystem.enforce_unlocks` is false and `is_unlocked` is true for everything, except
  futuristic buildings when the city option says "never". The future option starts "Open from the start" (the "From 8,000 people"
  choice is gone), beginner mode is off, and old saves that said otherwise open everything on load. The population milestones stay
  as city-size names only. Tests that expected locked tools now expect open tools (test_ai_player, test_beginner,
  test_build_card_readability, test_casinos, test_city_depth, test_city_options, test_finding_tools, test_goose_milestones,
  test_milestones, test_new_player_clarity, test_play_screens, test_road_actions).
- 9 (new city keeps its money): `tools/first_hour.gd idle 24` on a fresh city: $50,000 at month 0 and at month 24.

### Part A (in progress)
Found and fixed:
- The "Small" sample city (region seed 801, plot 14) stopped with a script error when loaded (`main.gd` `_load_city`: the region
  now has 9 plots). Now it plays as a city of its own.

- The hint over zoned land with no road: "N zoned tiles have no road beside them. Nothing grows there until a road reaches them."
  (`ui/top_bar.gd`, `SimWorld.count_unpowered_zoned_tiles_without_road`, test `test_zone_no_road_hint`).
- Real-mouse new player (`tools/new_player.gd`, QUICK=1 skips the menu clicks): a street of 16 tiles costs $160; coal plant $4,000, water
  tower $1,500, police $1,200, fire $1,200, park $200, all placed by click and confirmed in the Build dialog. After 6 months 72 people,
  after 24 months 93 people, 33 buildings, money $40,334 to $45,302 (+$326 a month). Save worked. The step "Menu, back to region, load
  again" did not finish in the script (it stopped after "Connecting the region"): NOT confirmed by mouse. Loading a saved city is
  covered by `tools/sample_check.gd`, which opens all 7 sample cities and plays 12 months.
- First Roads click: in the early runs (np, np2, np3) the first click on the Roads rail button was ignored and the second worked. In all
  six later runs on the merged branch the first click opened the drawer. Not reproduced, cause not found; the script still clicks twice.
- Real-mouse run on the merged branch, street starting on the highway: 6 months 46 people, 24 months 56 people and 17 buildings,
  money $40,338 to $40,058 (steady). Save, Menu, Return to Region worked and the region map shows "Quick Town 4 · 56" with a
  Continue button (picture `first-hour/back-to-region.png`). Reloading by `_load_city` worked in an earlier run (same city back, but
  with 0 people); in the run with 56 people the software renderer was still drawing after 15 minutes and I stopped it: reload of a
  city WITH people is not confirmed by mouse, only headless (`tools/sample_check.gd`, save/load tests).
- Run notes: my scripted runs that put the street one tile from the highway, or put power beside the highway, grew 0 people for 5
  years and ended near $0 with the game's warnings on screen ("Not connected to the highway", "Fire Station is not connected", "Money
  may run out in 1 month"). The warnings are clear, but the game does not say HOW to connect to the highway (drag the road ONTO the
  highway edge). Not fixed.
- For the region map's owner: the heading "Region map" and the hint line at the bottom of the region map have squeezed letters.
- Real-mouse findings (player traps, each clearly explained by the game, none fixed): a street that starts one tile away from the
  starting highway is "Not connected to the highway" and nothing grows; the preview of a power plant or service beside the highway
  says it is fine, but afterwards the game says "Not connected. Build a road right beside it" because the highway does not carry
  power or water (the preview counts the highway as a road; `game/tool_controller.gd` `_touches_network`); the guide step says
  "Place a Wind Turbine right beside your road" while the first sample plan suggests a coal plant.
- Freight paid far too much ($278,000 a month in Large Town against $58,000 of taxes). Income per load is now a tenth
  (`sim/freight.gd`). After the change `tools/sample_check.gd` shows Large Town +$37k a month (was +$281k) and City +$38k (was about +$350k); Town +$10k, Medium +$1k, Large about 0.
- For ChatGPT (menus, not mine): the Build confirm dialog is the grey default Godot look; the New City page preview is a flat green
  square with a lot of empty space.

### Undo (T8)
Undo and redo now also cover one-way turn-round, truck ban, bus lane, toll booths, junction control, transit lines and bus stops
(`sim/undo_history.gd`, test `tests/test_undo_road_settings.gd`). Not undone on purpose: ticket prices, transfer discount, toll price.

### Test crash fixed (Part E)
`test_daylight_ui` crashed the 3-part run (message queue overflow). Cause: `UiTheme._refresh_theme` made hundreds of separate theme
changes and every control re-themed after each one. It now changes everything with signals blocked and announces once
(`ui/ui_theme.gd`). The runner also frees nodes a test leaves behind. The three parts now run through (final run on the pushed code): part 1 and part 3 pass, part 2 fails only the 50k speed check (`50k pop benchmark`, about 100 to 113 ms against 90 ms on this machine; it also fails on old claude/final).

### Part B (PLAYTEST-2 fault numbers; "ran" = run in the game's code with a script or in the real-mouse run, "code" = read only)
- ran: 1 flyover (a 4-tile drag is refused with "Too short. A flyover needs 7 tiles to climb over and come down", a 12-tile drag works;
  the message is shown, but nothing shows what is allowed before the player lets go: not done); 3 two bus stops side by side (refused:
  "Too close to a bus stop. Leave at least one tile between stops."; fixed earlier); 4 low density, 3 tiles zoned (a strip of 3x1 made
  one house: a home lot needs about 2 tiles, so that is how lots work, not a fault; 9 zoned tiles gave 5 houses in 6 months).
- ran in the real-mouse run: 8 way back to the region map (Menu, Return to Region, picture `first-hour/back-to-region.png`); 9 region
  map is shown after Return to Region; 18 sewage, 19 garbage, 24 remove zone, 23 mines and wells: present as named tabs in the
  menus I opened (Utilities, Zones) but not each one clicked.
- code only, NOT played: 2 deposits colours while the brush is held; 5 view turns when a road is made (not reproduced in any run);
  6 wind turbine building sequence; 7 soundtrack (tracks are computer-made, nothing new); 10 graphics settings; 17, 20, 21, 25 (menu
  design or tool layout: ChatGPT); 22 roads inside one Transport button; 31/32 gates (gone, Part C).
- T3 stalls, T5 random input, T6 dead buttons, T9 keyboard and camera, T10 sound: only the 80-press `tools/click_through.gd` run (one
  error found and fixed). Not otherwise checked.
- Farm kinds (10): in code and UI; farm 3D models are not in the repo (model work is another thread's).
- PLAYTEST-1: not walked through one by one; the same applies.

### Reload of a city with people (tried twice more)
Run at the normal size (1920x1080) the reload was still drawing after 15 minutes; run at 1280x720 the two simulated game years had not
finished after 15 minutes either (stopped). NOT CONFIRMED by mouse. What is confirmed: the save and the region map entry ("Quick
Town 4 · 56"), headless load of all 7 sample cities, and the save/load tests.

### Part D: is 56 people slow because of the game or the zoning?
It is the zoning. `tools/first_hour.gd big 24` (street twice as long, twice the zoned land): 33 people after month 1, 87 after month 6,
105 after month 12, then it stops because every zoned lot is built (2 to 4 lots stay empty, too small). The short street (`services`)
stops at 62 people, the long one at 108: growth follows the zoned land. The real-mouse run zoned two small strips, and gave 46 people
at month 6 and 56 at month 24. The game's growth rate is fast enough (about 30 people a month at the start); the player needs to be told
to zone more, and the game does say "Demand is strong ... zone more". Not changed.

### Part E
Merged the newest claude/final (clean, no conflicts). Full test run on the merged branch, in 8 parts (`TEST_PART=n/8`): all pass except the known machine-speed check
`50k pop benchmark: slowest whole day under 90 ms` (113 ms here; it also fails on old claude/final). With the usual 3 parts the
run aborted in part 1: `test_daylight_ui` (claude/final's new theme code, `ui/ui_theme.gd` `_apply_button_states`) ran the engine out
of message-queue memory after many earlier tests, a signal 11 crash. It passes alone. Not my change and not fixed: ChatGPT's theme
code should not make every leftover control re-theme itself; splitting the run into 8 parts avoids it.

### Part D (first look)
`tools/first_hour.gd` on a 256x256 plot, $50,000 start, one street off the starting highway, power, water, police, fire, clinic,
school, park:
- short street (about 60 homes of zoned land): money falls about $230 a month after the first months (from $50,000 to $28,000 in
  3 years), people stay at 60 because all zoned land is built; nothing goes bankrupt.
- street twice as long: income turns positive after month 9, people about 120 after 4 years, money $46,000.
The game already says "Demand is strong ... zone more" when land is the limit.
Not done: a bigger balance pass with many kinds of players.

## Not run / not done
Everything not listed above.
