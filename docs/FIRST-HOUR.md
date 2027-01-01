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
