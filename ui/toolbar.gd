class_name BottomToolbar
extends CanvasLayer
## The side rail and drawer share the existing tool catalogue and placement actions.
## The rail can be mirrored without recreating cards or resetting the active tool.

const CATEGORIES: Array[Dictionary] = [
	{"id": "select", "label": "Select", "tip": "Click buildings to see how they are doing (1)", "color": UiTheme.LIGHT_INK},
	{"id": "roads", "label": "Roads", "tip": "Roads also carry power and water (2)", "color": UiTheme.LIGHT_INK},
	{"id": "homes", "label": "Homes", "tip": "Zones where people live (3)", "color": UiTheme.LIGHT_HOME},
	{"id": "shops", "label": "Shops", "tip": "Zones for shops and offices (4)", "color": UiTheme.LIGHT_SHOP},
	{"id": "industry", "label": "Industry", "tip": "Zones for factories. Keep them away from homes (5)", "color": UiTheme.LIGHT_IND},
	{"id": "power", "label": "Power", "tip": "Power plants (6)", "color": UiTheme.LIGHT_INK},
	{"id": "water", "label": "Water", "tip": "Water towers and pumps (7)", "color": UiTheme.LIGHT_INK},
	{"id": "mines", "label": "Mines & Wells", "tip": "Coal, oil and ore deposits", "color": UiTheme.LIGHT_INK},
	{"id": "services", "label": "Services", "tip": "Police, fire, health and garbage (8)", "color": UiTheme.LIGHT_INK},
	{"id": "schools", "label": "Schools", "tip": "Educated people earn more and work in cleaner factories (9)", "color": UiTheme.LIGHT_INK},
	{"id": "parks", "label": "Parks", "tip": "Green places make people happy and land valuable (0)", "color": UiTheme.LIGHT_INK},
	{"id": "rewards", "label": "Rewards", "tip": "Special buildings that you earn", "color": UiTheme.LIGHT_INK},
	{"id": "special", "label": "Special", "tip": "Make the city known for tourism, food, technology or trade", "color": UiTheme.LIGHT_INK},
	{"id": "future", "label": "Future", "tip": "Late-game buildings: fusion power, a holo plaza and the Skyspire tower you build up section by section", "color": UiTheme.LIGHT_INK},
	{"id": "bulldoze", "label": "Bulldoze", "tip": "Drag over anything to remove it (X)", "color": UiTheme.LIGHT_INK},
	{"id": "traffic", "label": "Traffic", "tip": "Everything that untangles a jam: lights, lanes, roundabouts and bans (J)", "color": UiTheme.LIGHT_INK},
	{"id": "transit", "label": "Transit", "tip": "Buses, trams, metro, trains and ferries (T)", "color": UiTheme.LIGHT_INK},
	{"id": "waterfront", "label": "Waterfront", "tip": "Beach, promenade, pier and marina drawn along the shore (W)", "color": UiTheme.LIGHT_INK},
]

## String kind id -> WaterfrontSystem enum value, so toolbar buttons set the
## right kind instead of turning everything into NONE (0).
const WATERFRONT_KINDS: Dictionary = {
	"beach": WaterfrontSystem.BEACH,
	"promenade": WaterfrontSystem.PROMENADE,
	"riverfront_walk": WaterfrontSystem.RIVERFRONT,
	"marina": WaterfrontSystem.MARINA,
	"pier": WaterfrontSystem.PIER,
	"lifeguard_post": WaterfrontSystem.LIFEGUARD,
	"cafe": WaterfrontSystem.CAFE,
}

