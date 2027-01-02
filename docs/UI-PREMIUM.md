# Menus: the wheel look (approved 2 January)

Safar picked the wheel and asked for it "simple and friendly". This page replaces the 31 December look ("Obsidian Glass" / "Alabaster Daylight"). Where `docs/ui-premium-screens/` or older notes differ, this page wins: take from them **what a screen must contain**, not how it looks. No left rail or drawer.

Dark:

![Wheel look, dark](UI-PREMIUM-wheel-dark.jpg)

Light:

![Wheel look, light](UI-PREMIUM-wheel-light.jpg)

## The rules
- One thing to do per screen. Big targets, few words, plain words ("Police", "Keeps crime down"), never code names.
- A price is shown where the choice is made. A locked thing says why in one line.
- Every screen has an obvious way back or out. Right-click or Esc goes back.
- No boxes inside boxes. No thin 1px outlines around panels. Nothing clipped at 1366x768 or 1920x1080.
- Dark and light both work and switch while the screen is open.

## Shared parts: `ui/wheel_style.gd` (class `WheelStyle`)
Build from these. Do not type colours or font names into a screen.

| Use | Call | Dark | Light |
|---|---|---|---|
| Surface | `WheelStyle.ground(alpha)` | #0A1220 | #F6F4EF |
| Text | `WheelStyle.ink()` | #FFFFFF | #0A1220 |
| Second text | `WheelStyle.dim()` | #9FB0C8 | #4E5B73 |
| Main action, current choice | `WheelStyle.accent()` | #28C3D4 | #0B7C89 |
| Text on the accent | `WheelStyle.on_accent()` | #04212A | #FFFFFF |
| Faint fill (rows, quiet buttons) | `WheelStyle.wash(alpha)` | text colour, faint | same |

Money in, money out and warnings keep `UiTheme.GOOD`, `UiTheme.BAD` and the warning colours.

- **Panel:** `WheelStyle.panel(pad)` gives a `PanelContainer` with the "leaf" corners (4px top left and bottom right, 24px top right and bottom left) and a soft shadow. For an existing panel, set `WheelStyle.box(WheelStyle.ground(), 8, pad, true)` as its `panel` style.
- **Title band:** a strip in `accent()` across the top of a window or pop-up, holding the title in capitals in `on_accent()` and the close button tinted the same. Copy the `paint` function in `ui/building_info_panel.gd`.
- **Text:** `WheelStyle.label(text, size, color, title, strong)`. Titles are capitals in Barlow Condensed Bold (`title = true`); plain words are Barlow Medium; `strong` is Barlow Bold. `WheelStyle.title_font()` for a label you already have. Fonts and their licence are in `assets/fonts/`.
- **Buttons:** `WheelStyle.button(text, kind, size)`. `"main"` once per screen, `"quiet"` for the rest, `"chip"` / `"chip_on"` for tabs and filters.
- **Warnings and notices:** leaf box with a 4px left edge in the warning colour, headline in capitals (see `ui/notices.gd`).
- **Top line:** no cards; city, money, people and date in Barlow Condensed on a shade that fades downwards (`_build_top_line` in `ui/top_bar.gd`).

## Switching dark and light
`WheelStyle` reads `UiTheme.is_dark` when called. Put the colouring in one function, call it once, and register it with `UiTheme.add_listener(that_function)`.

## The wheel itself
- `ui/wheel_menu.gd`: the Build button, the wheel, and the reminder of what is in hand. `ui/wheel_ring.gd` draws the slices.
- `ui/wheel_catalogue.gd`: which building sits in which slice and tab. A new building appears by itself; add a line to `RULES` if it lands in "More". Never more than eight slices.
- Open with the Build button, B, right-click on the ground, or the old number keys.
- `BottomToolbar` still holds the tools, prices, locks and drawing options. The old side rail comes back if the game is started with `-- --old-menu`.
- `tests/test_wheel_menu.gd` checks that every tool can be reached.

## Still to restyle
Settings, graphs, budget, advisers, guide, trade, new city, load and save, main menu, and the other windows. City Hall and the map views are being designed in the wheel's style separately.
