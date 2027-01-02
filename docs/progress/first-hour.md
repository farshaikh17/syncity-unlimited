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

## Half done / not done
- Random input: seed 5 (the one that ran out of time before) reached event 0 and then did not print again in 20 minutes on the software renderer;
  not ruled out as a freeze, not proven either (this machine draws about one frame in several seconds). Seeds 1 to 4 and 6 finished in the other thread.
- Not played by hand this session: the whole first hour by mouse (`tools/new_player.gd`), sound by ear, edge scrolling by hand.
- Next exact step: run `tools/random_input.gd -- 5 300` on a machine with a GPU and look at the frame time around the first stall.