const BASE_ITEMS: Dictionary = {
	"roads": [
		{"label": "Street", "display_label": "2-lane Local Street", "road": "street", "text": "Cheap and slow. Good for homes."},
		{"label": "Road", "display_label": "2-lane Main Road", "road": "road", "text": "Carries twice the traffic."},
		{"label": "Avenue", "display_label": "4-lane Avenue", "road": "avenue", "text": "Wide and fast, with trees."},
		{"label": "Boulevard", "display_label": "6-lane Boulevard", "road": "boulevard", "text": "Three lanes each way, with a centre median."},
		{"label": "Grand Boulevard", "display_label": "8-lane Boulevard", "road": "grand_boulevard", "text": "Four lanes each way, with a centre median."},
		{"label": "One-way Road", "road": "road", "one_way": true, "unlock": "one_way", "picture": "one_way", "text": "Traffic travels from the start of the drag toward its end."},
		{"label": "Highway", "road": "highway", "text": "Very fast. Cars join it at ramps only."},
		{"label": "Expressway", "road": "expressway", "text": "Eight lanes, the fastest road. Cars join at ramps only."},
		{"label": "Bridge", "road": "road", "level": "bridge", "unlock": "bridge", "picture": "bridge", "text": "Raised road across water or a valley. Drag at least three tiles."},
		{"label": "Tunnel", "road": "road", "level": "tunnel", "unlock": "tunnel", "picture": "tunnel", "text": "Road underground through steep terrain. Drag at least three tiles."},
		{"label": "Ramp", "tool": "ramp", "unlock": "ramp", "price": "$400", "text": "Lets cars onto a highway or bridge. Click a tile."},
		{"label": "Trumpet", "tool": "trumpet", "unlock": "ramp", "price": "from $7,200", "text": "A highway ending at another highway. Click a road end. R turns it."},
		{"label": "Cloverleaf", "tool": "cloverleaf", "unlock": "ramp", "price": "from $7,200", "text": "Four loops and four ramps over a road. Needs 6 straight tiles each side. R turns it."},
		{"label": "Diamond", "tool": "interchange", "unlock": "ramp", "price": "from $4,000", "text": "A highway over a road with slip roads on and off. Click a road; press R to turn it."},
	],
	"traffic": [
		{"label": "Traffic lights", "tool": "junction_lights", "price": "$800", "text": "Passes far more cars than stop signs. Click a junction; click again for automatic."},
		{"label": "Stop signs", "tool": "junction_stop", "price": "$100", "text": "Cheap control for quiet junctions. Click a junction; click again for automatic."},
		{"label": "Turning lanes", "tool": "lanes", "text": "Choose where each lane of a junction leads, or forbid a turn. Click a junction. Free."},
		{"label": "Roundabout", "tool": "roundabout", "unlock": "roundabout", "price": "from $80", "text": "A small one-way roundabout. Click a crossroads or open ground."},
		{"label": "Footbridge", "tool": "footbridge", "price": "$600", "text": "People cross a junction overhead, so more cars get through. Click a junction; click again to remove."},
		{"label": "Flyover", "tool": "flyover", "price": "$400 a tile", "text": "Two lanes above a road. Drag along it, bends and all. Click the deck to add a slip ramp."},
		{"label": "Reshape road", "tool": "reshape", "text": "Take lanes out of a quiet road for a park, trees, cycle path, pavement or parking."},
		{"label": "Bus lane", "tool": "bus_lane", "text": "Buses pass the queue, cars lose a lane. Click or drag along a wide or one-way road. Free."},
		{"label": "Truck ban", "tool": "trucks", "text": "Keeps trucks off a road. Click it again to let them back. Free."},
		{"label": "Highway toll", "tool": "toll", "price": "$2,000", "text": "Earns money on a highway. Click for a booth, again to make it automatic (no stopping), again to remove. Set the price in the Traffic window."},
		{"label": "Turn one-way", "tool": "flip", "price": "$50", "text": "Turns a one-way street around. Click it."},
		{"label": "Worst junctions", "panel": "jams", "text": "The ten slowest junctions. Click one to go there."},
	],
	"transit": [
		{"label": "Railway", "transit": "railway", "picture": "train", "unlock": "tram", "price": "from $400/stop", "text": "One tool for every railway. A tram along a street, a train over open land. Pick Raised for an elevated line, Underground for a metro. They join into one network."},
		{"label": "Bus", "transit": "bus", "unlock": "bus", "text": "Cheap. Runs on your roads. A stop beside a footpath pulls in off the road."},
		{"label": "High-speed train", "transit": "highspeed", "unlock": "highspeed", "text": "Very fast between far stations. A station at the map's edge runs on to the city next door."},
		{"label": "Ferry", "transit": "ferry", "unlock": "ferry", "text": "Links two shores across the water."},
		{"label": "Seaport", "service": "seaport", "text": "On the shore. Ships carry goods in and out; room for 1,500 more industry jobs."},
		{"label": "Airport", "service": "airport", "text": "Flights bring offices and shops. Room for 1,500 more offices."},
		{"label": "Grand Station", "service": "b16_rail_l3_grand_station", "unlock": "city", "text": "Grand rail station. Connects to long-distance trains."},
		{"label": "Cruise Terminal", "service": "b16_ferry_l3_cruise_port", "unlock": "city", "text": "Cruise terminal. Serves ferries and cruise ships."},
		{"label": "Lines", "panel": "lines", "text": "See riders, load and profit. Set fares and vehicles."},
	],
	"waterfront": [
		{"label": "Beach", "waterfront": "beach", "text": "Sandy shore beside the water. Draws visitors, more in summer."},
		{"label": "Promenade", "waterfront": "promenade", "text": "Paved walk along the shore. Draws more visitors than a beach."},
		{"label": "Riverfront Walk", "waterfront": "riverfront_walk", "text": "Quiet walk along a riverbank. Draws visitors."},
		{"label": "Marina", "waterfront": "marina", "text": "Berths for boats on the shore. Draws visitors and helps hotels."},
		{"label": "Pier", "waterfront": "pier", "text": "Juts out over the water. Draws visitors and helps hotels."},
		{"label": "Lifeguard Post", "waterfront": "lifeguard_post", "text": "Keeps the beach safe. Small visitor draw."},
		{"label": "Cafe", "waterfront": "cafe", "text": "Seaside cafe. Draws visitors and adds attraction."},
	],
	"homes": [
		{"label": "Small Homes", "display_label": "Low Density Homes", "density": "Low", "zone": Zones.Type.RESIDENTIAL_LOW, "text": "Houses and cottages. Needs power. Zoning costs nothing — homes grow here by themselves."},
		{"label": "Apartments", "display_label": "Medium Density Homes", "density": "Medium", "zone": Zones.Type.RESIDENTIAL_MEDIUM, "text": "Apartments and townhouses. Needs water and services. Zoning costs nothing — buildings grow by themselves."},
		{"label": "Towers", "display_label": "High Density Homes", "density": "High", "zone": Zones.Type.RESIDENTIAL_HIGH, "text": "High-rise residential towers. Needs a very nice area. Zoning costs nothing — buildings grow by themselves."},
		{"label": "Remove Zone", "zone": Zones.Type.NONE, "text": "Clears zoning. Buildings, roads and utilities stay."},
	],
	"shops": [
		{"label": "Small Shops", "display_label": "Low Density Shops", "density": "Low", "zone": Zones.Type.COMMERCIAL_LOW, "text": "Corner shops. Needs power. Zoning costs nothing — shops grow here by themselves."},
		{"label": "Shopping Centre", "display_label": "Medium Density Shops", "density": "Medium", "zone": Zones.Type.COMMERCIAL_MEDIUM, "text": "Mid-rise shops and centres. Needs water and customers. Zoning costs nothing — buildings grow by themselves."},
		{"label": "Offices", "display_label": "High Density Shops", "density": "High", "zone": Zones.Type.COMMERCIAL_HIGH, "text": "High-rise offices and towers. Needs a very nice area. Zoning costs nothing — buildings grow by themselves."},
		{"label": "Remove Zone", "zone": Zones.Type.NONE, "text": "Clears zoning. Buildings, roads and utilities stay."},
	],
	"industry": [
		{"label": "Workshops", "display_label": "Low Density Industry", "density": "Low", "zone": Zones.Type.INDUSTRIAL_LOW, "text": "Small workshops. Jobs with a little smoke. Zoning costs nothing — workshops grow here by themselves."},
		{"label": "Factories", "display_label": "Medium Density Industry", "density": "Medium", "zone": Zones.Type.INDUSTRIAL_MEDIUM, "text": "Medium factories. Many jobs, dirty air. Zoning costs nothing — factories grow here by themselves."},
		{"label": "Heavy Industry", "display_label": "High Density Industry", "density": "High", "zone": Zones.Type.INDUSTRIAL_HIGH, "text": "Heavy industry. Most jobs, needs cheap land. Zoning costs nothing — buildings grow by themselves."},
		{"label": "Remove Zone", "zone": Zones.Type.NONE, "text": "Clears zoning. Buildings, roads and utilities stay."},
		{"label": "Farm Estate", "service": "farm_estate", "text": "Grows crops. Build on fertile land. Placed directly (costs money to build and run)."},
		{"label": "Steel Mill", "service": "steel_mill", "text": "Makes steel from your coal and ore."},
		{"label": "Plastics Plant", "service": "plastics_plant", "text": "Makes plastics from your oil and gas."},
		{"label": "Electronics", "service": "electronics_factory", "text": "Makes electronics from steel and plastics."},
		{"label": "Fuel Refinery", "service": "fuel_refinery", "text": "Turns oil into fuel. Polluting."},
	],
	"mines": [
		{"label": "Coal Mine", "service": "coal_mine", "text": "Digs coal. Build on a coal deposit."},
		{"label": "Oil Well", "service": "oil_well", "text": "Pumps oil and gas. Build on an oil field."},
		{"label": "Ore Mine", "service": "ore_mine", "text": "Digs ore to sell. Build on an ore deposit."},
	],
	"power": [
		{"label": "Wind Turbine", "service": "wind_turbine", "text": "Clean, but small."},
		{"label": "Coal Plant", "service": "coal_plant", "text": "Cheap and very smoky."},
		{"label": "Gas Plant", "service": "gas_plant", "text": "Powers a big town."},
		{"label": "Oil Plant", "service": "oil_plant", "text": "Strong, smoky and costly to run."},
		{"label": "Solar Farm", "service": "solar_farm", "text": "Clean. Needs a lot of room."},
		{"label": "Waste Plant", "service": "waste_plant", "text": "Burns garbage to make power."},
		{"label": "Nuclear Plant", "service": "nuclear_plant", "text": "Clean power for a huge city."},
		{"label": "Geothermal Plant", "service": "geothermal_plant", "text": "Clean steady power from hot ground."},
		{"label": "Power Line", "service": "power_line", "text": "Only for gaps without a road."},
		{"label": "Coal Power Station", "service": "g2_coal_power_station", "unlock": "mega", "text": "Large coal-fueled power plant with high output."},
		{"label": "Gas Power Station", "service": "g2_gas_power_station", "unlock": "mega", "text": "Modern gas-fueled power station."},
		{"label": "Oil Power Station", "service": "g2_oil_power_station", "unlock": "mega", "text": "Large oil-fueled power station."},
		{"label": "Nuclear Power Station", "service": "b12_nuclear_power_station", "unlock": "mega", "text": "Advanced nuclear reactor."},
	],
	"water": [
		{"label": "Water Tower", "service": "water_tower", "text": "Works anywhere."},
		{"label": "Water Pump", "service": "water_pump", "text": "Much more. Build at the shore."},
		{"label": "Water Works", "service": "water_works", "text": "Supplies a city. Build at the shore."},
		{"label": "Deep Wells", "service": "deep_wells", "text": "Much water, far from any shore."},
		{"label": "Water Treatment", "service": "water_treatment", "text": "Cleans dirty tap water."},
		{"label": "Water Pipe", "service": "water_pipe", "text": "Only for gaps without a road."},
		{"label": "Sewage Outlet", "service": "sewage_outlet", "text": "Releases untreated sewage. Build at the shore."},
		{"label": "Sewage Treatment Plant", "service": "sewage_plant", "text": "Cleans sewage up to its capacity."},
	],
	"services": [
		{"label": "Police", "service": "police_station", "text": "Keeps crime down."},
		{"label": "Police HQ", "service": "police_hq", "text": "Covers a whole district."},
		{"label": "Fire Station", "service": "fire_station", "text": "Puts out fires nearby."},
		{"label": "Large Fire Station", "service": "fire_hq", "text": "More engines, longer reach."},
		{"label": "Clinic", "service": "health_clinic", "text": "Keeps the area healthy."},
		{"label": "Hospital", "service": "hospital", "text": "Beds for the seriously ill."},
		{"label": "Day Centre", "service": "day_centre", "text": "Daytime care for older residents."},
		{"label": "Care Home", "service": "care_home", "text": "Residential care for older residents."},
		{"label": "Cemetery", "service": "cemetery", "text": "Burial grounds with 800 places. A city needs more when it fills.", "unlock": "big_city"},
		{"label": "Cemetery", "service": "cem_01_classic_lawn_redo", "unlock": "big_city", "text": "Classic Lawn Cemetery. 600 burial places surrounded by lawns and trees."},
		{"label": "Cemetery", "service": "cem_02_victorian_garden_redo", "unlock": "big_city", "text": "Victorian Garden Cemetery. 800 burial places among flower beds and fountains."},
		{"label": "Cemetery", "service": "cem_03_memorial_park_redo", "unlock": "big_city", "text": "Memorial Park Cemetery. 900 burial places with memorials and landscaping."},
		{"label": "Cemetery", "service": "cem_04_columbarium_wall_redo", "unlock": "big_city", "text": "Columbarium Wall Cemetery. 1000 burial places with wall niches."},
		{"label": "Cemetery", "service": "cem_05_forest_burial_redo", "unlock": "big_city", "text": "Forest Burial Ground. 850 burial places in a forest setting."},
		{"label": "Cemetery", "service": "cem_06_modern_chapel_redo", "unlock": "big_city", "text": "Modern Chapel Cemetery. 1100 burial places with a modern chapel."},
		{"label": "Crematorium", "service": "crematorium", "text": "Handles deaths every month without filling up. Produces a little smoke."},
		{"label": "Landfill", "service": "landfill", "text": "Takes garbage. Smells badly."},
		{"label": "Recycling Centre", "service": "recycling_center", "text": "Takes garbage without the smell."},
		{"label": "Night Shelter", "service": "night_shelter", "text": "Beds for people who have no home."},
		{"label": "Council Homes", "service": "council_homes", "text": "Good homes at rents anyone can pay."},
	],
	"schools": [
		{"label": "School", "service": "elementary_school", "text": "For the children nearby."},
		{"label": "Library", "service": "library", "text": "Learning for everyone nearby."},
		{"label": "High School", "service": "high_school", "text": "Prepares for better jobs."},
		{"label": "High School L1", "service": "high_school_l1", "unlock": "city", "text": "High School L1. Prepares for better jobs."},
		{"label": "Primary School", "service": "primary_school_l1", "unlock": "city", "text": "Primary School L1. For the children nearby."},
		{"label": "College", "service": "college", "text": "Brings rich and clean business."},
		{"label": "University", "service": "university", "text": "Students, and offices that follow them."},
		{"label": "University Campus L1", "service": "university_campus_l1", "unlock": "big_city", "text": "University Campus L1. Students, and offices that follow them."},
	],
	"parks": [
		{"label": "Plant Trees", "tool": "trees", "price": "$3 a tree", "text": "Plant a single tree, drag a row, or paint a small forest."},
		{"label": "Footpath", "service": "footpath", "price": "$40 a tile", "text": "Drag beside a road to widen its pavement, or anywhere for a walk with no cars. People walk short trips."},
		{"label": "Cycle path", "service": "cycle_path", "price": "$60 a tile", "text": "Drag it out. People living and working near it cycle longer trips."},
		{"label": "Park", "service": "park", "text": "Makes the area nicer."},
		{"label": "Plaza", "service": "plaza", "text": "Fountain and cafes. Good by shops."},
		{"label": "Sports Field", "service": "sports_field", "text": "Loved by families."},
		{"label": "Athletics Track", "service": "sports_field_track", "unlock": "town", "text": "Loved by families. A long track for running, jumping and throwing events."},
		{"label": "Baseball Field", "service": "b7_baseball_field", "unlock": "town", "text": "Loved by families. America's pastime on the diamond."},
		{"label": "Basketball Court", "service": "b7_basketball_court", "unlock": "town", "text": "Loved by families. Fast-paced team sport in a court."},
		{"label": "Cricket Ground", "service": "b7_cricket_ground", "unlock": "town", "text": "Loved by families. A bat and ball game with running between wickets."},
		{"label": "Football Ground", "service": "b7_football_ground", "unlock": "town", "text": "Loved by families. The world's most popular sport in a stadium."},
		{"label": "Swimming Pool", "service": "b7_swimming_pool", "unlock": "town", "text": "Loved by families. Cool off in a pool during hot days."},
		{"label": "Tennis Court", "service": "b7_tennis_court", "unlock": "town", "text": "Loved by families. Singles and doubles on a court."},
		{"label": "Volleyball Court", "service": "b7_volleyball_court", "unlock": "town", "text": "Loved by families. Spike the ball over the net in a game."},
		{"label": "Softball Ground", "service": "softball_ground_v1", "unlock": "town", "text": "Loved by families. Faster-paced baseball with an softer ball."},
		{"label": "Flower Farm", "service": "farm_flower_farm", "unlock": "town", "text": "Grows beautiful flowers to sell to the city."},
		{"label": "Park Benches", "service": "w19_park_benches", "unlock": "town", "text": "Comfortable seats for visitors."},
		{"label": "Large Park", "service": "large_park", "text": "A lake, trees and quiet paths."},
	],
	"rewards": [
		{"label": "City Statue", "service": "statue", "text": "A first sight for visitors."},
		{"label": "Mayor's House", "service": "mayor_house", "text": "A gift for a popular mayor."},
		{"label": "Clock Tower", "service": "clock_tower", "text": "The pride of the old town."},
		{"label": "City Hall", "service": "city_hall", "text": "The heart of a real city."},
		{"label": "Museum", "service": "museum", "text": "Teaches the whole city."},
		{"label": "Stadium", "service": "stadium", "text": "Brings visitors to your shops."},
		{"label": "Observation Tower", "service": "observation_tower", "text": "Seen from everywhere."},
		{"label": "Opera House", "service": "opera_house", "text": "White sails and famous evenings."},
		{"label": "Crown Tower", "service": "crown_tower", "text": "A famous skyscraper: thousands of office jobs."},
		{"label": "Iron Spire", "service": "iron_spire", "text": "A lattice tower with viewing decks: visitors and a few jobs."},
		{"label": "Marble Dome", "service": "marble_dome", "text": "A white domed hall: visitors, pride and shops nearby."},
		{"label": "Great Arena", "service": "great_arena", "text": "A ring of stone arches: great crowds and busy shops."},
		{"label": "Great Lighthouse", "service": "great_lighthouse", "text": "A tall stone beacon that sailors and visitors look for."},
		{"label": "Hanging Gardens", "service": "hanging_gardens", "text": "Terraces of trees and falling water: lovely to live near."},
		{"label": "Grand Pagoda", "service": "grand_pagoda", "text": "Tier upon tier of curved roofs in a quiet court."},
		{"label": "Column Temple", "service": "column_temple", "text": "A marble hall of columns on a rise: visitors and learning."},
		{"label": "Victory Arch", "service": "victory_arch", "text": "A great stone arch that crowns an avenue."},
		{"label": "Mind Campus", "service": "mind_campus", "text": "Mega project: research and skilled work, built in stages."},
		{"label": "Glass Gardens", "service": "glass_gardens", "text": "Mega project: health and visitors, built in stages."},
		{"label": "Sun Pyramid", "service": "sun_pyramid", "text": "A wonder of the world: tourists, shops and hotels."},
		{"label": "Casino", "service": "casino", "text": "Visitors, hotel beds and jobs. Raises crime nearby unless policed."},
		{"label": "Casino Resort", "service": "casino_resort", "text": "A larger casino with more beds, jobs and visitors."},
		{"label": "Buddhist Temple", "service": "b6_buddhist_temple", "unlock": "metro", "text": "Place of meditation and learning."},
		{"label": "Meditation Garden", "service": "b6_meditation_garden", "unlock": "metro", "text": "A serene garden for meditation and reflection."},
		{"label": "Cathedral", "service": "b6_cathedral", "unlock": "metro", "text": "Grand religious center."},
		{"label": "Church", "service": "b6_church", "unlock": "metro", "text": "Place of worship and community."},
		{"label": "Gurdwara", "service": "b6_gurdwara", "unlock": "metro", "text": "Sikh place of worship."},
		{"label": "Hindu Temple", "service": "b6_hindu_temple", "unlock": "metro", "text": "Sacred Hindu temple."},
		{"label": "Jain Temple", "service": "b6_jain_temple", "unlock": "metro", "text": "Jain place of worship."},
		{"label": "Mosque", "service": "b6_mosque", "unlock": "metro", "text": "Islamic place of worship."},
		{"label": "Synagogue", "service": "b6_synagogue", "unlock": "metro", "text": "Jewish place of worship."},
		{"label": "Jazz Club", "service": "nl_01_jazz_club", "unlock": "metro", "text": "Live jazz music venue."},
		{"label": "Rooftop Lounge", "service": "nl_02_rooftop_lounge", "unlock": "metro", "text": "Chic rooftop bar."},
		{"label": "Live Music Hall", "service": "nl_03_live_music_hall", "unlock": "metro", "text": "Concert hall for live performances."},
		{"label": "Night Club", "service": "nl_04_night_club", "unlock": "metro", "text": "Popular nightlife venue."},
		{"label": "Retro Arcade", "service": "nl_05_retro_arcade", "unlock": "metro", "text": "Classic arcade games."},
		{"label": "Cocktail Bar", "service": "nl_06_cocktail_bar", "unlock": "metro", "text": "Trendy cocktail lounge."},
	],
	"special": [
		{"label": "Car Park", "service": "car_park", "text": "Room for 80 cars. Needed when the Parking switch is on."},
		{"label": "Parking Garage", "service": "parking_garage", "text": "Room for 400 cars on the same land."},
		{"label": "Visitor Centre", "service": "visitor_centre", "text": "Tourism: helps people find your sights."},
		{"label": "Hotel", "service": "hotel", "unlock": "city", "text": "Tourism: beds, so visitors can stay the night."},
		{"label": "Grand Hotel", "service": "grand_hotel", "unlock": "city", "text": "Tourism: many beds, and visitors who travel further."},
		{"label": "Theme Park", "service": "theme_park", "unlock": "city", "text": "Tourism: brings crowds of visitors."},
		{"label": "Farmers' Market", "service": "farmers_market", "text": "Food: sells crops to the city."},
		{"label": "Food Factory", "service": "food_plant", "text": "Food: packs what the farms grow."},
		{"label": "Research Institute", "service": "research_institute", "text": "High tech: new ideas. Needs schools."},
		{"label": "Electronics Factory", "service": "chip_factory", "text": "High tech: turns ideas into machines."},
		{"label": "Trade Depot", "service": "trade_depot", "text": "Trade: ships goods to neighbours."},
		{"label": "Farm Barn", "service": "w12_farm_barn", "unlock": "future", "text": "Rural barn for farm storage."},
		{"label": "Farm House", "service": "w12_farm_house", "unlock": "future", "text": "Traditional farmhouse."},
		{"label": "Farm Sheds", "service": "w12_farm_sheds", "unlock": "future", "text": "Storage sheds for farm equipment."},
		{"label": "Farm Silo", "service": "w12_farm_silo", "unlock": "future", "text": "Grain storage silo."},
		{"label": "Dairy Farm", "service": "w13_dairy_farm", "unlock": "future", "text": "Dairy cattle farm."},
		{"label": "Orchard Farm", "service": "w13_orchard_farm", "unlock": "future", "text": "Apple orchard farm."},
		{"label": "Vineyard Farm", "service": "w13_vineyard_farm", "unlock": "future", "text": "Grape vineyard for wine."},
		{"label": "SC57 Data Center Campus", "service": "sc57_data_center_campus", "unlock": "mega", "text": "Tech campus for data processing and research."},
		{"label": "SC86 Data Center Campus", "service": "sc86_data_center_campus", "unlock": "mega", "text": "Modern data center campus."},
		{"label": "SC64 EV Supercharging Hub", "service": "sc64_ev_supercharging_hub", "unlock": "mega", "text": "Electric vehicle charging station."},
		{"label": "Arcology Spire", "service": "future_arcology_spire_redo", "unlock": "mega", "text": "Mega tower: homes, shops, offices, and more in one vertical city."},
		{"label": "Biodome Lab", "service": "future_biodome_lab_redo", "unlock": "mega", "text": "Research facility in a protective biodome."},
		{"label": "Quantum Nexus", "service": "future_quantum_nexus_redo", "unlock": "mega", "text": "Future tech research and development center."},
		{"label": "Skyport Hub", "service": "future_skyport_hub_redo", "unlock": "mega", "text": "Advanced airport and transportation hub."},
	],
	"future": [
		{"label": "Sky Train", "transit": "skytrain", "unlock": "skytrain", "text": "Glides high above your streets, twice as fast as the metro. Needs no land."},
		{"label": "Sky Tether", "service": "sky_tether", "text": "Mega project: a lift to space, built in stages over years."},
		{"label": "Fusion Plant", "service": "fusion_plant", "text": "The cleanest power there is. Powers a huge city."},
		{"label": "Holo Plaza", "service": "holo_plaza", "text": "Rings of light over a plaza. Makes the area lovely."},
		{"label": "Atmosphere Well", "service": "sky_well", "text": "Water from the air. Plenty, with no shore needed."},
		{"label": "Zero Waste Tower", "service": "zero_waste_tower", "text": "Takes a great city's garbage, with no smell."},
		{"label": "Medical Spire", "service": "med_spire", "text": "Care for tens of thousands, far and wide."},
		{"label": "Learning Spire", "service": "learning_spire", "text": "A whole city's college in one tower."},
		{"label": "Skyspire Tower", "service": "skyspire", "text": "A mega tower you build level by level: homes, shops, offices, industry, visitors, services and transport, with a crown of your choice. Up to 8 towers."},
	],
}

