# 10. Services, firefighters, people, goods, taxis (V3-183, V3-136)

## In the game
- Fires: `game/fire_view.gd` draws flames, smoke, an engine, a crew and a water jet (`_engine_mesh`, `_firefighter_mesh`, `_water_mesh`), with rubbish bags. **All stand-ins.**
- Call-outs: `game/emergency_view.gd` drives fire engines, police cars and ambulances from their stations at 17 m/s and back (at most 12 patrols). Stand-in shapes in `_mesh(cat)`.
- People: `game/pedestrian_view.gd` and `VehicleModels.get_pedestrian_mesh`; walking runs in the shader, up to 3,000 figures, drawn to 190 m, limbs to 70 m.
- Buildings: `police_station`, `fire_station` (2x2), `police_hq`, `fire_hq`, `hospital` (3x3), `health_clinic`, schools, `library` (2x2), `college` (4x4), `hotel` (2x2), `grand_hotel` (3x3) (`landmark_builder.gd`, `civic_landmarks.gd`).

## Make
- Fire station with tall red doors, hose tower, yard with engines; police station with yard and cars; hospital with entrance canopy, ambulance bay, roof pad; each recognisable from 300 m without an icon.
- Engine with ladder, hoses, lockers, **flashing lights**; police car; ambulance. About 7.5, 4.5 and 5.5 m.
- Firefighters about 1.8 m: helmet, reflective bands, **holding a hose and moving**, two or three per engine; an arc of water with spray and steam; flames and smoke with depth; wet ground and a burnt shell after.
- People: 8 or more body and clothing types, adults and children, bags, umbrellas in rain, standing and sitting at stops and cafes. Under 300 triangles close, 60 far.
- Goods: delivery vans and lorries at loading bays, pallets, stock in yards and shop backs. Taxis and auto-rickshaws per theme.
## Note
These are pictures of what the rules decide. Change no rules. Screenshots need a burning building: add a capture setup that starts a fire in the capture world only.
