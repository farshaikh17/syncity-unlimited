# 53. The Quaternius style and the owner's model packs

> **Newer, 26 December night:** the art rules and trial in `docs/HANDOFF.md` section 7 replace V3-926 and V3-927 here, and speed no longer comes first.

**The owner, 26 December: the whole game takes the clean, slightly cartoonish Quaternius style.** This replaces "realistic" in PLAN-V3, ART-REALISM and earlier briefs. One style only; do not mix it with realistic models. Mixing packs of this style is fine.

The packs are in the owner's `Downloads\3D` folder on the laptop: Downtown City MegaKit Standard (153 .gltf, reported by Gemini), cars, trains, a man, women, farm animals. Reported as CC0 1.0; **not yet confirmed**.

## V3-926. Review the packs (needs an AI that can read that folder)
1. For each pack: read its licence file. Copy it beside the files. **No licence file or not CC0: leave the pack out** and say so.
2. List what is in it, triangle counts, file sizes, what the game can use it for, what is missing (homes, industry, public buildings).
3. Copy only the files we will use to `assets/models/quaternius/<pack>/`, one line each pack in `assets/CREDITS.md`. Keep the added size small (under 60 MB at first).
4. Review #553 (trees), #562 (trial models) and #566 (street props): same style, licence recorded, not heavier than what they replace. Write pass or fail with the reason.

## V3-927. Models in the game (after V3-926, and after V3-925 is merged)
Buildings, vehicles and people from the packs, one group per pull request, each with a far version. Frames per second must not drop (brief 51). Files: `game/building_view.gd`, `game/car_sampler.gd`, `game/vehicle_models.gd`, `game/pedestrian_view.gd`.

## V3-928. Roaming animals (after V3-926)
Farm and park animals that wander near farms and parks. **Looks only**: no rules, no happiness. A cap on the number drawn, none far away, off on Low if it costs frames. Files: new `game/animal_view.gd` and the few lines that start it.