## The cards on the build menus: the hand-written ones above plus every building drawn from a model that names a menu
## (ModelDefs, written by tools/model_import/import_models.py). New models need no change here.
static var ITEMS: Dictionary = _items_with_models()


static func _items_with_models() -> Dictionary:
	var out: Dictionary = BASE_ITEMS.duplicate(true)
	var extra: Dictionary = ModelDefs.menu_items()
	for tab_v: Variant in extra.keys():
		var tab: String = str(tab_v)
		if not out.has(tab):
			continue
		var have: Dictionary = {}
		for item: Dictionary in out[tab] as Array:
			have[str(item.get("service", item.get("tool", item.get("label", ""))))] = true
		for item: Dictionary in extra[tab] as Array:
			if not have.has(str(item["service"])):
				(out[tab] as Array).append(item)
	return out


const GROUPS: Array[Array] = [
	["select"],
	["roads", "traffic"],
	["homes", "shops", "industry"],
	["power", "water", "mines"],
	["services", "schools"],
	["transit"],
	["parks", "waterfront"],
	["rewards", "special", "future"],
	["bulldoze"],
]

const DOCK_GROUPS: Array[Dictionary] = [
	{"id": "select", "icon": "select", "label": "Select", "tip": "Select buildings to inspect them · press 1", "cats": ["select"]},
	{"id": "roads", "icon": "roads", "label": "Roads", "tip": "Roads, ramps and traffic tools · press 2 or J", "cats": ["roads", "traffic"]},
	{"id": "zones", "icon": "zones", "label": "Zones", "tip": "Homes, shops and industry · press 3, 4 or 5", "cats": ["homes", "shops", "industry"]},
	{"id": "utilities", "icon": "power", "label": "Utilities", "tip": "Power, water, mines and wells · press 6 or 7", "cats": ["power", "water", "mines"]},
	{"id": "services", "icon": "services", "label": "Services", "tip": "Police, fire, health, garbage and schools · press 8 or 9", "cats": ["services", "schools"]},
	{"id": "transport", "icon": "transit", "label": "Transport", "tip": "Buses, trams, metro, trains and ferries · press T", "cats": ["transit"]},
	{"id": "parks", "icon": "parks", "label": "Parks", "tip": "Parks make homes nearby worth more · press 0", "cats": ["parks", "waterfront"]},
	{"id": "landmarks", "icon": "rewards", "label": "Landmarks", "tip": "Rewards, specialities and future towers", "cats": ["rewards", "special", "future"]},
	{"id": "bulldoze", "icon": "bulldoze", "label": "Bulldoze", "tip": "Remove roads, zones or buildings · press X", "cats": ["bulldoze"]},
]

