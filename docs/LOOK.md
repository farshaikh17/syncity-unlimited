# The look of the game

This is the picture guide for everybody who draws something: the interface (V3-201 to V3-205) and the world (V3-108 to V3-117). The mock-ups were made on 2026-12-23 and shown to the owner, who has not answered yet. The owner also likes earlier mock-ups made by the Syncity project's Claude. They are not in this repository yet, so they are not taken into account here. Once they are, this guide will be brought in line with them. The owner's answer always wins.

**In one line:** a detailed model city photographed outdoors on a clear day, run from a calm, dark control desk with road signs on it.

## 1. The world

The game's own models already look good. The first picture below is the build menu's studio light (`tools/make_card_pictures.gd`), with no change to any model. The second is the same kind of building in the game today.

![The models in good light](images/look/models-in-good-light.jpg)
![The city today](images/look/city-today.jpg)

So the first job is light and colour, not more triangles. What the studio does that the city does not:

| | Studio | City today | Aim |
|---|---|---|---|
| White walls | Read as white | Read as grey | Sunlit white is nearly white, and never clipped |
| Sun | Warm `#FFF2DB`, clearly stronger than the sky | Weak against the sky light | One side of each building clearly lit, one clearly in shade |
| Shade | Cool, a little blue | Grey | Cool, and still readable |
| Colour | Brick, grass and awnings keep their colour | A grey-green veil lies over all | No veil in clear weather. Haze starts behind the city, not in front of it |
| Ground | - | One flat dark green | Fresh grass near `#6F8B4C` in the sun, with drier and darker patches |
| Trees | Healthy green | Many are brownish pink and look dead | Healthy green in spring and summer. Blossom and autumn colours only in their season, on some trees |

- **Buildings are the brightest thing on the ground, and grass is quieter than any roof.** The eye should land on the city.
- **Saturated colour is for small things:** awnings, cars, signs, flags, containers. Large walls stay brick, plaster, stone, concrete and glass.
- **Leave amber `#FFC233` and sign green `#12654A` to the interface.** Amber means "this is picked".
- **Zone colours are the same on the map and in the menus:** homes `#5CC766`, shops `#579EF2`, industry `#F2C240`.
- Night: warm windows and street lamps on deep blue, never black.
- The interface covers the lowest 92 and the top 54 points of a 1280x720 layout. Judge pictures with that in mind, and leave the interface on in at least one of them.

## 2. The interface

![Main screen](images/look/main-screen.jpg)
![City Hall](images/look/city-hall.jpg)
![Start menu](images/look/start-menu.jpg)

The city behind the mock-ups is a screenshot of today's game with its colours corrected by hand. It is a hint for V3-108, not a render.

**Where things are.** Everything lives in one bar at the top and one desk at the bottom. Nothing else stays on the map: advisers show their face only when something is wrong, and messages leave by themselves.
- Top: the city's sign, date and speed, money, next goal, demand, weather, and four buttons.
- Bottom left: a small map of the whole city. Click it to go there. The map views open from it.
- Bottom middle: the build buttons in groups. Bottom right: undo, redo, cheats.

**The city sign** is the one decorated thing: a green town sign with a white line, as at the edge of a town. It shows the name and the population, and returns as the title of the start menu. Do not use it for anything else.

**Colours**

| Name | Value | For |
|---|---|---|
| Desk | `#1D303D` | Bars and windows. Solid, not see-through |
| Raised | `#2B4453` | Buttons and cards |
| Well | `#13222C` | Tracks, charts, side lists |
| Amber | `#FFC233` | What is picked, always with dark text `#1B2830` on it |
| Sign green | `#12654A` | The city sign only |
| Text, quiet text | `#F2F5F4`, `#A8BBC4` | |
| Good, bad | `#7ED29A`, `#FF8A73` | Blue and orange with the colour-blind setting |

**Letters:** Overpass, a free typeface drawn from the lettering on American road signs. 19 for numbers that matter, 17 for headings, 14 for text, 12 for the smallest. Sentence case.

**Pictures before words.** A building's card shows the building. Roads and traffic tools show a small drawing. The explanation is one line above the cards, for the card under the mouse.

**Windows** give the answer first and the details below. Pages are listed down the left side. One window is open at a time, and Esc closes it.
