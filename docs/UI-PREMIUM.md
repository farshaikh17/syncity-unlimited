# Premium menus: the approved look (31 December)

Safar approved both of Gemini's looks: **A (dark, "Obsidian Glass") is dark mode, B (light, "Alabaster Daylight") is light mode**, switchable in Settings and remembered.

![The two looks](UI-PREMIUM.jpg)

**The values below win where they differ from the picture.** They are copied from the Drive sheet SYNCITY_UI_PREMIUM_SPEC_SHEET.

## What matters most: how it feels to use
Safar: the colours are fine; the menus must not feel like a cheap game. So in the running game: even spacing, aligned rows, clear button states, nothing clipped or crowded at 1366x768 and 1920x1080, and few steps to reach each tool. A picture of the colours is not enough.

- Sizes are real screen pixels at 1920x1080 / 1366x768. The game stretches a 1280x720 layout today, so check the result on screen, not the number in the code.
- Money, population and date use numbers of equal width (tabular figures).
- The approved side menu layout and the X4B icons stay. The line icon style is for small interface symbols only.
- Inter and Plus Jakarta Sans replace Space Grotesk. Add the font files and their licences to the repository.
- The region map's code stays as it is; only its panels get this look.
- If the background blur costs speed, use the same colour without blur and say so.

## Sizes, spacing and colours
| What | A: dark | B: light |
|---|---|---|
| Font | Inter (SemiBold, Medium, Regular) | Plus Jakarta Sans (SemiBold, Medium, Regular) |
| Font licence | SIL Open Font License 1.1 | SIL Open Font License 1.1 |
| Icon stroke | 1.5px one-colour geometric line icons, 20px box | same |
| Game title, main menu (1920 / 1366) | 28px / 24px SemiBold, tracking +0.06em, all capitals | 28px / 24px SemiBold, tracking +0.04em, all capitals |
| Panel and pop-up title | 20px / 18px SemiBold, line height 1.25 | same |
| Section and button label | 15px / 14px Medium, line height 1.35 | same |
| Body and top-bar numbers | 13px Regular (500 weight for top-bar numbers at 1920) / 13px | same |
| Caption and cost tag | 11px Medium, line height 1.3 | same |
| Outer screen margin | 16px (12px at 1366x768) | same |
| Panel inside padding | 20px (16px) | same |
| Gaps | 12px between rows, 8px icon to label. No boxes inside boxes | same |
| Top bar height | 44px (40px), slim floating pill | same |
| Left tool rail width | 52px (48px), 12px gap to the open drawer | same |
| Build drawer width | 260px (236px), one clean column | same |
| Corners: panels, pop-ups, drawers | 16px | 16px |
| Corners: top bar, rail, toast | 12px | 12px |
| Corners: buttons, active tool | 8px | 8px |
| Corners: demand bars, small badges | 4px | 4px |
| Panel surface | #0F141A at 82% (blur 20px) | #F7F6F2 at 88% (blur 24px) |
| Pop-up surface | #121820 at 86% (blur 24px) | #FAF9F5 at 92% (blur 24px) |
| Outline, 1px | rgba(255,255,255,0.10) | rgba(15,23,42,0.08) |
| Divider, 1px | rgba(255,255,255,0.07) | rgba(15,23,42,0.06) |
| Main text | #F4F6F8 | #12161C |
| Second text | #9EA9B5 | #525C68 |
| Muted and off text | #687482 | #85909D |
| Accent (only active tool, main button, active speed) | #38BDF8 | #2563EB |
| Income | #34D399 | #059669 |
| Warning dot, 8px | #D97706 | #D97706 |
| Shadow: panels and pop-ups | 0 8px 24px rgba(0,0,0,0.28), 0 1px 2px rgba(0,0,0,0.35) | 0 10px 28px rgba(15,23,42,0.12), 0 1px 3px rgba(15,23,42,0.08) |
| Shadow: top bar and rail | 0 4px 14px rgba(0,0,0,0.22), 0 1px 2px rgba(0,0,0,0.30) | 0 4px 16px rgba(15,23,42,0.08), 0 1px 2px rgba(15,23,42,0.05) |
| Text on the map | no shadow, and never outlined text on the map | same |

## Buttons, dark
| Button | State | Fill | Text and icon | Outline | Shadow |
|---|---|---|---|---|---|
| Main button | normal | #38BDF8 | #081018 SemiBold | none | 0 1px 2px rgba(0,0,0,0.25) |
| Main button | pointed at | #5CC9FA | #081018 | none | 0 2px 8px rgba(56,189,248,0.25) |
| Main button | pressed | #0EA5E9 | #081018 | none | scale 0.98, no shadow |
| Main button | off | rgba(255,255,255,0.06) | #687482 | 1px rgba(255,255,255,0.05) | none |
| Second button | normal | rgba(255,255,255,0.04) | #F4F6F8 | 1px rgba(255,255,255,0.10) | none |
| Second button | pointed at | rgba(255,255,255,0.10) | #FFFFFF | 1px rgba(255,255,255,0.18) | none |
| Second button | pressed | rgba(255,255,255,0.15) | #FFFFFF | 1px rgba(255,255,255,0.22) | scale 0.98 |
| Second button | off | none | #687482 at 45% | 1px rgba(255,255,255,0.05) | none |
| Rail tool | normal | none | #C8D1DC | none | none |
| Rail tool | pointed at | rgba(255,255,255,0.08) | #F4F6F8 | none | none |
| Rail tool | active | rgba(56,189,248,0.16) | #38BDF8 | 1px rgba(56,189,248,0.35) | 2px left accent bar #38BDF8 |
| Rail tool | off | none | #525E6B at 40% | none | none |

## Buttons, light
| Button | State | Fill | Text and icon | Outline | Shadow |
|---|---|---|---|---|---|
| Main button | normal | #2563EB | #FFFFFF SemiBold | none | 0 1px 3px rgba(37,99,235,0.22) |
| Main button | pointed at | #1D4ED8 | #FFFFFF | none | 0 3px 10px rgba(37,99,235,0.26) |
| Main button | pressed | #1E40AF | #FFFFFF | none | scale 0.98, no shadow |
| Main button | off | rgba(15,23,42,0.06) | #85909D | 1px rgba(15,23,42,0.06) | none |
| Second button | normal | rgba(15,23,42,0.03) | #12161C | 1px rgba(15,23,42,0.10) | none |
| Second button | pointed at | rgba(15,23,42,0.07) | #12161C | 1px rgba(15,23,42,0.16) | none |
| Second button | pressed | rgba(15,23,42,0.12) | #12161C | 1px rgba(15,23,42,0.20) | scale 0.98 |
| Second button | off | none | #85909D at 50% | 1px rgba(15,23,42,0.05) | none |
| Rail tool | normal | none | #334155 | none | none |
| Rail tool | pointed at | rgba(15,23,42,0.06) | #12161C | none | none |
| Rail tool | active | #2563EB (or tint rgba(37,99,235,0.12)) | #FFFFFF (#2563EB on the tint) | none | 0 2px 6px rgba(37,99,235,0.20) |
| Rail tool | off | none | #94A3B8 at 45% | none | none |