const SERVICE_TABS: Array[String] = ["Safety and health", "Garbage", "Housing"]
const SERVICE_RUBBISH: Array[String] = ["landfill", "recycling_center"]
const SERVICE_HOUSING: Array[String] = ["night_shelter", "council_homes"]
const CARDS_PER_PAGE: int = 6
const DETAIL_WIDTH: float = 228.0
const CARDS_PER_ROW: int = 8
const CARD_SIZE: Vector2 = Vector2(112, 116)
const CARD_GAP: float = 6.0
## Narrower than this the name on a card no longer fits.
const MIN_CARD_WIDTH: float = 104.0
## Room on the desk for the Map button on the left, and Undo/Redo on the right.
const LEFT_ROOM: float = 104.0
const RIGHT_ROOM: float = 148.0

signal clicked()
signal lines_panel_requested()
signal jams_panel_requested()
## Report panels can give the full build-card drawer priority.
signal cards_visibility_changed(open: bool)

var _tool_controller: ToolController
var _utility_view: UtilityView
var _category_buttons: Dictionary = {} # dock group id -> Button
var _group_last_cat: Dictionary = {} # dock group id -> last opened category id
var _dock_panel: PanelContainer
var _subtab_row: HFlowContainer
var _tray_close_icon: ToolIcon
var _subtab_buttons: Dictionary = {} # category id -> Button
var _glow_id: String = ""
var _glow_time: float = 0.0
var _root_box: HBoxContainer
var _dock_right: bool = false
var _dock_button_side: Button
var _card_scroll: ScrollContainer
const RAIL_WIDTH: float = 84.0
const DRAWER_WIDTH: float = 322.0
const DOCK_GAP: float = 6.0
signal dock_side_changed(right: bool)
## How much of the left edge the dock and its open drawer cover, so other cards can stand clear.
signal left_inset_changed(inset: float)
var _tray: PanelContainer
var _tray_row: GridContainer
var _preview_row: HBoxContainer
var _preview_panel: PanelContainer
var _preview_picture: CardPicture
var _info: Label
var _info_name: Label
var _info_stats: Label
var _tray_heading: Label
var _page_row: HBoxContainer
var _previous_page: Button
var _next_page: Button
var _page_label: Label
var _coming_note: Label
var _page: int = 0
var _service_tab: String = "Safety and health"
var _cards: Dictionary = {} # Button -> item Dictionary
var _open_category: String = "select"
var _road_options: RoadOptions
var _rail_options: RailOptions
var _reshape_options: ReshapeOptions
var _tree_options: TreeOptions
var _zone_options: ZoneOptions
var _options_panel: PanelContainer
var _syncing: bool = false
## The cards are tucked away while the player draws, so they do not cover the land.
var _folded: bool = false


func setup(p_controller: ToolController, p_utility_view: UtilityView = null) -> void:
	_tool_controller = p_controller
	_utility_view = p_utility_view
	_build_ui()
	if not _tool_controller.tool_state.mode_changed.is_connected(_on_mode_changed):
		_tool_controller.tool_state.mode_changed.connect(_on_mode_changed)
	var world: SimWorld = _tool_controller.sim_world
	if world != null and not world.milestones.milestone_unlocked.is_connected(_on_milestone):
		world.milestones.milestone_unlocked.connect(_on_milestone)
	open_category("select")


func has_button_label(label_text: String) -> bool:
	for items_v: Variant in ITEMS.values():
		for item: Dictionary in (items_v as Array):
			if str(item["label"]) == label_text or str(item.get("display_label", "")) == label_text:
				return true
	return false


static func _card_title(item: Dictionary) -> String:
	return str(item.get("display_label", item["label"]))


func get_open_category() -> String:
	return _open_category


## The starter guide asks for this button to glow until the player opens it. "" stops the glow.
func set_glow(id: String) -> void:
	if id == _glow_id:
		return
	_glow_id = id
	_glow_time = 0.0
	_apply_glow()


func glowing_category() -> String:
	return _glow_id


static func group_of_category(cat_id: String) -> String:
	for g: Dictionary in DOCK_GROUPS:
		if (g["cats"] as Array).has(cat_id):
			return str(g["id"])
	return "select"


static func _group_def(group_id: String) -> Dictionary:
	for g: Dictionary in DOCK_GROUPS:
		if str(g["id"]) == group_id:
			return g
	return DOCK_GROUPS[0]


static func _category_label(cat_id: String) -> String:
	for cat: Dictionary in CATEGORIES:
		if str(cat["id"]) == cat_id:
			return str(cat["label"])
	return cat_id.capitalize()


func _apply_glow() -> void:
	var glow_group: String = "" if _glow_id.is_empty() else group_of_category(_glow_id)
	var open_group: String = group_of_category(_open_category)
	for key_v: Variant in _category_buttons.keys():
		var btn: Button = _category_buttons[key_v] as Button
		var on: bool = not glow_group.is_empty() and str(key_v) == glow_group and open_group != glow_group
		if on:
			var pulse: float = 0.5 + 0.5 * sin(_glow_time * 5.0)
			btn.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.68, 0.18), pulse)
		else:
			btn.modulate = Color.WHITE


func _process(delta: float) -> void:
	if _glow_id.is_empty() or not visible:
		return
	_glow_time += delta
	_apply_glow()


