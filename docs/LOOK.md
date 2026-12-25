# The look of the game

This is the picture guide for everybody who draws something: the interface (V3-201 to V3-205) and the world (V3-108 to V3-117).

**What the owner said** (2026-12-23), after seeing the game and the first mock-ups: it "just feels like a cheap Android phone game". The menus should be slimmer and modern, with our own icons. There are no other mock-ups. The first mock-ups had solid bars, amber blocks and a green town sign; they are gone, and section 2 describes what replaced them.

**In one line:** a detailed model city photographed outdoors on a clear day, with thin panes of dark glass over it.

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
- **Leave amber `#F2B950` to the interface.** It means "locked" or "look here".
- **Zone colours are the same on the map and in the menus:** homes `#5CC766`, shops `#579EF2`, industry `#F2C240`.
- Night: warm windows and street lamps on deep blue, never black.
- The interface covers the lowest 76 and the top 42 points of a 1280x720 layout. Judge pictures with that in mind, and leave the interface on in at least one of them.

## 2. The interface

**Being replaced.** The owner approved a new design on 2026-12-25: build from [brief 50](briefs/50-new-interface.md). The text below describes today's game.

A picture of the running game:

![Main screen](images/look/main-screen.jpg)

**What makes it look cheap, so we don't do it:** thick outlines, big blocks of bright colour, a different colour for every icon, filled cartoon shapes, cartoon faces, heavy letters everywhere, and pale sticker backgrounds behind pictures.

**Where things are.** An inset command bar at the top and one floating dock at the bottom. They use the same dark glass, slim corners and hairlines, with the city visible around their edges. Nothing else stays on the map: an adviser's badge comes up only when something is wrong, and messages leave by themselves.
- Top: separate the city identity, calendar/playback, treasury, next goal and demand with short hairlines. Money and population are the primary values; secondary readings are quiet. Give live readings stable columns so long city names, rich cities and weather descriptions cannot move the navigation. Large balances use M/B/T notation; the exact balance and full text are available on hover. Weather takes the remaining width before the four navigation buttons.
- Keep the top safe region at 42 points. At the bottom, tighter 51 × 44 point category controls use 22-point original line icons and 12-point labels. Use a quiet label for inactive tools, light fill only for the selected tool, and slim separators between functional groups. Leave the minimap and undo/redo space clear.
- Bottom left: a small map of the whole city. Click it to go there. The map views open from it.
- Bottom middle: the build buttons in groups. Bottom right: undo, redo, cheats.

**Colours** (`ui/ui_theme.gd`)

| Name | Value | For |
|---|---|---|
| Glass | `#11171C`, 84% for bars, 94% for windows | Everything that lies over the city |
| Raised, hover | White at 8% and 17% | Buttons |
| Hairline | White at 11% | Edges and lines, always one point thin |
| Well | Black at 38% | Tracks and charts |
| Picked | `#EEF2F3` with dark text `#11171C` | The one thing that is picked. Nothing else is this bright |
| Amber | `#F2B950` | Small signs only: locked, look here |
| Text, quiet text | `#F1F4F5`, `#A3B0B8` | |
| Good, bad | `#7ED29A`, `#FF8A73` | Blue and orange with the colour-blind setting |

Colour carries meaning or it is left out. Homes, shops and industry keep their zone colours; every other icon is white.

**Icons** are our own, drawn in code in `ui/tool_icon.gd`: lines of one thickness (1.8 on a grid of 24) with round ends, and no fills. A new icon follows the same rules.

**Letters:** Overpass, a free typeface drawn from the lettering on American road signs. Regular for reading, SemiBold for names and numbers that matter. 16 for headings and numbers, 14 for text, 11 for the words under an icon. Sentence case.

**Pictures before words.** A building's card shows the building, on slate, so the building is the bright part. Roads and traffic tools show a small drawing. The explanation is one line above the cards, for the card under the mouse.

**Windows** give the answer first and the details below. One window is open at a time, and Esc closes it. City Hall, the World window and Traffic have their pages down the left side. The start menu is a narrow strip of lines at the left; its other pages take the width they need, so that every choice is in sight, and have a back button at the top left.
