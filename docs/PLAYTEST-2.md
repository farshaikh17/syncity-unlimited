# Playtest 2 (28 December 2026)

The owner's second playthrough, on the Windows build of 28 December (main at e94d6a85 or close), new random city.
Every point is here. "Checked" notes come from reading the code, not from playing.

## Rules
- The owner makes every visual judgment. Put the picture in the chat under a line starting "👀 LOOK AT THIS", say in one
  sentence what to look at and what to decide, or give a direct link if the picture cannot be shown.
- One owner per job.

## Liked
Music and sound controls are smoother. Changing graphics settings makes sense. Pause now works. Roads curve well and build
themselves nicely. The flyover, once built, looks good. The turbine's prompts and animation are good. The main menu look is better.

## Speed test (Intel UHD, 1920x1080, 0 buildings)
| Quality | 25 Dec (1920x1009) | 28 Dec, street / neighbourhood / whole city |
|---|---|---|
| Low | 26 to 35 | 19.3 / 19.1 / 18.8 |
| Medium | 18 to 23 | 16.3 / 17.4 / 15.7 |
| High | 6 to 7 | 7.2 / 6.3 / 6.0 |
| Very high | 2 to 4 | 2.4 / 3.6 / 3.3 |

**S1 (high priority).** Low and Medium got slower since 25 December; High and Very high did not.
Checked: the Low settings themselves are unchanged. On an empty map, triangles and draw calls did not go up, and the game's own
per-frame work (no drawing) stayed under 7 ms in both versions, on a cloud machine. The 7% larger window explains only a
little. Ground, water, sky and tree drawing all changed since then (PR 614/615/627/631). **Cause not found.** Next: the
owner presses "Show what is slow" on the result screen and sends the picture; that measures each part on the laptop.
Note Low is the same at all three heights, so look at costs that do not depend on what is in view.

## Faults
1. Building a flyover gave an error and the game lagged. Fixed on playtest (claude/playtest): tool_controller.gd
   _flyover_preview_plan() / _describe_flyover() now show the problem in plain words during the drag, before the player lets go
   (e.g. "Its ramps need a clear straight stretch", "Too short. A flyover needs 7 tiles").
2. Adding coal and oil (cheat menu) seemed to do nothing. Fixed on playtest: resource_view.gd colours deposits while the cheat
   brush is active (_brush_kind / forced_on), so deposits show while the brush is held. Cause of the lag not found (frame rate is
   low anyway).
3. Two bus stops ended up right next to each other. Fixed on playtest: transit.gd bus_spacing_problem() enforces
   physical_stop_gap_tiles and refuses stops that are too close.
4. Low density homes: the owner zoned 3 tiles and only 1 seemed to build. Not checked; needs owner play input.
5. The view or interface keeps turning around when a new road is made. Not checked; needs the owner to say what turns.
6. No building sequence when the wind turbine was placed. CraneAndScaffold.compute_site_schedule() exists in sim/ but is not
   wired into building placement; wiring it in is a larger integration (others own models/region/menu styling).

## Questions, answered from the code
7. New soundtrack: not in the game. It still has the 10 computer-made tracks. No new track has been added to the repo.
8. Back to main menu: the Menu button has New City, Load, Save and Quit, but nothing that leaves the city for a title screen.
9. Regional map: it exists (World button, and "Land in the region" or "Mumbai (real map)" under New City). The owner did not
   find it, so make it obvious.
10. Graphics settings not visibly different: Low and Medium differ only in sharpness (60% and 67%), shadows and reflections,
    and trees cast no shadows, so an empty map looks the same. High adds full sharpness and more shading.

## Look and interface
11. Prompts and map labels feel cluttered: fix size, spacing, fonts and the boxes around text. It still looks like a cheap game.
12. The build pop-up (for example wind turbine: cost, upkeep) looks bad.
13. The turbine model and its side picture look poor.
14. The in-game guide should look premium.
15. Turning-lane controls look very bad.
16. Transport screens look cheap.
17. Services: replace the tabs with a scrolling list or sidebar.
18. Sewage is hidden behind a click beside Water; make it easy to find.
19. Rename "rubbish" to "garbage".
20. Let the player change the size of menus and bars.
21. Update the tool icons.

## Organisation of tools
22. Roads move inside one Transport button.
23. Mines and wells (coal mine and so on) must not sit with industrial zones.
24. One "remove zone" tool in the main zones category, with options.
25. Traffic signs and signals are in separate places; put them together.

## Models and art
26. Roads where 3 or more roads meet do not look good.
27. Road and flyover models are weak even on High.
28. Oil plant and gas plant models look very bad.
29. Models in general are poor, including future buildings (for example the freezing plant).
30. Too few choices (one nightlife building, one cemetery option and so on).

## Missing or unclear
31. Roundabouts are locked.
32. Future and reward buildings are already unlocked in a new city.
33. Proper demolition animation when bulldozing, like SimCity.
34. Park and footpath building animation not seen.