## Returns true while a build tray or options panel is visible (used by UiMode auto-switch guard).
func is_tray_open() -> bool:
	return (_tray != null and _tray.visible) or (_options_panel != null and _options_panel.visible)


## The card drawer alone, not the drawing options that stay after selection.
func cards_are_open() -> bool:
	return _tray != null and _tray.visible


## Highest visible edge of the build tray, for windows that must not cover the menu.
func menu_top() -> float:
	if is_tray_open() and _root_box != null:
		return _root_box.get_global_rect().position.y
	return get_viewport().get_visible_rect().size.y - UiTheme.DESK_HEIGHT


## Opens a category and picks its first unlocked tool, so one click is enough to start building.
func open_category(id: String) -> void:
	if not FeatureAvailability.category_visible(id):
		return
	_folded = false
	_page = 0
	if id != _open_category:
		_service_tab = SERVICE_TABS[0]
	_open_category = id
	var gid: String = group_of_category(id)
	_group_last_cat[gid] = id
	var zones: bool = id in ["homes", "shops", "industry"] and _tool_controller != null
	_options_panel.visible = id == "roads" or zones
	_road_options.visible = id == "roads"
	_rail_options.visible = false
	_reshape_options.visible = false
	_tree_options.visible = false
	_zone_options.visible = zones
	if zones:
		_zone_options.setup(_tool_controller.sim_world)
	if id == "roads" and _tool_controller != null:
		_road_options.setup(_tool_controller.tool_state, _tool_controller.sim_world)
	for key_v: Variant in _category_buttons.keys():
		(_category_buttons[key_v] as Button).set_pressed_no_signal(str(key_v) == gid)
	_paint_categories()
	_rebuild_subtabs(gid, id)
	_fill_tray(ITEMS.get(id, []) as Array)
	_apply_glow()
	if _utility_view != null:
		_utility_view.set_underground_mode(id == "water")
	if id == "select":
		_set_mode(ToolState.Mode.NONE)
	elif id == "bulldoze":
		_set_mode(ToolState.Mode.BULLDOZE)
	else:
		for btn: Button in _page_cards():
			if not btn.disabled:
				_select_card(btn)
				break


func _rebuild_subtabs(group_id: String, active_cat: String) -> void:
	if _subtab_row == null:
		return
	for child: Node in _subtab_row.get_children():
		_subtab_row.remove_child(child)
		child.queue_free()
	_subtab_buttons.clear()
	var cats: Array = (_group_def(group_id)["cats"] as Array).filter(func(id: Variant) -> bool: return FeatureAvailability.category_visible(str(id)))
	if cats.size() <= 1:
		return
	for cat_v: Variant in cats:
		var cid: String = str(cat_v)
		if cid == "services":
			_subtab_buttons[cid] = _add_tray_tab(SERVICE_TABS[0], active_cat == "services" and _service_tab == SERVICE_TABS[0],
				_open_service_tab.bind(SERVICE_TABS[0]))
		else:
			_subtab_buttons[cid] = _add_tray_tab(_category_label(cid), cid == active_cat, open_category.bind(cid))
		if cid == "schools":
			for section: String in [SERVICE_TABS[1], SERVICE_TABS[2]]:
				_add_tray_tab(section, active_cat == "services" and _service_tab == section,
					_open_service_tab.bind(section))


func _open_service_tab(section: String) -> void:
	if _open_category != "services":
		open_category("services")
	_service_tab = section
	_page = 0
	_rebuild_subtabs("services", "services")
	_show_page()


func _add_tray_tab(label: String, is_on: bool, action: Callable) -> Button:
	var b: Button = UiTheme.button(label, func() -> void:
		clicked.emit()
		action.call())
	b.toggle_mode = true
	b.set_pressed_no_signal(is_on)
	b.custom_minimum_size.y = 30.0
	UiTheme.enable_keyboard(b)
	b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PICKED if is_on else UiTheme.WELL, UiTheme.RADIUS_BUTTON, 6))
	b.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.PICKED, UiTheme.RADIUS_BUTTON, 6))
	b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PICKED if is_on else UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 6))
	b.add_theme_color_override("font_color", UiTheme.ON_PICKED if is_on else UiTheme.TEXT)
	b.add_theme_color_override("font_pressed_color", UiTheme.ON_PICKED)
	b.add_theme_color_override("font_hover_color", UiTheme.ON_PICKED if is_on else UiTheme.HOVER_TEXT)
	_subtab_row.add_child(b)
	return b


static func service_tab(item: Dictionary) -> String:
	var service: String = str(item.get("service", ""))
	if service in SERVICE_RUBBISH:
		return SERVICE_TABS[1]
	if service in SERVICE_HOUSING:
		return SERVICE_TABS[2]
	return SERVICE_TABS[0]


## Tucks the cards away once the player has picked one or starts drawing. The tool stays in hand, and its button or key brings the cards back.
func fold_tray() -> void:
	if _tray == null or not _tray.visible:
		return
	_folded = true
	_tray.visible = false


func is_folded() -> bool:
	return _folded


## A click or key on a menu button: brings back tucked-away cards with the same tool still picked, or opens the menu.
func press_category(id: String) -> void:
	if not FeatureAvailability.category_visible(id):
		return
	var gid: String = group_of_category(id)
	if _folded and id == _open_category:
		_folded = false
		_tray.visible = not _cards.is_empty()
		if _category_buttons.has(gid):
			(_category_buttons[gid] as Button).set_pressed_no_signal(true)
		_fit_cards()
	else:
		open_category(id)


## Picks a specific tool by its road, zone or building id, for the guide's "Show me" buttons.
func open_tool(category: String, label_text: String) -> void:
	for id_v: Variant in ITEMS.keys():
		for item: Dictionary in (ITEMS[id_v] as Array):
			if str(item["label"]) == label_text or str(item.get("display_label", "")) == label_text:
				category = str(id_v)
	if not FeatureAvailability.category_visible(category):
		return
	open_category(category)
	for btn_v: Variant in _cards.keys():
		var card_item: Dictionary = _cards[btn_v] as Dictionary
		if (str(card_item["label"]) == label_text or str(card_item.get("display_label", "")) == label_text) and not (btn_v as Button).disabled:
			if _open_category == "services":
				_service_tab = service_tab(card_item)
				_rebuild_subtabs("services", "services")
			var index: int = _page_cards().find(btn_v)
			_page = maxi(0, floori(float(index) / CARDS_PER_PAGE))
			_show_page()
			_select_card(btn_v as Button)
			fold_tray()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or not visible or _category_buttons.is_empty():
		return
	if key.keycode == KEY_T:
		press_category("transit")
		return
	if key.keycode == KEY_J:
		press_category("traffic")
		return
	if key.keycode == KEY_X:
		press_category("bulldoze")
		return
	var index: int = 9 if key.keycode == KEY_0 else int(key.keycode) - int(KEY_1)
	if index >= 0 and index < 10:
		press_category(str(CATEGORIES[index]["id"]))


