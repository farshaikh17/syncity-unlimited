# Random region map (approved by Safar, 30 December 2026)

The three pictures here are the approved design for the region map on the menu screen.
They were rendered outside the game. They are the target for the game, not game code.

## The three map types
| Picture | Sea on the | Mock seed |
|---|---|---|
| `approved-map-1-sea-west.jpg` | west | 11 |
| `approved-map-2-sea-south.jpg` | south | 24 |
| `approved-map-3-sea-east.jpg` | east | 37 |

Every new map is random; all three types must be able to come up.

## What Safar approved
- City lands of different sizes and shapes, some with much more room to grow. No equal squares.
- Highways and railways curve and run in different directions. No grid or tic-tac-toe shape.
- A bridge wherever a road or railway crosses water.
- The textures and trees of this mock, following the models the game already has.
- Inside a city, the terrain, rivers, coast and roads are exactly those of its land on the region map.

## How the pictures were made
`make_mock.py` (Python with `bpy`, `numpy`, `Pillow`):
`python make_mock.py 11 W out 1600 20 "Mock - random map 1"` (seed, sea side, output name, width, samples, label).
It shows the method for plots, routes, rivers and bridges. It is a sketch: do not copy its shortcuts into the game.
