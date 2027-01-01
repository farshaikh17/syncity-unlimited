# Adding building models

A building model is three files in a folder under `assets/models/owner/` (any folder, also a new one):

- `<id>_near.glb`, `<id>_mid.glb` (optional), `<id>_far.glb` (a simple textured box)
- `<id>.model.json`, the description

Smallest description:

```json
{"type": "homes", "density": 1, "wealth": 2}
```

| word | meaning | if left out |
|---|---|---|
| `type` (required) | `homes`, `shops`, `industry`, or a list | |
| `density` (required) | 1, 2 or 3, or a range `[1, 2]` | |
| `wealth` | 1, 2 or 3, or a range | all |
| `size` | plot side in tiles it is meant for, `[1, 2]` | any plot |
| `height` | building heights in metres it suits, `[0, 34]` | any |
| `weight` | how often it is picked next to the others | 3 |
| `corner` | `true` for corner plots only | false |
| `kinds` | building kinds it is only for, such as `["offices"]` | all |
| `order` | keeps the picking order of the first models; leave it out for new ones | after those |

One model can have several uses: `{"rows": [ {...}, {...} ]}`.

Open the project in Godot once so it imports the new GLB files, then check:

```
godot --headless --path . --script res://tools/check_models.gd
```

A refused model is left out and the reason is printed; the game keeps running. A file is refused for: bad or unknown
words, a missing near or far file, a GLB that does not load, more than 60,000 near or 2,000 far triangles, or a size that
shows it was not exported in metres.

Every model can appear in every city (`max_models_in_a_city` in `data/owner_buildings.json` is 0, meaning no limit). To keep
video memory bounded, a model's near and middle meshes are read only when one of its buildings first comes close, and at most
`max_detail_models` (200) models hold them at once; the ones drawn longest ago are let go. The rest show their far box.
A model whose wealth or density no building asks for is widened until one does (`OwnerBuildingTable`), so none is left out.
Draw calls grow with the number of different models in view; that has not been measured again since the limit was removed.

Adding a model changes which model some plots show, also in saved cities (the choice is not stored in the save).
This covers zone buildings only. Parks, services, trees, vehicles and street items are still named in code.
An exported game cannot take new GLB files; they go in before the export.
