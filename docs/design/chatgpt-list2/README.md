# List 2 U1 — screen design study (owner review required)

Mock-ups only. No design implementation or Windows build. Backgrounds are actual Syncity Unlimited captures of commit adf6f356bdcba14ee7487f71202a8ce6efa0dc29; overlay interface and region plot boundaries are illustrative, not a real game screen. Examples use the published showcase figures; this is not a save inspection or simulation result. Style B's approved category icon silhouettes, amber selection, order and dark bottom dock are retained. Proposed font: Inter, SIL Open Font License 1.1 (no font installed in the game in this change). Balanced 16 px edge margins, 8/16 px spacing, 12–14 px secondary labels, 15–18 px primary labels at Medium; contrast and fit checked for this design, not actual game click behavior. The new region screen is the map, with a city summary and clear Continue/New/Load buttons. Existing tools/pages must remain available in implementation; simplified mock-up tabs illustrate hierarchy, not feature removal.

| Screen | 1366×768 | 1920×1080 |
| --- | --- | --- |
| Region | [region](region-1366.webp) | [region](region-1920.webp) |
| In city | [city](city-1366.webp) | [city](city-1920.webp) |
| Open road tray | [tray](tray-1366.webp) | [tray](tray-1920.webp) |
| City Hall money window | [window](window-1366.webp) | [window](window-1920.webp) |
| Settings | [settings](settings-1366.webp) | [settings](settings-1920.webp) |

[Size and DPI comparison](size-and-dpi.webp): six simulated full-frame layout examples, Small 85%, Medium 100%, Big 120%, multiplied by Windows display scaling (100/125/150%) and capped to fit a 1120×640 logical workspace. At 1366×768, Big at 150% caps at 1.20; at 1920×1080, caps at 1.6875. Medium at 100% remains 1.0 on both resolutions instead of forced 1.5×. The examples check bounding geometry; actual Windows client-area behavior, font rendering, clicks and motion not seen. Proposed implementation must test physical client-area dimensions plus Windows scaling, with keyboard and pointer interaction. No AI approval; wait for Safar's yes before U2.

## Playtest 2 revision — 28 December (still U1, not yet implemented)

Safar's new assigned feedback in `docs/PLAYTEST-2.md` is included below. The earlier mock-ups remain for comparison. These are illustrations of proposed UI over actual city captures, not live gameplay screens. Only the wind turbine and junction-control prices shown are taken directly from the game's data and tool definitions; no invented transport ridership or finances. No feature is being removed.

| Playtest item | Proposed solution | 1366×768 | 1920×1080 |
| --- | --- | --- | --- |
| 9, 21 | Visible **Region** destination (returns to region-map main menu with save/dirty-city confirmation); simplified original outline icons on the approved dark dock, same categories/order and amber selection. | [City](playtest-city-1366.webp) | [City](playtest-city-1920.webp) |
| 11, 12, 18 | Quiet contextual map label; separate build-price and monthly upkeep fields; direct Sewage option alongside Water and Power. | [Utilities and build prompt](playtest-build-1366.webp) | [Utilities and build prompt](playtest-build-1920.webp) |
| 14 | Step counter, progress line, one primary guide action and hide/resume. | [Guide](playtest-guide-1366.webp) | [Guide](playtest-guide-1920.webp) |
| 15, 25 | One group for traffic signs/signals and turning lanes; road approach rows with three explicit direction controls, amber on allowed turns. Other traffic tools remain available. | [Traffic controls](playtest-traffic-1366.webp) | [Traffic controls](playtest-traffic-1920.webp) |
| 16 | Docked public transport window with separate Lines, Stops and Fares views, above the tray rather than covering it. Railway, bus, ferry and lines shown; other tools remain in the scrolling tray. | [Transport](playtest-transport-1366.webp) | [Transport](playtest-transport-1920.webp) |
| 17, 19 | Sidebar/scrolling services list; visible Garbage category; wording to be changed consistently in UI, never internal save keys. | [Services](playtest-services-1366.webp) | [Services](playtest-services-1920.webp) |
| 24 | One Remove Zone tool at the top level inside Zones, with all or category filters; retains existing building/road preservation semantics. | [Zones](playtest-zones-1366.webp) | [Zones](playtest-zones-1920.webp) |
| 20 | Small/Medium/Big and DPI fit, already shown above. | [Settings](settings-1366.webp) | [Settings](settings-1920.webp) |

Owner approval is needed for the proposals, including the revised icon family. Actual Windows display scaling, clicks, animation and region return behavior not seen. No redesign code changed.