func _build_ui() -> void:
	if _tray != null:
		return
	var root_box: HBoxContainer = HBoxContainer.new()
	root_box.theme = UiTheme.get_theme()
	root_box.add_theme_constant_override("separation", int(DOCK_GAP))
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_box)
	_root_box = root_box
	root_box.resized.connect(_fit_cards)

	# Drawing options stay available when a selected tool tucks its drawer away.
	_preview_row = HBoxContainer.new()
	_preview_row.theme = UiTheme.get_theme()
	_preview_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_preview_row.offset_left = LEFT_ROOM
	_preview_row.offset_right = -RIGHT_ROOM
	_preview_row.offset_top = -78.0
	_preview_row.offset_bottom = -UiTheme.SCREEN_EDGE
	_preview_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preview_row)
	var options_scroll: ScrollContainer = ScrollContainer.new()
	options_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_preview_row.add_child(options_scroll)

	var opt_pair: Array = UiTheme.make_frosted_panel(12.0, 10.0, 12.0, 10.0, UiTheme.RADIUS_PANEL, false)
	_options_panel = opt_pair[0] as PanelContainer
	var opt_body: MarginContainer = opt_pair[1] as MarginContainer
	_options_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_road_options = RoadOptions.new()
	opt_body.add_child(_road_options)
	_zone_options = ZoneOptions.new()
	opt_body.add_child(_zone_options)
	_rail_options = RailOptions.new()
	_rail_options.visible = false
	opt_body.add_child(_rail_options)
	_reshape_options = ReshapeOptions.new()
	_reshape_options.visible = false
	opt_body.add_child(_reshape_options)
	_tree_options = TreeOptions.new()
	_tree_options.visible = false
	opt_body.add_child(_tree_options)
	_options_panel.visible = false
	options_scroll.add_child(_options_panel)

	var tray_pair: Array = UiTheme.make_frosted_panel(8.0, 8.0, 8.0, 8.0, UiTheme.RADIUS_PANEL, false)
	_tray = tray_pair[0] as PanelContainer
	var tray_body: MarginContainer = tray_pair[1] as MarginContainer
	_tray.custom_minimum_size.x = DRAWER_WIDTH
	_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(_tray)
	_tray.visibility_changed.connect(func() -> void: cards_visibility_changed.emit(cards_are_open()))
	var tray_box: VBoxContainer = VBoxContainer.new()
	tray_box.add_theme_constant_override("separation", 6)
	tray_body.add_child(tray_box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	tray_box.add_child(header)
	_tray_heading = UiTheme.label("", 18)
	_tray_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_tray_heading)
	_dock_button_side = UiTheme.button("Dock right", func() -> void:
		clicked.emit()
		set_dock_right(not _dock_right)
		dock_side_changed.emit(_dock_right), "Move all build tools to the opposite side")
	UiTheme.enable_keyboard(_dock_button_side)
	header.add_child(_dock_button_side)
	var close: Button = UiTheme.close_button(fold_tray)
	close.custom_minimum_size = Vector2(30, 30)
	close.tooltip_text = "Close build drawer"
	header.add_child(close)
	_tray_close_icon = close.get_child(0) as ToolIcon
	_subtab_row = HFlowContainer.new()
	_subtab_row.add_theme_constant_override("h_separation", 4)
	_subtab_row.add_theme_constant_override("v_separation", 4)
	tray_box.add_child(_subtab_row)

	_card_scroll = ScrollContainer.new()
	_card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card_scroll.follow_focus = true
	tray_box.add_child(_card_scroll)
	_tray_row = GridContainer.new()
	_tray_row.columns = 1
	_tray_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_row.add_theme_constant_override("v_separation", int(CARD_GAP))
	_card_scroll.add_child(_tray_row)
	_coming_note = UiTheme.label("", 12)
	_coming_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tray_box.add_child(_coming_note)
	_page_row = HBoxContainer.new()
	_page_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tray_box.add_child(_page_row)
	_previous_page = _page_button("‹", "Previous page", -1)
	_page_label = UiTheme.label("", 13)
	_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page_row.add_child(_page_label)
	_next_page = _page_button("›", "Next page", 1)

	var preview_pair: Array = UiTheme.make_frosted_panel(12.0, 10.0, 12.0, 10.0, UiTheme.RADIUS_PANEL, false)
	_preview_panel = preview_pair[0] as PanelContainer
	var preview_body: MarginContainer = preview_pair[1] as MarginContainer
	_preview_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	tray_box.add_child(_preview_panel)
	var details := ScrollContainer.new()
	details.custom_minimum_size = Vector2(0, 80)
	details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preview_body.add_child(details)
	var detail_column := VBoxContainer.new()
	detail_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_column.add_theme_constant_override("separation", 6)
	details.add_child(detail_column)
	_info_name = UiTheme.label("", 15, UiTheme.HEADLINE)
	_info = UiTheme.label("", 13, UiTheme.MUTED)
	_info_stats = UiTheme.label("", 13)
	_info_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_column.add_child(_info_name)
	_preview_picture = CardPicture.create("")
	_preview_picture.custom_minimum_size = Vector2(0, 1)
	# The selected row already contains the same picture; keep its data but avoid duplicating it.
	_preview_picture.hide()
	detail_column.add_child(_preview_picture)
	for label: Label in [_info_stats, _info]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_column.add_child(label)
	# Both layers tuck away together when the player picks a tool or draws.
	_tray.visibility_changed.connect(_sync_preview_visibility)
	_options_panel.visibility_changed.connect(_sync_preview_visibility)
	_sync_preview_visibility()

	var dock_pair: Array = UiTheme.make_frosted_panel(4.0, 5.0, 4.0, 5.0, UiTheme.RADIUS_PANEL, false)
	_dock_panel = dock_pair[0] as PanelContainer
	var dock_body: MarginContainer = dock_pair[1] as MarginContainer
	_dock_panel.custom_minimum_size.x = RAIL_WIDTH
	root_box.add_child(_dock_panel)
	var rail_scroll: ScrollContainer = ScrollContainer.new()
	rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail_scroll.follow_focus = true
	dock_body.add_child(rail_scroll)
	var row: VBoxContainer = VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 2)
	rail_scroll.add_child(row)
	for g: Dictionary in DOCK_GROUPS:
		if str(g["id"]) == "bulldoze":
			var spacer: Control = Control.new()
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(spacer)
		row.add_child(_dock_button(g))
	set_dock_right(_dock_right)
	UiTheme.add_listener(_restyle)


func set_dock_right(right: bool) -> void:
	_dock_right = right
	if _dock_panel == null:
		return
	_dock_button_side.text = "Dock left" if right else "Dock right"
	_root_box.move_child(_dock_panel, 1 if right else 0)
	_position_dock()


func _position_dock() -> void:
	if _dock_panel == null:
		return
	var width: float = RAIL_WIDTH + (DOCK_GAP + DRAWER_WIDTH if _tray.visible else 0.0)
	var edge: float = UiTheme.SCREEN_EDGE
	var anchor: float = 1.0 if _dock_right else 0.0
	_root_box.anchor_left = anchor
	_root_box.anchor_right = anchor
	_root_box.anchor_top = 0.0
	_root_box.anchor_bottom = 1.0
	_root_box.offset_left = -edge - width if _dock_right else edge
	_root_box.offset_right = -edge if _dock_right else edge + width
	_root_box.offset_top = 88.0
	_root_box.offset_bottom = -84.0
	left_inset_changed.emit(0.0 if _dock_right else width + DOCK_GAP)


func _sync_preview_visibility() -> void:
	_preview_panel.visible = _tray.visible
	_preview_row.visible = _options_panel.visible
	_position_dock()


func _dock_button(g: Dictionary) -> Button:
	var gid: String = str(g["id"])
	var btn: Button = UiTheme.button("", func() -> void:
		clicked.emit()
		var target_cat: String = str(_group_last_cat.get(gid, (g["cats"] as Array)[0]))
		press_category(target_cat))
	btn.toggle_mode = true
	btn.set_meta("label", str(g["label"]))
	btn.custom_minimum_size = Vector2(68, 48)
	UiTheme.enable_keyboard(btn)
	UiTheme.flat(btn)
	var box: VBoxContainer = _fill_box(btn, 4)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.add_child(ToolIcon.create(str(g["icon"]), 22.0, UiTheme.TEXT))
	var lbl: Label = UiTheme.label(str(g["label"]), 12, UiTheme.TEXT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lbl)
	UiTheme.attach_motion(btn, false)
	btn.tooltip_text = str(g["tip"])
	_category_buttons[gid] = btn
	return btn


func _restyle() -> void:
	if _dock_panel == null:
		return
	_root_box.theme = UiTheme.get_theme()
	_dock_panel.theme = UiTheme.get_theme()
	_tray_heading.add_theme_color_override("font_color", UiTheme.HEADLINE)
	_coming_note.add_theme_color_override("font_color", UiTheme.MUTED)
	_page_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_tray_close_icon.set_tint(UiTheme.TEXT)
	if _info_name != null:
		_info_name.add_theme_color_override("font_color", UiTheme.HEADLINE)
	if _info != null:
		_info.add_theme_color_override("font_color", UiTheme.MUTED)
	_info_stats.add_theme_color_override("font_color", UiTheme.TEXT)
	_paint_categories()
	_rebuild_subtabs(group_of_category(_open_category), _open_category)
	_paint_cards()


## Active dock group has an amber outline, warm backing and amber icon/text.
func _paint_categories() -> void:
	for g: Dictionary in DOCK_GROUPS:
		var gid: String = str(g["id"])
		if not _category_buttons.has(gid):
			continue
		var btn: Button = _category_buttons[gid] as Button
		var on: bool = btn.button_pressed
		btn.add_theme_stylebox_override("normal", UiTheme.hud_selection() if on else UiTheme.box(UiTheme.CLEAR, UiTheme.RADIUS_BUTTON, 0))
		btn.add_theme_stylebox_override("pressed", UiTheme.hud_selection())
		btn.add_theme_stylebox_override("hover_pressed", UiTheme.hud_selection(true))
		btn.add_theme_stylebox_override("hover", UiTheme.hud_selection(true) if on else UiTheme.box(UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 0))
		var box: VBoxContainer = btn.get_child(0) as VBoxContainer
		(box.get_child(0) as ToolIcon).set_tint(UiTheme.ACCENT if on else UiTheme.TEXT)
		(box.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.ACCENT if on else UiTheme.TEXT)


func _fill_box(btn: Button, margin: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)
	btn.add_child(box)
	return box


func _page_button(label: String, tip: String, direction: int) -> Button:
	var b: Button = UiTheme.button(label, func() -> void:
		clicked.emit()
		_page += direction
		_show_page(), tip)
	b.custom_minimum_size = Vector2(36, 30)
	UiTheme.enable_keyboard(b)
	_page_row.add_child(b)
	return b


func _page_cards() -> Array:
	var cards: Array = []
	for btn: Button in _cards:
		if _open_category != "services" or service_tab(_cards[btn]) == _service_tab:
			cards.append(btn)
	return cards


func _show_page() -> void:
	var cards: Array = _page_cards()
	var page_count: int = maxi(1, ceili(float(cards.size()) / CARDS_PER_PAGE))
	_page = clampi(_page, 0, page_count - 1)
	_card_scroll.scroll_vertical = 0
	var visible_cards: Array = cards.slice(_page * CARDS_PER_PAGE, (_page + 1) * CARDS_PER_PAGE)
	for btn: Button in _cards:
		btn.visible = visible_cards.has(btn)
	_page_row.visible = page_count > 1
	_previous_page.disabled = _page == 0
	_next_page.disabled = _page == page_count - 1
	_page_label.text = "%d / %d" % [_page + 1, page_count]
	_fit_cards()
	_info_name.text = ""
	_info.text = ""
	_info_stats.text = ""
	if not visible_cards.is_empty():
		_explain(visible_cards[0] as Button)
		for btn: Button in visible_cards:
			if btn.button_pressed:
				_explain(btn)
				break


