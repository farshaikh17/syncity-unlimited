SYNCITY SCREEN SPECS — Premium UI Implementation Guide (Batch 1: Priority 12 Screens)
- Owner: Safar | Worker: Worker 2 (Orders #7 & #10) | Date: 02 Jan 2027 (Run 54)
- Folder: UI_PREMIUM_SCREENS (48 screen PNGs: Dark & Light × 1920×1080 & 1366×768)
- Overview Contact Sheets: Dark Mode Overview (Obsidian Glass) | Light Mode Overview (Alabaster Daylight)
- Authoritative Source: docs/UI-PREMIUM.md (wins where it differs from UI-PREMIUM.jpg) and real Godot scripts in farshaikh17/syncity-unlimited (claude/final/ui/*.gd). Zero invented features.

# 0. Shared Design Tokens (All Screens)

## Typography & Scaling
- Fonts: Dark Mode ("Obsidian Glass") = Inter (Regular 400, Medium 500, SemiBold 600); Light Mode ("Alabaster Daylight") = Plus Jakarta Sans (Regular 400, Medium 500, SemiBold 600).
- Number Rendering: Enable tabular numerals (tabular-nums / monospaced figures) on all funds, population, dates, percentages, and data table values.
- Type Scale (1920×1080 / 1366×768):
- Game title: 28px / 24px SemiBold (+0.06em dark, +0.04em light, uppercase)
- Panel/pop-up title: 20px / 18px SemiBold (line-height 1.25)
- Section & button label: 15px / 14px Medium (line-height 1.35)
- Body & top-bar numbers: 13px / 13px Regular (500 weight for top-bar numbers)
- Caption & cost tag: 11px / 11px Medium (line-height 1.3)

## Layout, Geometry & Geometry Primitives
- Layout & Spacing (1920×1080 / 1366×768):
- Outer viewport margin: 16px / 12px
- Panel padding: 20px / 16px
- Row gap: 12px / 10px
- Icon-to-label gap: 8px
- Top bar height: 44px / 40px
- Left tool rail width: 52px / 48px (12px gap to drawer)
- Build drawer width: 260px / 236px (1 clean column)
- Structural Rule: Never nest boxes inside boxes; separate groups exclusively with 1px hairline dividers.
- Corner Radii:
- Panels, pop-ups, drawers: 16px
- Top bar, rail, toasts: 12px
- Buttons, active tool indicators, inputs: 8px
- Demand bars, status badges: 4px
- Icons: 1.5px stroke, single-colour geometric line icons housed within a 20×20px box (17–19px glyph).

## Theme Palettes

| Property | Dark Mode ("Obsidian Glass") | Light Mode ("Alabaster Daylight") |
|---|---|---|
| Panel Surface | #0F141A at 82% alpha (blur: 20px) | #F7F6F2 at 88% alpha (blur: 24px) |
| Pop-up Surface | #121820 at 86% alpha (blur: 24px) | #FAF9F5 at 92% alpha (blur: 24px) |
| Outline | 1px rgba(255, 255, 255, 0.10) | 1px rgba(15, 23, 42, 0.08) |
| Divider | 1px rgba(255, 255, 255, 0.07) | 1px rgba(15, 23, 42, 0.06) |
| Main Text | #F4F6F8 | #12161C |
| Secondary Text | #9EA9B5 | #525C68 |
| Muted / Off | #687482 | #85909D |
| Accent | #38BDF8 | #2563EB |
| Income | #34D399 | #059669 |
| Danger | #F87171 | #DC2626 |
| Warning Dot | 8px #D97706 | 8px #D97706 |
| Panel Shadow | 0 8px 24px rgba(0,0,0,0.28), 0 1px 2px rgba(0,0,0,0.35) | 0 10px 28px rgba(15,23,42,0.12), 0 1px 3px rgba(15,23,42,0.08) |
| Rail / Bar Shadow | 0 4px 14px rgba(0,0,0,0.22), 0 1px 2px rgba(0,0,0,0.30) | 0 4px 16px rgba(15,23,42,0.08), 0 1px 2px rgba(15,23,42,0.05) |

## Button Interaction States
- Primary (Main):
- Dark Mode: Normal #38BDF8 text #081018 SemiBold; Hover #5CC9FA; Pressed #0EA5E9 (scale 0.98); Disabled rgba(255,255,255,0.06) text #687482.
- Light Mode: Normal #2563EB text #FFFFFF SemiBold; Hover #1D4ED8; Pressed #1E40AF (scale 0.98); Disabled rgba(15,23,42,0.06) text #85909D.
- Secondary:
- Dark Mode: Normal rgba(255,255,255,0.04) text #F4F6F8 border 1px rgba(255,255,255,0.10); Hover rgba(255,255,255,0.10); Pressed rgba(255,255,255,0.15); Disabled text #687482 at 45% opacity.
- Light Mode: Normal rgba(15,23,42,0.03) text #12161C border 1px rgba(15,23,42,0.10); Hover rgba(15,23,42,0.07); Pressed rgba(15,23,42,0.12); Disabled text #85909D at 50% opacity.
- Rail Icon Button:
- Dark Mode: Normal #C8D1DC; Hover rgba(255,255,255,0.08) #F4F6F8; Active rgba(56,189,248,0.16) #38BDF8 border 1px rgba(56,189,248,0.35) with 2px left indicator bar in #38BDF8.
- Light Mode: Normal #334155; Hover rgba(15,23,42,0.06) #12161C; Active rgba(37,99,235,0.12) #2563EB border 1px rgba(37,99,235,0.30).

## Global Long-Text & Overflow Policy
- Pills & Action Buttons: Never wrap top-bar pills or single-line action buttons (clip_text = true, text_overrun_behavior = TRIM_ELLIPSIS with full hover tooltip).
- Multi-Line Body: Descriptions wrap cleanly inside fixed-width containers (autowrap_mode = WORD_SMART) and scroll vertically via ScrollContainer when dynamic panel height exceeds viewport_h - 140px.

# Screen 1 — Playing HUD & Build Menus (top_bar.gd, toolbar.gd, zone_options.gd)
- Files: 01_playing_hud_build_menus_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry:
- Top Bar: 3 floating 12px-radius pills anchored top-left, top-center, and top-right at y = 16px (12px at 1366), height = 44px (40px at 1366), outer x margin 16px (12px).
- Left pill: Region button (opens Region map) | 1px vertical divider (18px tall) | City Name (15px / 14px SemiBold).
- Center pill: Funds + Monthly Net (+$X/mo in income green) | divider | Population + Approval % | divider | Date (Mar 2027) + Speed segmented group (Pause, 1x, 2x, 3x) | divider | Needs & Demand ▾ button with 3 4px-wide R/C/I vertical bars | divider | Weather icon + condition (hidden on 1366 if pill width exceeds 760px).
- Right pill: City Hall, Graphs, World, Menu, Settings (gear icon only).
- Left Build Rail: Floating 12px-radius vertical pill at x = 16px (12px), y = 72px (64px), width = 52px (48px), 6px inner padding, 4px (2px) icon gap. Real categories in strict order: Select (1), Roads (2), Homes (3), Shops (4), Industry (5), Remove Zone, separator, Power (6), Water (7), Sewage, Mines & Wells, separator, Services (8), Schools (9), Parks (0), Rewards, Special, Future, Transit (T), Traffic (J), Waterfront (W), Bulldoze. On 1366×768, rail scrolls smoothly without scrollbar clutter if items exceed viewport_h - 80px.
- Build Drawer: Floating 16px-radius panel at x = 80px (72px), y = 72px (64px), width = 260px (236px), padding = 20px (16px). Single clean column: Header (Title + shortcut caption + Close ×), 1px divider, selectable build/zone item rows (height = 48–54px, 8px radius, 8×26px colour swatch + title + tabular cost/tile), divider, contextual option (zone_options.gd: Large zones get their own small streets toggle), divider, 1–2 line placement hint.
- Bottom Floating Chips: Adviser status chip centered at bottom = 16px (12px), height = 40px (8px amber dot + N new tips from your advisers + Review button); Map view selector pill bottom-right (Map view: Normal ▾).
- Button Actions: Each rail icon activates that tool category and opens/swaps its build drawer; clicking active category closes drawer. Top-bar buttons open respective modals (City Hall, Graphs, World, Menu, Settings). Speed buttons set sim speed 0/1/2/3.
- Long-Text Behavior: City name truncates with ellipsis at max_width = 180px (130px at 1366). Build item names truncate at 1 line with full tooltip; helper notes wrap to 2 lines max.

# Screen 2 — Public Transport (transit_panel.gd)
- Files: 02_transport_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered frosted modal (16px radius) over dim scrim (rgba(6,10,15,0.48) dark / rgba(15,23,42,0.24) light). Width 1060px (940px at 1366), max-height 820px (640px).
- Header (68px / 58px): Title Public transport, tabular summary (N lines · X riders a day · last month $X fares, $Y costs), right net pill (Net +$4,350/mo) + Close ×.
- 2-Column Body:
- Left column (flex 1.25, padding 20px / 16px, right 1px divider): Contains Mode fares & journey preview (2×2 grid for Bus, Tram, Metro, Rail — each with mode name, tabular fare, slider, and live ridership / Estimating journeys… caption) + Active lines vertical list (line colour swatch, name, stops/riders/fare caption, vehicle stepper − / N vehicles / +).
- Right column (flex 0.85): Contains Stop editor (Stop N — (x, y) dropdown, 2×2 action buttons: Add stop, Move stop, Remove stop, Apply [primary]), divider, and Per-line fare override slider.
- Button Actions: Mode/line sliders recalculate journey estimates; −/+ steppers adjust assigned vehicles per line; Add/Move/Remove/Apply enter map stop-editing modes or commit route edits.
- Long-Text Behavior: Line names truncate with ellipsis before the vehicle stepper; active lines list scrolls vertically inside ScrollContainer when >4 lines exist.

# Screen 3 — Road & Lane Panels (road_options.gd, road_actions.gd, lane_panel.gd, bridge_choice.gd)
- Files: 03_road_and_lane_panels_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Non-modal floating HUD panels (16px radius) positioned below top bar (y = 72px / 64px) so the 3D road network remains visible:
- Road Options (road_options.gd): Anchored right of left rail (x = 80px / 72px, width = 276px / 252px). Contains 2×2 SHAPE (Straight, Curve, Diagonal, Bend), 3-col SIZE (4 lanes, 6 lanes, 8 lanes), 2×2 LEVEL (Auto, Ground, Bridge, Tunnel), and BRIDGE STYLE dropdown (bridge_choice.gd).
- Road Upgrades (road_actions.gd): Floating contextual card (width = 320px / 286px) when a road segment is selected. Contains STREET NAME text input, MIDDLE OF ROAD wrap-pills (Park strip, Trees, Cycle path, Middle walkway, Parking), and ROADSIDE & TRANSIT wrap-pills (Footpath, Benches and flowers, Tram or metro).
- Turning Lanes (lane_panel.gd): Anchored top-right (right = 16px / 12px, width = 380px / 340px). Header (Turning lanes + intersection name & control summary Traffic lights (Automatic)), 2×2 grid of arms (NORTH, EAST, SOUTH, WEST) with 40×40px (48×48px max) lane-direction arrow toggles (Left, Straight, Right), footer showing active control mode + primary Best for traffic reset button.
- Button Actions: Toggling shape/size/level/bridge updates road placement tool immediately; road upgrade pills toggle street cross-section features; lane buttons cycle/toggle permitted turn movements; Best for traffic restores optimal auto-assignment.
- Long-Text Behavior: Street name input scrolls horizontally; road upgrade pills wrap cleanly onto multiple lines via HFlowContainer.

# Screen 4 — Map Views & Minimap (info_view_bar.gd, city_map.gd)
- Files: 04_map_views_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry:
- Map Views Drawer (info_view_bar.gd): Anchored top-right (right = 16px / 12px, y = 72px / 64px, width = 380px / 340px, 16px radius). Header (Map views + 19 city data overlays + Close ×), 2-column grid of all 19 real views (Normal, Zones, Power, Water, Homes, Land Value, Pollution, Noise, Traffic, Walking, Crime, Police, Fire, Health, Schools, Parking, Garbage, Sewage, Water Pollution), 1px divider, active view title + 2-line description + 8px-tall gradient legend bar (Free → Gridlock or view-specific swatch key).
- City Map (city_map.gd): Floating 16px-radius card anchored bottom-left beside rail (left = 80px / 72px, bottom = 16px / 12px, width = 212px, padding = 12px). Contains 186×148px (180×160px canvas) interactive minimap with active camera viewport rectangle + centered 11px caption Click or drag the map to move the camera.
- Button Actions: Selecting any view switches the 3D shader/overlay and legend immediately; clicking Normal or × restores normal rendering; dragging inside minimap pans main camera.
- Long-Text Behavior: View labels (Water Pollution, Land Value) fit cleanly in 2-col buttons (min_width = 148px at 1366) with TRIM_ELLIPSIS safeguard; description wraps up to 3 lines.

# Screen 5 — City Hall (budget_panel.gd)
- Files: 05_city_hall_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered frosted modal (1120px / 960px wide).
- Left Sidebar (216px / 186px): 6 real section rows (Money, Services, Policies, Neighbours, Homes and land, Projects and goals) with compact right-aligned status captions (+$3.4k, 10 depts, 4 active).
- Right Content Area: Top sub-tab pill bar (e.g., Money, Departments, Loans; full 13 tabs across the 6 sections: Money, Departments, Loans, Policies, Neighbours, Specialities, Sights, Land, Homes, Projects, Goals, Areas, Events).
- Money view shows 3-column KPI strip (Last month net with 12-mo forecast, Came in, Went out), 3-column Tax rates by zone & wealth tier (Homes, Shops, Industry × 3 sliders each), and bottom summary strip (Stamp duty: 3.0% · Active policies: 4) with quick buttons (Open Departments, Manage Policies).
- Departments lists all 10 real departments (Roads, Power, Water, Police, Fire brigade, Health, Schools, Parks, Garbage collection, Public transport).
- Button Actions: Sidebar switches major section; sub-tabs switch page; tax sliders update city tax rates live; Open Departments / Manage Policies jump directly to those sub-tabs.
- Long-Text Behavior: Sidebar labels stay 1-line with ellipsis; content area scrolls vertically on Departments and Policies lists.

# Screen 6 — Settings (main_menu.gd, option_rows.gd, theme_panel.gd)
- Files: 06_settings_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered frosted modal (1020px / 920px wide). Header has ← Back button, Settings title, live status caption (All changes saved / Applying…), and Close ×.
- Left Sidebar (216px / 186px): 5 real tabs (Display, Interface, Audio, Controls, Gameplay).
- Right Content Area:
- Interface tab shows 2-card theme selector (Obsidian Glass (Dark) vs Alabaster Daylight (Light) with Active badge), hairline-separated setting rows (UI scale, Time of day [Day and night, Always morning, Always noon, Always sunset, Always night], Reduce motion toggle).
- Gameplay rules checkboxes (option_rows.gd: all 12 real rules including Beginner mode, Computer towns next door, Coal/oil/ore can run out, Large zones get their own small streets, People can lose their homes, Road wear and accidents, Parking, Slums can appear, Weather changes, Buildings can catch fire, Smoke from chimneys, State can ask you to resign over debt).
- Button Actions: Theme card click swaps dark/light theme live; dropdowns/toggles/checkboxes apply immediately and display Applying… briefly before All changes saved; Back returns to pause/main menu.
- Long-Text Behavior: Setting row descriptions wrap beneath the label while right-side controls remain fixed-width (150–180px) and right-aligned.

# Screen 7 — New City (main_menu.gd _build_new_page)
- Files: 07_new_city_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Full-viewport centered modal (1180px / 1040px wide, 16px top margin). Header has ← Back, New city title + subtitle, and secondary Play a ready-built sample city button.
- Left Form (flex 1.1, right divider): 2-column paired inputs (Start profile + City name, Starting treasury + Climate), 2×2 LAND MODE toggle buttons (Land in the region, Random land on its own, Shape my own land first, Mumbai (real map)), 2-column Region plot + Map size dropdowns, collapsible More options: city look and rules accordion bar, and bottom-right action row (Cancel + primary Start Building).
- Right Preview (flex 0.9): Terrain preview title, 12px-radius topographic map preview (height = 320px / 260px), and colour-coded legend row (Water, Forest, Hills, Fertile, Ore / Coal).
- Button Actions: Changing Land Mode or Region Plot regenerates the terrain preview; More options expands city rules; Start Building launches loading screen (Screen 12); Play a ready-built sample city opens sample city picker.
- Long-Text Behavior: City name input allows up to 32 chars with horizontal scroll; dropdowns trim long plot names with ellipsis.

# Screen 8 — City Trends / Graphs (graph_panel.gd, sim/city_history.gd)
- Files: 08_graphs_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered frosted modal (1120px / 960px wide). Header has graph icon + City trends title, right-aligned range segmented buttons (1 year, 10 years, 100 years), vertical divider, Timeline toggle, and Close ×.
- Left Stat List (264px / 236px scrollable): Grouped under People (7 stats), Work (6 stats), Money (4 stats), City (10 stats). Each row shows stat name, right-aligned tabular current value, and 44×20px inline sparkline.
- Right Main Chart: Selected stat heading + summary caption (Current, period delta, peak date) + growth badge, above a clean vector line-and-area chart (height = 360px / 280px) with 5 horizontal gridlines, Y-axis labels, X-axis years, and active point marker.
- Button Actions: Clicking any stat row swaps the main chart series; range buttons rescale X-axis history; Timeline overlays major city milestone markers.
- Long-Text Behavior: Stat names clip with ellipsis before the value+sparkline group (min_gap = 8px); left sidebar scrolls vertically via ScrollContainer.

# Screen 9 — Advisers (advisor_panel.gd, sim/advisors.gd)
- Files: 09_advisers_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered frosted modal (1120px / 960px wide). Header shows Your advisers + summary (N new tips · M items on your to-do list) + Close ×.
- Left Feed (flex 1.2, right divider): 3 tabs (New tips (N), To-do list (N), Your advisers), stacked tip cards with adviser name & department, severity badge (Urgent red, Needs attention amber, Something to know blue, All is well green), concise advice text, and action buttons (Open [Tool], Add to to-do, Dismiss). Footer includes muted Silence new tips permanently button (triggers confirmation dialog).
- Right Cabinet Roster (flex 0.8): City Cabinet (7 advisers) listing all 7 real advisers with live mood badge:
- Marta Okafor (Finance)
- Chief Daniel Reyes (Safety)
- Dr. Priya Raman (Health and Education)
- Tomas Lindqvist (Transport)
- Hana Watanabe (Utilities)
- Ibrahim Haddad (Environment)
- Elena Rossi (City Planning)
- Button Actions: Primary tip button jumps camera or opens relevant build drawer; Add to to-do moves tip to To-do tab; clicking a cabinet adviser filters to their domain.
- Long-Text Behavior: Tip bodies wrap cleanly without clipping; feed scrolls vertically when >3 tips are active.

# Screen 10 — Guide (guide_panel.gd)
- Files: 10_guide_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Non-modal floating frosted card (16px radius) anchored bottom-left clear of the build rail (left = 84px / 76px, bottom = 30px / 26px, width = 420px / 380px, padding = 20px / 16px).
- Structure: Top row (Guide · Step N of 12 + X complete badge), 4px-tall progress bar, step title (20px / 18px SemiBold), 2–3 line instruction body (13px secondary text), 1px divider, compact step checklist (completed items checked + strikethrough), and action bar (primary jump-to-tool CTA e.g. Open Water tools + secondary Skip + ghost Hide guide).
- Button Actions: Primary CTA opens the required build drawer and highlights the target tool; Skip advances to next step; Hide guide minimizes to a small HUD pill.
- Long-Text Behavior: Title and body wrap vertically; card grows upward from its bottom anchor (max_height = 360px before internal scroll).

# Screen 11 — World · Trade (world_panel.gd)
- Files: 11_trade_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered frosted modal (1120px / 960px wide). Header shows truck icon + World · Trade + subtitle + Close ×.
- Left Sidebar (216px / 186px): All 12 real World tabs (Land, Districts, Look, Sky, Disasters, Resources, Trade [active], Research, Scenarios, Region, Trophies, Mods).
- Right Content Area:
- Exports and imports section header + primary Manage resource sales button, followed by a clean 5-column tabular table (Commodity, Direction [Sales green / Fuel purchase amber], Monthly volume, Market rate, Net value).
- Bottom 2-column split: Neighbour contracts card (active deals with units & monthly value + Manage button) and Freight connections card (Road exits, Truck trips / day, Road freight delay index % with busiest bottleneck road name).
- Button Actions: Manage resource sales opens commodity export/import toggle dialog; Manage opens neighbour contract editor; sidebar tabs switch between all 12 World panels.
- Long-Text Behavior: Commodity and neighbour names truncate with ellipsis if >22 chars; table scrolls vertically if >6 commodities are active.

# Screen 12 — Loading Screen (loading_overlay.gd, layer 30)
- Files: 12_loading_screen_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Full-screen overlay (CanvasLayer.layer = 30) with blurred atmospheric scrim (rgba(8,12,18,0.72) dark / rgba(235,238,242,0.62) light) and a centered frosted card (width = 440px / 380px, padding = 36px / 28px, 16px radius).
- Card Contents (centered stack, 16px gap): 52×52px (14px radius) accent-tinted badge housing the 30px Hall Emblem geometric icon, uppercase 11px tracking +0.12em SYNCITY UNLIMITED label, step heading (20px / 18px SemiBold, e.g., Building road network and intersections…), 6px-tall determinate progress bar (CITY_STEPS = 14), and split tabular caption (City Name · Terrain on left, X of 14 steps complete on right).
- Button Actions: Non-interactive overlay; blocks underlying input until step 14 completes and fades out cleanly over 180ms (0ms if Reduce motion is enabled).
- Long-Text Behavior: Step heading wraps cleanly up to 2 centered lines; city/terrain caption truncates left side with ellipsis while keeping X of 14 steps complete always fully visible on the right.

# Batch 2 — Remaining Gameplay, Inspector, Alert & Tool Screens (Screens 13–24)
- Overview Contact Sheets: in Drive folder UI_PREMIUM_SCREENS: Batch 2 Dark Overview | Batch 2 Light Overview
- Tokens & Source: All 12 screens below use the exact shared Obsidian Glass (Dark / Inter) and Alabaster Daylight (Light / Plus Jakarta Sans) tokens defined at the top of this document, tested at 1920×1080 and 1366×768, grounded strictly in existing scripts in farshaikh17/syncity-unlimited (claude/final/ui/*.gd).

## Screen 13 — Building Pop-up — Homes & Farms (building_info_panel.gd)
- Files: 13_building_popup_zoned_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Floating inspector card anchored right/contextually (width = 380px at 1920×1080, 340px at 1366×768; 20px border radius; 20px padding; surface glass background + 1px hairline border). Dual-variant spec covers zoned residential (e.g., Oakview Apartments) and zoned farms (e.g., Greenfield Mixed Farm).
- Content & Exact Text: Header with building title, zone pill (Residential · Medium / Existing mixed farm), close button; 2×2 KPI strip (Residents/Workers, Happiness %, Land value, Tax paid/mo); status pill (Everything needed is here); pros/cons sections (What people like here, What people dislike here); action hint box (What you can do:); farm-specific seasonal banner (Season: Spring. Farms use the shared crop market.).
- States: Normal (green status), warning (missing power/water/road), farm seasonal readout.

## Screen 14 — Building Pop-up — Utilities & Civic (building_info_panel.gd)
- Files: 14_building_popup_civic_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Same 380px (340px at 1366×768) floating inspector card shell for consistency with Screen 13. Covers utility plants (e.g., Gas Power Station) and civic/service buildings (e.g., Eastside Primary School).
- Content & Exact Text: Utility variant shows MW output, load % progress bar, monthly upkeep, fuel reserve, staff count, pollution level, and danger-accent Demolish button. Civic variant shows enrolled students/capacity bar, coverage %, monthly upkeep, department funding %, homes reached, nearest transport stop, and What you can do: guidance block.
- States: Optimal load, high load (>85% amber), overloaded (>100% red), demolish confirmation hover.

## Screen 15 — Resident & Vehicle Inspector (person_panel.gd, vehicle_panel.gd)
- Files: 15_resident_vehicle_inspector_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Compact floating 340px (310px at 1366×768) tracking card anchored right of viewport with live camera-follow toggle.
- Content & Exact Text: Resident (person_panel.gd): Name (e.g., Meera Sharma), subtitle (Someone on foot / commuter status), trip timeline (Home → Destination, commute time), helper line Watch the resident travel between home, work and shops., primary toggle Follow resident / Stop following, secondary Go to home. Vehicle (vehicle_panel.gd): Label (e.g., Aarav's Commuter Car), driver name, origin → destination, route delay badge, Follow vehicle, Inspect road.
- States: Following active (primary blue pill Stop following), idle (Follow resident), traffic delay amber pill.

## Screen 16 — Notices, Warnings & News Ticker (notices.gd, cash_warning.gd, news_ticker.gd)
- Files: 16_notices_warnings_ticker_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Non-blocking overlay trio — top-center warning banner (cash_warning.gd, max-width 560px, 56px below top bar), top-right stacked toast column (notices.gd, 320px width, 10px gap, max 3 visible), bottom ticker strip (news_ticker.gd, 36px height above bottom dock).
- Content & Exact Text: Cash warning: Money may run out in 3 months + Open City Hall button. Notices toasts: Fire! with Go to location & Dismiss; Goal reached with Prize +$15,000; Photo saved. News ticker: News badge, live scrolling/cycling city headline, right-side Warnings (2) pill.
- 1366×768 Adaptation: Toast width tightens to 290px; ticker truncates with ellipsis before Warnings (N) pill.

## Screen 17 — Consequence Card & Debt Warning (consequence_card.gd, resign_panel.gd)
- Files: 17_consequence_and_debt_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Centered modal dialogs over 45% scrim — placement consequence card (460px width) and state debt warning modal (520px width).
- Content & Exact Text: Consequence card (consequence_card.gd): Confirm placement, building name (Central Hospital), Cost $24,000, 6 structured impact rows (Power, Water, Jobs, Homes reached, Land value, Happiness) with +/- semantic delta pills, footer buttons Cancel and primary Build Central Hospital. Debt warning (resign_panel.gd): Last warning from the state, headline The city is in debt, explanatory subtext Go back to before the debt — Opens the copy that was saved when the first letter came., danger button Resign and leave and primary recovery button Go back to before the debt.

## Screen 18 — Save & Load City (main_menu.gd)
- Files: 18_save_load_city_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Centered modal window (760px width at 1920×1080, 680px at 1366×768; max-height 80% viewport with scrollable city list).
- Content & Exact Text: Top save bar with text input + Save as new / Save current city actions; tabular saved cities list showing City Name, Latest accent pill, Population, Treasury, Saved timestamp, and inline row actions (Load, Overwrite, Delete); inline non-modal confirmation bar Delete saved city? with Cancel and red Confirm delete.

## Screen 19 — Music Player (music_page.gd)
- Files: 19_music_player_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Centered compact modal (560px width at 1920×1080, 520px at 1366×768).
- Content & Exact Text: Now playing glass card with track title, mood tag, Play music switch/toggle, and Next track button; What should play? section with Everything toggle + Only: mood checkboxes; custom folder footer card with Open my music folder button and exact helper text Put MP3, OGG or WAV files there, then open this page again.

## Screen 20 — Photo Mode (ui_hider.gd)
- Files: 20_photo_mode_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Unobstructed full-bleed viewport with minimal floating bottom-center glass pill (height = 44px, 24px from bottom) and transient top-right confirmation chip.
- Content & Exact Text: Bottom pill displays Clean picture mode, muted hint UI hidden · Press H to restore, Save photo (F12) button, and Show UI button. Top-right toast chip shows Photo saved. All HUD bars, docks, and news tickers are hidden.

## Screen 21 — Needs & Demand Breakdown (demand_panel.gd)
- Files: 21_needs_and_demand_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Anchored popover card above the bottom HUD RCI meter (440px width at 1920×1080, 400px at 1366×768).
- Content & Exact Text: Header What the city wants; 7 horizontal zero-centered demand bars with exact labels (Homes, Shops, Offices, Farming, Heavy industry, Manufacturing, High-tech) using semantic zone colors; expandable detail drawer showing Open Jobs, Avg Tax %, and Housing Cap KPIs; footer toggle Hide detailed jobs, taxes and limits and link button Open City Hall Taxes.

## Screen 22 — Region Map & Neighbours (region_screen.gd)
- Files: 22_region_map_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Full-screen strategic region view with top 56px glass header bar, interactive plot grid canvas (left/center) showing gold highways and white railways, and docked 340px (310px at 1366×768) right-hand inspector panel.
- Content & Exact Text: Top bar: Back to New Haven button, title Region map · River Delta, toggle Highlight highways and railways, legend Gold: highway · White: railway. Right panel: selected plot card (New Haven (Plot A1) with population, treasury, connections), Computer towns list with neighbour stats and trade status, primary CTA Go to this city.

## Screen 23 — Utilities Drawer, Plan & Undo Bar (toolbar.gd, plan_bar.gd, undo_bar.gd)
- Files: 23_utilities_plan_undo_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Coordinated build-mode HUD trio — bottom-left/center category build drawer (Power, 560px width above dock), top-right compact Undo / Redo glass pill (below top bar), and bottom-center floating plan_bar.gd confirmation strip (above dock when planning multi-tile placements).
- Content & Exact Text: Power drawer cards (Wind Turbine, Solar Array, Gas Power Station, Power Line) with upfront cost, MW output, upkeep, and capacity summary footer; Undo / Redo pill with shortcut badges (Ctrl+Z / Ctrl+Y); Plan bar buttons: See the effect, Remove last, Discard, and primary Build ($14,800).

## Screen 24 — Rail, Trees & Median Reshape (rail_options.gd, tree_options.gd, reshape_options.gd)
- Files: 24_rail_trees_reshape_{dark|light}_{1920x1080|1366x768}.png
- Layout & Sizing: Compact contextual floating option popovers (260px–320px width) anchored directly above the active tool icon in the bottom dock; never overlap simultaneously in live gameplay (shown side-by-side in spec sheet for programmer reference).
- Content & Exact Text:
- Rail (rail_options.gd): Header Track with 3 segmented/radio options: On the ground, Raised, Underground.
- Trees (tree_options.gd): Header Plant trees with 3 brush modes: Single tree, Row, Small forest.
- Road Median (reshape_options.gd): Header In the middle with 3 choices: Lanes back (subtitle Gives the middle back to cars. Free), Trees & park strip, Protected cycle path.

# Order #10 Follow-on Assets — Hover Tooltips & Region / Loading Art

## Hover Tooltips (SCREEN_TEXTS.json)
- Files: Saved in both Results 2 / SCREEN_TEXTS.json and UI_PREMIUM_SCREENS / SCREEN_TEXTS.json.
- Scope & Coverage: 263 short, plain-English hover tooltips grounded 100% in farshaikh17/syncity-unlimited (claude/final): 87 UI buttons across 6 control groups (top_bar, toolbar_dock, road_and_lane_tools, zone_rail_tree_options, plan_and_undo_bars, city_hall_and_panels), 19 map views (info_view_bar.gd), 7 roads (roads.json), 9 transit modes (transit.json), 27 utilities (utilities.json), 67 services/parks/landmarks (services.json), and 47 zoned buildings (buildings.json).
- Tooltip UI Behaviour: Appear after 350ms hover delay in a single-line or max-2-line Obsidian Glass / Alabaster Daylight floating pill (max-width = 280px, 12px Inter / Plus Jakarta Sans, 8px radius, 1px hairline border).

## Region Sample City Pictures & Loading Screen Hero Art
- Files & Specs: 1344×756 16:9 PNGs in UI_PREMIUM_SCREENS:
- Contact sheet: Region Cities & Loading Screen Art Sheet
- Small Town (Alder Vale): sample_city_small_town
- Farming Town: sample_city_farming_town
- Industrial City: sample_city_industrial_city
- Big City: sample_city_big_city
- Loading Screen Hero Art: loading_screen_hero — full-bleed background for loading_overlay.gd behind the centered glass progress card (with subtle 20% dark / 12% light scrim for legibility).

# Batch 3 — Remaining Build Menu Drawers, City Hall Sub-Tabs, Controls & Mini-Map/Traffic (Screens 25–34)
- Overview Contact Sheets: in Drive folder UI_PREMIUM_SCREENS: Batch 3 Dark Overview | Batch 3 Light Overview
- Tokens & Source: All 10 screens below use exact Obsidian Glass (Dark / Inter) and Alabaster Daylight (Light / Plus Jakarta Sans) tokens at 1920×1080 and 1366×768, grounded strictly in farshaikh17/syncity-unlimited (claude/final/ui/*.gd & data/*.json), completing every remaining build drawer in toolbar.gd:

## Screen 25 — Water & Sewage Build Drawers (toolbar.gd, utilities.json, services.json)
- Files: 25_water_sewage_drawers_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 380px (340px at 1366×768) vertical build drawer anchored right of left rail. Water drawer shows supply badge (Supply 1,640 / 1,210) + Water Tower, Water Pump, Water Works, Deep Wells, Water Treatment Plant, Water Pipe. Sewage & Waste drawer shows treatment % badge + Sewage Outlet, Sewage Treatment Plant, Landfill, Recycling Centre, Zero Waste Tower.

## Screen 26 — Resources & Mines Build Drawer (toolbar.gd, utilities.json)
- Files: 26_mines_resources_drawer_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 410px (360px at 1366×768) drawer split into Extractors (Farm Estate, Coal Mine, Ore Mine, Oil Well) and Processing Plants (Steel Mill, Plastics Plant, Fuel Refinery, Electronics Factory) with cost, monthly upkeep, and output/mo metadata.

## Screen 27 — Education & Schools Build Drawer (toolbar.gd, services.json)
- Files: 27_schools_education_drawer_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 410px (360px at 1366×768) drawer with literacy badge + Elementary School, Library, High School, College, University, Learning Spire (seat count, tile reach, cost, upkeep).

## Screen 28 — Parks, Paths & Recreation Build Drawer (toolbar.gd, services.json)
- Files: 28_parks_paths_drawer_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 410px (360px at 1366×768) drawer with land-value boost pill + Wide Footpath, Cycle Path, City Park, Plaza, Sports Field, Large Park, Holo Plaza.

## Screen 29 — Civic, Rewards & Trade Hubs Build Drawer (toolbar.gd, services.json)
- Files: 29_civic_rewards_trade_drawer_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 410px (360px at 1366×768) scrollable drawer (All unlocked subtitle per game rules) showing Farmers' Market, Visitor Centre, Parking Garage, City Hall, Hotel, Trade Depot, Freight Rail Station, Seaport, Airport.

## Screen 30 — Landmarks & Monuments Build Drawer (toolbar.gd, services.json)
- Files: 30_landmarks_special_drawer_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 410px (360px at 1366×768) scrollable drawer (Tourism + Prestige badge) showing Clock Tower, Museum, Opera House, Stadium, Iron Spire, Observation Tower, Hanging Gardens, Skyspire Tower.

## Screen 31 — City Hall — Ordinances (budget_panel.gd, policies.json)
- Files: 31_city_hall_ordinances_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered 860px (760px at 1366×768) modal with City Hall tab bar (Budget, Taxes, Ordinances (3 active), Loans, City Options), scrollable policy list showing real policies (Neighbourhood Watch, Free Smoke Alarms, Clean Air Rules, Home Recycling, Speed Cameras, Night Curfew) with non-wrapping monthly cost/revenue, Active/Off pill, and clear single-line effect description. Usable before unpausing a new city.

## Screen 32 — City Hall — Loans & City Options (budget_panel.gd)
- Files: 32_city_hall_loans_options_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Two-column 860px (760px at 1366×768) modal pairing City Bonds & Loans ($25,000 Municipal Bond, $50,000 Infrastructure Loan, active bond with Repay early) with City Options toggles (Parking Requirements, Fires & Random Disasters, Open New Cities Paused).

## Screen 33 — Controls & Keyboard Shortcuts (main_menu.gd)
- Files: 33_controls_shortcuts_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered 860px (760px at 1366×768) two-column rebindable shortcut sheet (Camera & Simulation + Build Tools & Editing) with Back to Settings, Reset defaults, and Save shortcuts.

## Screen 34 — City Mini-Map & Traffic Panel (city_map.gd, traffic_panel.gd)
- Files: 34_minimap_traffic_panel_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Floating left-side Traffic panel (390px / 340px at 1366×768) with flow % badge, Show the fullest main road, Time the traffic lights together, and Worst junctions rows (Show, Lights $800, Widen $1,800), paired with bottom-right Map widget (340px / 300px) featuring Day/Night/Auto time buttons, interactive viewport rectangle, and hint Click or drag the map to move the camera.

# Batch 4 — Sample Cities, Loading Hero Art & Companion UI Screens (Screens 35–44)
- Overview Contact Sheets: in Drive folder UI_PREMIUM_SCREENS: Batch 4 Dark Overview | Batch 4 Light Overview
- Tokens & Source: All 10 screens use exact Obsidian Glass (Dark / Inter) and Alabaster Daylight (Light / Plus Jakarta Sans) tokens at 1920×1080 and 1366×768, grounded strictly in farshaikh17/syncity-unlimited (claude/final/ui/*.gd):

## Screen 35 — Sample Cities Picker (main_menu.gd _build_samples_page)
- Files: 35_sample_cities_picker_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered 2×2 card modal (1120px / 940px at 1366×768) over loading_screen_hero.png, displaying the 4 region sample city cards (Small Town · Alder Vale, Farming Town · Golden Orchards, Industrial City · Iron Harbour, Big City · Riverfront Metro) using sample_city_*.png, difficulty badge, population/treasury line, short description, and Play sample city CTA.

## Screen 36 — Loading Screen — Final Hero Art (loading_overlay.gd)
- Files: 36_loading_screen_hero_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Full-bleed loading_screen_hero.png with subtle dark (28%) or light (14%) scrim and bottom-centered 600px (520px at 1366×768) floating glass progress card (Syncity Unlimited, Loading New Haven…, accent % readout, 8px rounded progress bar, status text, and gameplay tip).

## Screen 37 — Zone Density & Auto-Streets Drawer (toolbar.gd, zone_options.gd, sim/zone_streets.gd)
- Files: 37_zone_autostreets_drawer_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 410px (360px at 1366×768) build drawer anchored right of left rail featuring the top toggle row Auto-lay small streets inside zone (On/Off, per docs/NEXT-VERSION.md item #10) above Low/Medium/High-Density Homes and Clear Zone (Dezone) cards.

## Screen 38 — Architecture & City Style Picker (theme_panel.gd)
- Files: 38_architecture_theme_picker_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered 780px (700px at 1366×768) modal listing real regional style packs (Modern Global, European Heritage, Indian Urban & Mumbai, East Asian & Courtyard) with Selected/Use badges and Apply style button.

## Screen 39 — Bridge Choice Popover (bridge_choice.gd)
- Files: 39_bridge_choice_popover_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Centered contextual 640px (560px at 1366×768) dialog triggered when crossing water, offering Standard Concrete Bridge, Stone & Steel Arch Bridge, and Cable-Stayed Suspension Bridge with per-tile cost, span summary, Cancel, and Build Bridge ($2,520).

## Screen 40 — Road Drawing Modes & Quick Actions (road_options.gd, road_actions.gd)
- Files: 40_road_options_actions_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 380px (340px at 1366×768) drawer showing Snap On pill, segmented drawing buttons (Straight, Curved, Freehand, Grid), and quick road action cards (Upgrade Road, One-Way Toggle, Junction Signals, Edit Turning Lanes).

## Screen 41 — World Market & Specialisations (world_panel.gd, specialisations.json)
- Files: 41_trade_specialisations_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: Two-column 880px (780px at 1366×768) modal combining Regional Commodity Prices (Food, Coal, Metal Ore, Manufactured Goods, Electronics with non-wrapping price and +/- % trend badges) and City Specialisation Tracks (Promote ($600)).

## Screen 42 — Seven City Advisers Overview (advisor_panel.gd, sim_advisors.gd)
- Files: 42_seven_advisers_overview_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 900px (780px at 1366×768) scrollable modal listing all 7 real departments (Finance, Traffic, Utilities, Safety, Health, Education, Environment) with semantic status badges, one-line actionable summary, and Inspect jump buttons.

## Screen 43 — Installed Mods & Diagnostics (main_menu.gd)
- Files: 43_mods_and_diagnostics_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 820px (720px at 1366×768) settings support modal featuring the exact amber Crash Recovery Notice (last_crash.txt + Show the report), Installed Mods enable/disable list, Connection and setup status, and Open mods folder CTA.

## Screen 44 — Tooltips, Button States & Overflow Spec (dock_tip.gd, tool_hint.gd, SCREEN_TEXTS.json)
- Files: 44_tooltips_states_spec_{dark|light}_{1920x1080|1366x768}.png
- Layout & Geometry: 920px (800px at 1366×768) programmer component reference showing all button states (Default, Hover, Active/Primary, Disabled, Semantic Badges), 350ms hover tooltip pill format (max-width 280px, shortcut/cost right-aligned), and strict ellipsis/non-wrapping rules for all 263 strings in SCREEN_TEXTS.json.
