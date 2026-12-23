# Review: growth, money and neighbours (23 Dec 2026)

First tested on `b15bb50`. Taxes, the earthquake payout, trade between own cities and the cheat were run again on `966bbb9` with the same result. Tested by running the game's own simulation, not by hand with a mouse. "Read only" means seen in the code and not run.

## Works
- Growth: about 19,400 people after 10 years and 47,500 after 30 with a careful player.
- Block zoning: a 20 x 20 area beside one street fills with plots and small streets. Shift leaves the streets out.
- Power and water: a town without power empties in about 3 months and refills within 2 months once it is back.
- Services: police brought crime from 59 to 1. With fire stations 19 of 19 fires were put out, without them none.
- Saving: a loaded city plays on exactly the same, and a damaged save is refused cleanly.
- Region: the land matches exactly at the borders.

## Broken, most important first
1. **Taxes changed nothing:** the same population at 0 %, 9 % and 20 %. (V3-74)
2. **An unhappy city stayed full:** no services, rating near 20 of 100, full for 12 years with $585,000 saved. (V3-74)
3. **Debt had no consequence** outside scenarios (read only). (V3-71)
4. **Disasters made you rich:** an earthquake left a city about $450,000 richer. Roads, services and plants were never damaged. (V3-75)
5. **Trade between own cities was not real:** the same spare power sold to two cities, the seller got nothing, and bought power could be sold on. (V3-32)
6. **Unlimited power from nobody** through a road to the region's outer edge. (V3-32)
7. **The unlimited power and water cheats did nothing** without a plant and a water source. (V3-60)
8. **Sun and wind did not change** solar and wind plants (read only). (V3-62)

## Worth watching
- In a 30-year game, 100 to 190 buildings emptied at once in years 21, 24 and 26. The city recovered. Cause not known.
- A 30-year city had $4.8 million. #109 has since made big cities more expensive, not measured again over 30 years.