func _fill_tray(items: Array) -> void:
	for btn: Button in _cards:
		_tray_row.remove_child(btn)
		btn.queue_free()
	_cards.clear()
	var waiting: Dictionary = {}
	var disabled_by_option: bool = false
	_tray.visible = not items.is_empty() and not _folded
	_tray_heading.text = str(_group_def(group_of_category(_open_category))["label"])
	for item: Dictionary in items:
		var btn: Button = _make_card(item)
		_tray_row.add_child(btn)
		_cards[btn] = item
		if btn.disabled:
			var pop: int = _unlock_population(item)
			if pop > 0:
				waiting[_card_title(item)] = pop
			elif _lock_reason(item) == "Switched off in City Options":
				disabled_by_option = true
	if not waiting.is_empty():
		_coming_note.visible = true
		_coming_note.text = "Next to unlock — " + Beginner.coming(waiting)
	elif disabled_by_option:
		_coming_note.visible = true
		_coming_note.text = "Switched off in City Options (enable Future buildings to unlock)."
	else:
		_coming_note.visible = false
		_coming_note.text = ""
	_show_page()
	_paint_cards()


## Every tool shows from the start (locked ones appear greyed out with how to unlock them).
func _hidden_until(_item: Dictionary) -> int:
	return 0


func _unlock_population(item: Dictionary) -> int:
	var reason: String = _lock_reason(item)
	if not reason.begins_with("Opens at "):
		return 0
	return int(reason.trim_prefix("Opens at ").trim_suffix(" people").replace(",", ""))


