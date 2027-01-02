Corrected 2 January

# Menus: the wheel look (approved 2 January)

Safar picked the wheel and asked for it "simple and friendly". This page replaces the 31 December look ("Obsidian Glass" / "Alabaster Daylight"). Where `docs/ui-premium-screens/` or older notes differ, this page wins: take from them **what a screen must contain**, not how it looks. No left rail or drawer.

The approved picture (a mock-up: build to match it):

![The wheel look](UI-PREMIUM-wheel.jpg)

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
- **Round bubbles:** `WheelStyle.round_button(button, diameter, fill, rim)` and `WheelStyle.round_face(button, icon, word, colour)`: Build, the group bubbles, Map and Undo.
- **Warnings and notices:** leaf box with a 4px left edge in the warning colour, headline in capitals (see `ui/notices.gd`).

## The playing screen
- **Top line** (`ui/wheel_top_line.gd`): city, money and people on the left; date, pause, play, faster, advisers, graphs and the menu on the right. No boxes, on a shade that fades downwards. Anything new goes in the menu, not on the line.
- **Nothing along the bottom.** News and warnings are in the menu; a warning shows as a small card only when needed. Map and Undo are round bubbles at the bottom left.
- **Building card:** title band, picture, one line, upkeep, level bars, one big Upgrade button, and a line to the building. Everything else goes behind "More".
- Nothing sits over the wheel.
- No information may depend on hovering: phones come later.

## Switching dark and light
Dark is the default, as in the approved picture; Settings still offers light and automatic. `WheelStyle` reads `UiTheme.is_dark` when called. Put the colouring in one function, call it once, and register it with `UiTheme.add_listener(that_function)`.

## Build button, bubbles and wheel
- `ui/wheel_menu.gd`: the Build button (66px, drag it anywhere; the place is remembered), the wheel and the reminder of what is in hand. `ui/wheel_bubbles.gd` lays the bubbles towards the free side; `ui/wheel_ring.gd` draws the slices.
- Tap Build for the bubbles; a bubble opens its wheel and the bubbles stay, so one tap switches group. Right-click the ground, B, a long press or the old number keys open the wheel of groups. Tapping the middle goes back.
- Both come from `WheelCatalogue.choices()`. A new building appears by itself; add a line to `RULES` in `ui/wheel_catalogue.gd` if it lands in "More". Never more than eight slices.
- `BottomToolbar` still holds the tools, prices, locks and drawing options. The old look comes back if the game is started with `-- --old-menu`.
- `tests/test_wheel_menu.gd` checks that every tool and group can be reached.

## Spacing (one rule for every screen)
The numbers live once, in `ui/wheel_style.gd`. Use them; do not type your own.
- **Round shapes** (the middle of the wheel, round bubbles): a text keeps `WheelStyle.CIRCLE_CLEAR` (12 percent of the circle's width) clear on each side, measured along the text's own line. The circle is narrower near its top and bottom, so a line there gets less width. `WheelStyle.circle_room(diameter, y)` gives the width allowed at a height, and `WheelStyle.circle_stack(items, diameter)` lays out a whole stack of lines: long names go onto two or more lines, then a little smaller (never below `MIN_TEXT_SIZE`); words are never cut, nothing is shortened with "...".
- **Boxes** (panels, cards, buttons, pop-ups, tabs): a text keeps at least `WheelStyle.EDGE_PAD` (6 px) from the edge of its box and from the window's edge, at 1366x768 and 1920x1080.
- Nothing is cut off, nothing touches or overlaps another text. Write the longest name and the biggest number a screen can show, not the usual one.
- `ui/ui_spacing_audit.gd` (class `UiSpacingAudit`) checks a screen that is open against these rules, and `tests/test_ui_spacing.gd` opens the screens at both sizes with the longest names and the biggest numbers. A new screen is added to the list in that test.

## Still to restyle
Settings, graphs, budget, advisers, guide, trade, new city, load and save, main menu, and the other windows. City Hall and the map views are being designed in the wheel's style separately.
