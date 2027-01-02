# Giant projects (job 11 of docs/SAKSHI-BUILD-LIST.md)

Branch `claude/mega-effects`, draft PR into `claude/final`. Nothing merged (the Windows build of 2 Jan is not confirmed built).

## Job 1: what worked and what did not, before this work (read in code, then played headless)
Worked: placing a site from the Rewards/Future menu, paying a stage in City Hall > Projects, stages built month by month, save/load at any stage, region "built once" rule for the Sky Tether, income when finished, procedural models per stage (mega_models.gd).
Did not: no pause or cancel; no power, water, rubbish or road need (a project in the middle of nowhere worked fully); radius 0 so no land value lift around it; only three projects and Gemini's models not used; a site that stood idle cost nothing; only the Sky Tether was shared. `wonders()` already skipped unfinished wonders (checked, now covered by a test).

## Done
- Gemini W4-16 Mind Campus (3 stages), W4-17 Glass Gardens (3), W4-18 Skyspire (4, 196/276/356/445 m incl. crane) from Drive Results 2 into `assets/models/owner/services/*_stageN_{near,mid,far}.glb`. `stage_models` in `data/services.json`; `ServiceView.stage_model_of` / `rising_of` (stage 0 is the old building site; during a stage the next model rises in four steps).
- New project `skyspire_mega` (Future menu, 4 stages, 4.4 M in all, 30,000 people suggested).
- `sim/mega_effects.gd`: fit 0.2 to 1 from road, power, water and rubbish; project draws power/water in the grid (`Utilities.get_balance`, supply sharing) and makes rubbish (civics); jobs, visitors, homes room, land value bonus and income scale with fit; 30 percent of the load while a stage runs; idle 12 months = abandoned: guarding cost and land value loss around it.
- `MegaProjects.pause/resume/cancel` (cancel returns half of the unused months), `command_bus.project_action`; buttons on City Hall > Projects, which also shows size, needs, gives and problems.
- Shared projects: Sky Tether and Mind Campus. Other cities of the region get a fifth of the income, a third of the jobs and half the visitors; the towns pay a quarter of the stage price.
- Balance (tools/mega_balance.gd, sample cities): a 98-person town needs 400+ years of its net income for Glass Gardens; the 19k City needs 5.6 years, the 33k Big City 6 to 10 years for Glass, Mind, Skyspire. The Sky Tether (10.5 M) needs about 22 years of a 33k city (it wants 50k people). No levels and no unlocking: everything is visible from the start; `needs_people` is only advice (shown in City Hall).
- Night lights: glass of the stage models glows (`game/mega_night_lights.gd`, driven by DayNightController).
- Tests: `tests/test_mega_effects.gd`. Tools: `tools/mega_play.gd`, `tools/mega_pictures.gd`, `tools/mega_balance.gd`. Test change: `test_mega_projects.gd` now expects four projects (was three).
- Pictures: /mnt/project-files/mega/{sky,mind,glass}_stages.jpg (rows = stages, columns = near, middle, far, night).

## Not done / not checked
- Workers on site are not drawn (the cranes are part of Gemini's models); construction traffic (trucks) is not modelled, only the visitors' trips after the project is finished.
- The wheel/City Hall layouts were not screenshotted at 1080p; the Projects page text was not looked at in the running window.
- Real Windows / Intel UHD speed not measured. Each stage model is 0.4 to 1.7k triangles near.
- Region-level play (two player cities sharing a project) only tested at data level (`region_projects`), not by playing two cities.

## Final test results (2 January)
- Full suite in 3 parts: parts 1 and 3 pass. Part 2 had one failure, the 50k-city "slowest whole day under 90 ms" speed check (106 ms), while the machine was busy. Run alone (`test_performance.gd`) it passes (74 ms). Not caused by this work.
- test_mega_effects, test_mega_projects, test_phase1_life, test_main_screen, test_ui_spacing all pass.
- Not checked: Windows / Intel UHD speed, Projects page in a running 1080p window, construction trucks (not modelled), workers on site (cranes are in the models only).