## A card: the picture, then the name and the price (or unlock threshold when locked).
func _make_card(item: Dictionary) -> Button:
	var btn: Button = Button.new()
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(MIN_CARD_WIDTH, 128)
	btn.set_meta("label", str(item["label"]))
	var title_text: String = _card_title(item)
	var lock_reason: String = _lock_reason(item)
	btn.disabled = not lock_reason.is_empty()
	btn.tooltip_text = "%s\n%s" % [title_text, _unlock_details(item) if btn.disabled else _price_text(item)]
	UiTheme.flat(btn)
	var box: HBoxContainer = HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	btn.add_child(box)
	UiTheme.enable_keyboard(btn)
	var picture: CardPicture = CardPicture.create(CardPicture.id_of(item), btn.disabled)
	picture.custom_minimum_size = Vector2(78, 50)
	box.add_child(picture)
	if item.has("density"):
		picture.add_child(_density_badge(item, btn.disabled))
	if btn.disabled:
		var lock: ToolIcon = ToolIcon.create("lock", 22.0, UiTheme.AMBER)
		lock.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		picture.add_child(lock)
	var words: VBoxContainer = VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(words)
	# Two lines at a stable, readable size; the narrower card width is real
	# (the grid compresses cards when a category contains many entries).
	var title: Label = UiTheme.label(title_text, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.y = 32.0
	title.max_lines_visible = 2
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(title)
	var detail: String = _short_lock(item) if btn.disabled else _price_text(item)
	var caption: Label = UiTheme.label(detail, 12)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.clip_text = true
	# Preserve Helper's shrink fix for single-line captions, measured
	# against the smallest card instead of the nominal 112-point card.
	var letters: int = 12
	while letters > 10 and UiTheme.FONT.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > DRAWER_WIDTH - 125.0:
		letters -= 1
	caption.add_theme_font_size_override("font_size", letters)
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(caption)
	btn.tooltip_text += "\n" + _detail_text(item)
	btn.mouse_entered.connect(_explain.bind(btn))
	btn.focus_entered.connect(_explain.bind(btn))
	btn.gui_input.connect(func(event: InputEvent) -> void:
		if btn.disabled and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.is_pressed():
			_explain(btn))
	UiTheme.attach_motion(btn, false)
	btn.pressed.connect(func() -> void:
		clicked.emit()
		_select_card(btn)
		fold_tray())
	return btn


static func _density_badge(item: Dictionary, is_locked: bool) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.position = Vector2(4, 4)
	var z: int = int(item.get("zone", Zones.Type.NONE))
	var bg: Color = UiTheme.LIGHT_HOME
	if z in [Zones.Type.COMMERCIAL_LOW, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.COMMERCIAL_HIGH]:
		bg = UiTheme.LIGHT_SHOP
	elif z in [Zones.Type.INDUSTRIAL_LOW, Zones.Type.INDUSTRIAL_MEDIUM, Zones.Type.INDUSTRIAL_HIGH]:
		bg = UiTheme.LIGHT_IND
	if is_locked:
		bg = Color(0.32, 0.34, 0.38, 0.92)
	else:
		bg = Color(bg.r, bg.g, bg.b, 0.94)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pill.add_theme_stylebox_override("panel", sb)
	var d: String = str(item.get("density", ""))
	var short_d: String = "MED" if d == "Medium" else d.to_upper()
	var lbl: Label = UiTheme.label(short_d, 10, Color.WHITE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(lbl)
	return pill


## Preview a tool without changing the active selection.
func _explain(btn: Button) -> void:
	if not _cards.has(btn):
		return
	var item: Dictionary = _cards[btn] as Dictionary
	_info_name.text = _card_title(item)
	var picture_id: String = CardPicture.id_of(item)
	if _preview_picture.picture_id != picture_id or _preview_picture.locked != btn.disabled:
		_preview_picture.show_id(picture_id, btn.disabled)
	_preview_picture.hide()
	_info.text = _detail_text(item)
	var rows: PackedStringArray = []
	if btn.disabled:
		var prefix: String = "How to earn    " if _open_category in ["rewards", "special", "future"] else "How to unlock    "
		rows.append(prefix + _unlock_details(item))
	var cost: String = _price_text(item)
	if item.has("zone") and int(item["zone"]) != Zones.Type.NONE:
		rows.append("Cost    Free to zone (buildings grow by themselves)")
	elif not cost.is_empty():
		rows.append("To build    " + cost)
	var def: Dictionary = _get_def(item)
	if int(def.get("upkeep", 0)) > 0:
		var level: String = str(item.get("level", "ground"))
		var multiplier: float = RoadGraph.LEVEL_COST[1 if level == "bridge" else 2 if level == "tunnel" else 0]
		rows.append("Each month    " + UiTheme.money(roundi(float(def["upkeep"]) * multiplier)))
	if int(def.get("radius_tiles", 0)) > 0:
		rows.append("Reach    %d tiles" % int(def["radius_tiles"]))
	if int(def.get("jobs", def.get("landmark_jobs", 0))) > 0:
		rows.append("Jobs    %s" % UiTheme.number(int(def.get("jobs", def.get("landmark_jobs", 0)))))
	_info_stats.text = "\n".join(rows)


func _paint_cards() -> void:
	for btn: Button in _cards:
		var words: Node = btn.get_child(0).get_child(1)
		(words.get_child(0) as Label).add_theme_color_override("font_color", UiTheme.MUTED if btn.disabled else UiTheme.TEXT)
		(words.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.MUTED)
		for state: String in ["normal", "disabled", "pressed", "hover", "hover_pressed"]:
			var style: StyleBoxFlat = UiTheme.box(UiTheme.CARD if state != "disabled" else UiTheme.WELL, UiTheme.RADIUS_CARD, 0)
			var lit: bool = btn.button_pressed or state in ["pressed", "hover_pressed"]
			style.border_color = UiTheme.PICKED if lit else (UiTheme.ACCENT if state == "hover" else UiTheme.EDGE)
			style.set_border_width_all(2 if lit else 1)
			btn.add_theme_stylebox_override(state, style)
		if btn.visible and btn.button_pressed:
			_explain(btn)


func _short_lock(item: Dictionary) -> String:
	var reason: String = _lock_reason(item)
	if reason.begins_with("Opens at "):
		return "At " + reason.trim_prefix("Opens at ")
	if reason == "Switched off in City Options":
		return "Disabled"
	# Other requirements can be long; the entire reason remains in the
	# description and the card's tooltip.
	return reason if reason.length() <= 14 else "Locked"


## One consistent row per tool. The scroll container handles smaller windows.
func _fit_cards() -> void:
	if _cards.is_empty() or not is_inside_tree():
		return
	_tray_row.columns = 1
	for btn: Button in _cards:
		btn.custom_minimum_size = Vector2(0, 62.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## How many cards go next to each other (x) and how wide each one is (y) when there is `room` for the whole row.
static func card_layout(count: int, room: float) -> Vector2:
	var rows: int = 1 if count <= CARDS_PER_ROW else 2
	while true:
		var columns: int = maxi(1, ceili(float(count) / float(rows)))
		var width: float = minf(CARD_SIZE.x, floorf((room - float(columns - 1) * CARD_GAP) / float(columns)))
		if width >= MIN_CARD_WIDTH or columns == 1:
			return Vector2(float(columns), maxf(width, MIN_CARD_WIDTH))
		rows += 1
	return Vector2(1.0, CARD_SIZE.x)


func _select_card(btn: Button) -> void:
	for other_v: Variant in _cards.keys():
		(other_v as Button).set_pressed_no_signal(other_v == btn)
	_paint_cards()
	if _tool_controller == null:
		return
	var item: Dictionary = _cards[btn] as Dictionary
	var state: ToolState = _tool_controller.tool_state
	if item.has("panel"):
		btn.set_pressed_no_signal(false)
		_paint_cards()
		if str(item["panel"]) == "jams":
			jams_panel_requested.emit()
		else:
			lines_panel_requested.emit()
		return
	if WalkPaths.KINDS.has(str(item.get("service", ""))):
		state.path_kind = str(item["service"]) # paths are dragged out, not placed one at a time
		_set_mode(ToolState.Mode.PATH)
		return
	if item.has("tool"):
		var tool_id: String = str(item["tool"])
		if tool_id == "roundabout":
			_set_mode(ToolState.Mode.ROUNDABOUT)
		elif tool_id == "footbridge":
			_set_mode(ToolState.Mode.FOOTBRIDGE)
		elif tool_id == "flyover":
			_set_mode(ToolState.Mode.FLYOVER)
		elif tool_id == "reshape":
			_set_mode(ToolState.Mode.RESHAPE)
			_road_options.visible = false
			_tree_options.visible = false
			_reshape_options.visible = true
			_reshape_options.setup(state)
			_options_panel.visible = true
		elif tool_id == "trees":
			_set_mode(ToolState.Mode.PLANT_TREES)
			_road_options.visible = false
			_reshape_options.visible = false
			_rail_options.visible = false
			_zone_options.visible = false
			_tree_options.visible = true
			_tree_options.setup(state)
			_options_panel.visible = true
		elif tool_id == "bus_lane":
			_set_mode(ToolState.Mode.BUS_LANE)
		elif tool_id == "lanes":
			_set_mode(ToolState.Mode.LANES)
		elif tool_id == "trucks":
			_set_mode(ToolState.Mode.TRUCKS)
		elif tool_id == "toll":
			_set_mode(ToolState.Mode.TOLL)
		elif tool_id == "interchange" or tool_id == "cloverleaf" or tool_id == "trumpet":
			state.interchange_kind = tool_id if tool_id != "interchange" else "diamond"
			_set_mode(ToolState.Mode.INTERCHANGE)
		elif tool_id == "flip":
			_set_mode(ToolState.Mode.FLIP)
		elif tool_id.begins_with("junction_"):
			state.junction_control = tool_id.trim_prefix("junction_")
			_set_mode(ToolState.Mode.JUNCTION)
		else:
			_set_mode(ToolState.Mode.RAMP)
		return
	if item.has("transit"):
		state.transit_mode = str(item["transit"])
		state.transit_stops.clear()
		_set_mode(ToolState.Mode.TRANSIT)
		_rail_options.visible = TransitSystem.RAILWAY_MODES.has(state.transit_mode) or state.transit_mode == "railway"
		if _rail_options.visible:
			_rail_options.setup(state)
		_options_panel.visible = _rail_options.visible
		return
	if item.has("road"):
		state.road_type = str(item["road"])
		state.road_level = str(item.get("level", "ground"))
		state.one_way = bool(item.get("one_way", false))
		_set_mode(ToolState.Mode.ROAD)
		_road_options.refresh()
	elif item.has("zone"):
		state.zone_type = int(item["zone"])
		_set_mode(ToolState.Mode.ZONE)
	elif item.has("waterfront"):
		state.waterfront_kind = WATERFRONT_KINDS[str(item["waterfront"])]
		_set_mode(ToolState.Mode.WATERFRONT)
	else:
		_tree_options.visible = false
		if _open_category == "parks":
			_options_panel.visible = false
		state.service_id = str(item["service"])
		var world: SimWorld = _tool_controller.sim_world
		_set_mode(ToolState.Mode.UTILITY if world != null and world.utilities.has_def(state.service_id) else ToolState.Mode.SERVICE)


func _set_mode(mode: ToolState.Mode) -> void:
	if _tool_controller == null:
		return
	_syncing = true
	var same_mode: bool = _tool_controller.tool_state.mode == mode
	_tool_controller.tool_state.set_mode(mode)
	# Selecting a different building of the same tool kind does not emit a
	# mode change. Refresh the existing hint immediately, not on next mouse move.
	if same_mode and mode in [ToolState.Mode.UTILITY, ToolState.Mode.SERVICE]:
		_tool_controller._refresh_highlight()
	_syncing = false


## Escape or a right click puts the tool away; the menu follows.
func _on_mode_changed(new_mode: ToolState.Mode) -> void:
	if not _syncing and new_mode == ToolState.Mode.NONE and _open_category != "select":
		open_category("select")


func _on_milestone(_id: String, _title: String) -> void:
	_refresh_open_tray.call_deferred()


func _refresh_open_tray() -> void:
	var selected: String = ""
	for btn_v: Variant in _cards.keys():
		if (btn_v as Button).button_pressed:
			selected = str((_cards[btn_v] as Dictionary)["label"])
	_fill_tray(ITEMS.get(_open_category, []) as Array)
	for btn_v: Variant in _cards.keys():
		(btn_v as Button).set_pressed_no_signal(str((_cards[btn_v] as Dictionary)["label"]) == selected)
	_paint_cards()


func _get_def(item: Dictionary) -> Dictionary:
	var world: SimWorld = _tool_controller.sim_world if _tool_controller != null else null
	if world == null:
		return {}
	if item.has("road"):
		return world.road_graph.get_road_def(str(item["road"]))
	if item.has("service"):
		var id: String = str(item["service"])
		return world.utilities.get_def(id) if world.utilities.has_def(id) else world.services.get_def(id)
	return {}


func _price_text(item: Dictionary) -> String:
	if item.has("zone"):
		return "Free" if int(item["zone"]) == Zones.Type.NONE else "Free to zone"
	if item.has("price"):
		return str(item["price"])
	if item.has("panel"):
		return ""
	if item.has("transit"):
		var tdef: Dictionary = _tool_controller.sim_world.transit.get_def(str(item["transit"])) if _tool_controller != null else {}
		return "%s/stop" % UiTheme.money(int(tdef.get("stop_cost", 0)))
	var def: Dictionary = _get_def(item)
	if def.is_empty():
		return ""
	if int(def.get("cost", 0)) == 0:
		return "Free gift" if str(item.get("service", "")) == "mayor_house" else "Free"
	var level: String = str(item.get("level", "ground"))
	var multiplier: float = RoadGraph.LEVEL_COST[1 if level == "bridge" else 2 if level == "tunnel" else 0]
	return UiTheme.money(roundi(float(def.get("cost", 0)) * multiplier)) + ("/tile" if item.has("road") or str(item.get("service", "")) in ["power_line", "water_pipe"] else "")


func _detail_text(item: Dictionary) -> String:
	var def: Dictionary = _get_def(item)
	var text: String = str(item["text"])
	if item.has("service") and int(def.get("upkeep", 0)) > 0:
		if str(def.get("kind", "")) in ["power_plant", "water_source"]:
			text += "\nMakes %d" % int(def["capacity"])
		if str(def.get("kind", "")) == "processor":
			var rc: Dictionary = def.get("recipe", {}) as Dictionary
			text += "\n%s" % _recipe_text(rc, int(def.get("capacity", 0)))
	if int(def.get("elderly_places", 0)) > 0:
		text += "\n%d care places" % int(def["elderly_places"])
	if item.has("service") and def.has("materials") and _tool_controller != null:
		text += "\n" + _tool_controller.sim_world.deposits.materials_text(_tool_controller.sim_world, def)
	return text


func _recipe_text(rc: Dictionary, capacity: int) -> String:
	var ins: PackedStringArray = PackedStringArray()
	for k: Variant in (rc.get("in", {}) as Dictionary).keys():
		ins.append("%d %s" % [int((rc["in"] as Dictionary)[k]), str(k)])
	var outs: PackedStringArray = PackedStringArray()
	for k: Variant in (rc.get("out", {}) as Dictionary).keys():
		outs.append("%d %s" % [int((rc["out"] as Dictionary)[k]), str(k)])
	return "Turns %s into %s, up to %d batches a month. It never buys, so feed it from your own mines." % [" + ".join(ins), " + ".join(outs), capacity]


func _lock_reason(item: Dictionary) -> String:
	var world: SimWorld = _tool_controller.sim_world if _tool_controller != null else null
	if world == null:
		return ""
	var key: String = str(item.get("unlock", item.get("road", item.get("service", ""))))
	if item.has("zone"):
		if world.milestones.is_zone_unlocked(int(item["zone"])):
			return ""
		key = ["", "zone_low", "zone_medium", "zone_high"][Zones.density_of(int(item["zone"]))]
	elif key.is_empty():
		var later: int = Beginner.opens_at(world, str(item["label"]))
		return "Opens at %s people" % UiTheme.number(later) if later > 0 else ""
	elif world.milestones.is_unlocked(key):
		return world.special_building_problem(key)
	if world.options.future == "never" and CityOptions.FUTURE_KEYS.has(key):
		return "Switched off in City Options"
	for m: Dictionary in world.milestones.milestones:
		if (m.get("unlocks", []) as Array).has(key):
			return "Opens at %s people" % UiTheme.number(int(m["population"]))
	return "Locked"


## Full unlock explanation for tooltips and the detail column, including rating or mega-project requirements.
func _unlock_details(item: Dictionary) -> String:
	var base: String = _lock_reason(item)
	if base.is_empty() or base == "Switched off in City Options":
		return base
	var def: Dictionary = _get_def(item)
	var extras: PackedStringArray = PackedStringArray()
	var rating_req: int = int(def.get("rating", 0))
	if rating_req > 0 and not base.contains("like you"):
		extras.append("mayor rating %d+" % rating_req)
	var needs_pop: int = int(def.get("needs_people", 0))
	var milestone_pop: int = _unlock_population(item)
	if needs_pop > milestone_pop:
		extras.append("%s people to start" % UiTheme.number(needs_pop))
	if bool(def.get("wonder", false)):
		extras.append("one per region")
	if extras.is_empty():
		return base
	return "%s (%s)" % [base, ", ".join(extras)]
