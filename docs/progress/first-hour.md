# Tonight's first hour (thread "Get Syncity ready for tonight's play"), status

Branch claude/hour-fixes (PR into claude/final). Import note: a fresh clone needs about 1 hour 10 minutes of Godot import here.

## Done
- PR 876 taken over: a building beside only a highway says it is not connected and how to join it (`sim/network_touch.gd`, test `test_network_touch`, passes).
- PR 893 taken over: `tools/random_input.gd` (seeded random mouse, wheel and keys).
- Pause: boats, birds, trains, ships, fire engines, ambulances and garbage trucks kept moving while paused (`AmbientView`, `GoodsView`,
  `EmergencyView`, `RefuseView` ran on frame time). They now follow `speed` set in `main.gd _step_visual_clock` (0 when paused). Test `test_pause_views`.
  Cars, rain, turbines, pedestrians, animals, smoke and farm machines already did.
- Dead buttons: `tools/dead_buttons.gd` walks the new city, City Hall, Graphs, World, Menu, Settings and all panels: 0 buttons with nothing connected
  (4,106 checks). A button that is connected to a handler that does nothing is not found by this.
- Tests run and passed: test_incremental_settings, test_quit_confirmation, test_undo, test_camera_limits, test_audio, test_new_plot_starts_paused.

- Sound: bulldozing had no sound of its own (the "bulldoze" sound was made but never played); now `Sfx.sound_for_build` picks build, bulldoze or error. Test `test_sfx_actions`. Sounds never played anywhere: select, construct, cash, siren (not changed).
- Merged into claude/final: PR 898 (first group).

- Real-mouse first hour (tools/new_player.gd, drives the wheel): plot and New City both work; street dragged by mouse, side streets, coal plant, water tower, police, fire, clinic, school, park by click; 41 people at 6 months, 42 to 47 at 24 months; saved; reloaded a populated city (plot run).
- PR 907: the top line's invisible cover swallowed every map click until the menu was opened once (serious, fixed, test).
- PR 914: "No power / no road" hint was hidden under the wheel top line (fixed, test).
- PR 904 select sound, PR 915 siren when a fire starts, PR 918 the Guide panel covered the Menu entries so "Save, load & more" did nothing by mouse (fixed, tested, re-run by mouse).

## Half done / not done
- Random input: seed 5 ran 700 events clean; 1,500 not run (software renderer too slow).
- Not checked: sound by ear, edge scrolling by hand (the tool switches it off), keyboard turning, policies and advice by mouse, construct and cash sounds (no natural trigger, still never played).
- Next exact step: play by hand on a real machine.
