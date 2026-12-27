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

[Brief 50](briefs/50-new-interface.md) describes the shared menus. Style B in [the first playtest](PLAYTEST-1.md) sets the map HUD and city report layout.

- The top left shows the city name, population, money and demand, with adviser tips below. The clock and speed controls sit in the middle. City Hall, Graphs, World and Menu sit at the top right.
- The bottom dock carries the build tools. Map views open from the bottom left and Undo and Redo are on the right. Amber marks the active tool group. Cheats opens from Menu.
- City Hall, Graphs and World open at the side. City Hall lets players edit taxes for all income groups or choose one group. Graphs dedicate most of the window to the plot. Settings stays centered. Start, New City and Load leave the city visible behind them.
- Build cards show the actual building where a preview exists. Placement shows its purpose, price, upkeep and any problem with the site. Milestones show newly available tools and event notices stay near the map edge.
- Figtree and the original line icons are shared across the interface. Light and dark colours come from `ui/ui_theme.gd`. Players can choose a fixed theme or let it follow the time of day, turn off frosted panels, or reduce motion.
