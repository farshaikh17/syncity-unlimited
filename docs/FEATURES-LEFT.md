# Features left

Checked on 2 January 2027 against `claude/final` (commit 1db1429). **Read in the code, not played.** "In the game" means the code is wired to the game, not that it was seen working.
Safar's order: features first until everything asked for is in; testing and speed last (Safar does both by hand). One owner per feature. Every builder proves its own feature with one small test before it joins `claude/final`.

In the game: 40. Made but not connected: 17. Half built: 9. Missing: 8.

## Missing

- Place of worship and the other civic buildings. **ChatGPT F1**
- Prison and toxic waste dump you can build. **ChatGPT F2**
- Station that also handles freight and upgrades into a grand station. **ChatGPT F3**
- One ferry terminal upgraded to harbour and cruise port. **ChatGPT F4**
- Volcano. **ChatGPT F13**
- Traffic view showing where the jammed drivers are going. **Antigravity C4**
- Indian version: monsoon, festivals, local trains, street markets. **Sakshi schedule, job 16**
- New soundtrack of about 12 calm tracks. **Safar (music), then ChatGPT**

## Made but not connected

The code exists and nothing in the game uses it (or it is still in Gemini's Drive folder).

- Park editor: drag out a park, add sports grounds and gazebos (sim/park_area.gd, park_layout.gd, park_recreation.gd). **Antigravity C1**
- Fire truck stuck in traffic means the building can burn (sim/fire_and_rescue.gd). **Antigravity C2**
- Street decorations that appear by themselves (sim/street_decor.gd, tree_rows.gd, signs_and_shops.gd). **Antigravity C3**
- Jam finder and a view of possible traffic improvements (sim/jam_finder.gd). **Antigravity C4**
- Garbage trucks with recycling and compost rules (sim/rubbish_trucks.gd). **Antigravity C5**
- Crime rises where there are no jobs; prison effect (sim/crime_model.gd). **Antigravity C6**
- Market days, parked cars, lit windows at night (sim/market_days.gd, parked_cars.gd, night_windows.gd). **Antigravity C7**
- Highway ramp pieces (sim/highway_ramp.gd). **Antigravity C8**
- Cars choose the lane for their turn (sim/lane_choice.gd). **Antigravity C9**
- Wealth moving between areas and demand by district (sim/wealth_move.gd, district_demand.gd). **Antigravity C10**
- Advisers' to-do list (sim/adviser_todo.gd). **ChatGPT F5**
- Building ageing and rebuilding (sim/building_life.gd). **ChatGPT F6**
- Players make their own policies (sim/policy_maker.gd). **ChatGPT F7**
- An explanation for every button and building (sim/screen_texts.gd). **ChatGPT job 5**
- Commuters between cities (Gemini code in Drive). **ChatGPT F8**
- Land tool strength, undo, coast and cliff tools (Gemini code in Drive). **ChatGPT F9**
- Map seed typed by the player; happiness and fire risk views; click explanations (Gemini code in Drive). **ChatGPT F10**

## Half built

- District styles: European, Chinese, Indian. **ChatGPT F11**
- Car-free streets (the rule exists, no street of its own). **ChatGPT F12**
- Demolition animation. **Antigravity C11**
- Heritage buildings with our own designs. **Sakshi schedule, job 6**
- Crowded stations slow people down. **Sakshi schedule, job 6**
- Region packs. **Sakshi schedule, job 6**
- Mega towers and giant projects. **Sakshi mega chat**
- More regions. **Sakshi regions chat**
- Sound: every action has one, traffic and birds by zoom. **Sakshi schedule, job 15**

## Menus and looks (after the features)

- **Proposed, not yet answered by Safar:** near-copies in the wheel (Coal Mine, Coal Mine 2, 3) become one button where the player picks the look. **ChatGPT V1**
- Larger pictures, descriptions for the 66 long-named tools, real pictures for the two sewage buildings. **ChatGPT V1**
- Mumbai map: Safar finds it disappointing. Redo once Safar says what is wrong. **Nobody yet**

## Not planned

Merging cities, online regions, selling the game, follow a resident, time-lapse, driving vehicles, unlimited money switch: Safar has not picked these. A tutorial: the plan says there is none.

## In the game

- Pause stops everything, three speeds
- Drag roads straight or curved, with price shown first
- Bridges and tunnels made while drawing
- Widen a road by dragging over it
- Highways drawn like roads
- Junction lights and stop signs
- Small roundabout
- Drivers reroute when a road is broken
- Homes, shops, industry in three densities
- Construction stage, scaffold and crane; growth into towers
- Neglected buildings run down and empty
- Click a building to see what stops it growing
- Bus stops with buses running by themselves
- Tram, train, metro and monorail on one network
- Ticket price for each kind of transport
- Power, water, sewage and garbage with shortage messages
- Fire, police, health and schools with coverage circles
- Upgrades and wings, side choice, see-through preview
- Fire engines, police and ambulances drive to calls
- Taxes by income group, monthly money page
- Loans, debt limit and bankruptcy warnings
- City policies and stamp duty
- Starting conditions and difficulty
- Region map with sample cities and buying land
- Starting highway and railway that cannot be removed
- Trade page; trade carried by trucks and trains
- Map views
- Day and night (in Settings)
- Disasters with chosen size, including lightning
- Weather, seasons and farm seasons
- Achievements; cheats block them
- Advisers can be silenced
- Minimap, city news line, mayor's rating
- Autosave, save and load, remembered settings
- Player-made 3D buildings (mods)
- AI player page
- Casino, wonders, scenarios and missions
- Photo mode
- Interface size setting and way back to the region map
- Four sample cities; Mumbai map (Safar finds it disappointing)
