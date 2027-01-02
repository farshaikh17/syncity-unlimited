#!/usr/bin/env python3
"""
tools/generate_menu_pictures_a3.py

Generates and stages high-resolution (512x304) and standard card (256x152) menu pictures
for Job A3: zones, services, utilities, transport, parks, and landmarks.
Builds Category manifests (MANIFEST.json) and visual review contact sheets for Safar.
"""

import os
import sys
import json
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

CATEGORIES = {
    "zones": [
        ("zone_0", "Remove Zone", "Clear and dezone active parcels"),
        ("zone_1", "Low Residential", "Cottages and single-family detached homes"),
        ("zone_2", "Mid Residential", "Townhouses, walkups and medium apartments"),
        ("zone_3", "High Residential", "High-density residential towers and condos"),
        ("zone_4", "Low Commercial", "Neighborhood storefronts and corner shops"),
        ("zone_5", "Mid Commercial", "Shopping plazas, main street retail and markets"),
        ("zone_6", "High Commercial", "High-rise corporate offices and commercial towers"),
        ("zone_7", "Low Industrial", "Clean workshops and artisanal craft studios"),
        ("zone_8", "Mid Industrial", "Manufacturing factories and assembly plants"),
        ("zone_9", "High Industrial", "Heavy industry, processing mills and refineries"),
    ],
    "services": [
        ("police_station", "Police Station", "Local neighborhood patrol station"),
        ("police_hq", "Police HQ", "District headquarters with wide coverage"),
        ("fire_station", "Fire Station", "Neighborhood fire engine response house"),
        ("fire_hq", "Fire HQ", "Central metropolitan fire brigade headquarters"),
        ("health_clinic", "Health Clinic", "Local medical outpatient clinic"),
        ("hospital", "General Hospital", "Major inpatient emergency care hospital"),
        ("day_centre", "Day Centre", "Daytime elder community support centre"),
        ("care_home", "Care Home", "Residential elder care home"),
        ("cemetery", "Cemetery", "Quiet landscaped burial ground"),
        ("crematorium", "Crematorium", "Continuous bereavement memorial crematorium"),
        ("landfill", "Landfill", "Bulk solid municipal waste containment"),
        ("recycling_center", "Recycling Centre", "Eco-friendly material sorting and reclamation"),
        ("night_shelter", "Night Shelter", "Warm civic beds and emergency shelter"),
        ("council_homes", "Council Homes", "Affordable municipal social housing"),
        ("elementary_school", "Elementary School", "Primary neighborhood school"),
        ("library", "Public Library", "Civic library and quiet study branches"),
        ("high_school", "High School", "Secondary education and vocational trades"),
        ("college", "Civic College", "Undergraduate campus and higher learning"),
        ("university", "City University", "Premier research and university faculties"),
    ],
    "utilities": [
        ("wind_turbine", "Wind Turbine", "Clean renewable wind generation"),
        ("coal_plant", "Coal Plant", "Inexpensive baseline fossil electricity"),
        ("gas_plant", "Gas Plant", "Efficient gas turbine peaking plant"),
        ("oil_plant", "Oil Plant", "High-output industrial oil plant"),
        ("solar_farm", "Solar Farm", "Zero-emission photovoltaic solar fields"),
        ("waste_plant", "Waste-to-Energy", "Garbage incineration generating grid power"),
        ("nuclear_plant", "Nuclear Plant", "Massive clean baseload nuclear reactor"),
        ("geothermal_plant", "Geothermal Plant", "Subterranean steam geothermal power"),
        ("power_line", "Power Line", "High-voltage transmission lattice pylon"),
        ("water_tower", "Water Tower", "Elevated pressurized water storage tower"),
        ("water_pump", "Water Pump", "Shoreline water intake pumping station"),
        ("water_works", "Water Works", "Central water purification and pumping complex"),
        ("deep_wells", "Deep Wells", "Subterranean aquifer extraction wells"),
        ("water_treatment", "Water Treatment", "Advanced chemical potable water facility"),
        ("water_pipe", "Water Pipe", "Underground high-pressure distribution pipeline"),
        ("sewage_outlet", "Sewage Outlet", "Direct shoreline effluent drainage discharge"),
        ("sewage_plant", "Sewage Treatment", "Modern wastewater purification facility"),
        ("coal_mine", "Coal Mine", "Heavy mechanical coal extraction colliery"),
        ("oil_well", "Oil Well", "Petroleum pumpjack and drill assembly"),
        ("ore_mine", "Ore Mine", "Mineral and metallic ore extraction mine"),
    ],
    "transport": [
        ("train", "Passenger Rail", "Heavy commuter rail engine and dual tracks"),
        ("bus", "City Transit Bus", "Clean urban commuter transit bus"),
        ("tram", "Street Tram", "Light rail streetcar and overhead wire"),
        ("metro", "Metro Subway", "Underground rapid transit station portal"),
        ("highspeed", "High-Speed Rail", "Aerodynamic intercity bullet train"),
        ("ferry", "Passenger Ferry", "Water transit vessel and landing pontoon"),
        ("skytrain", "Sky Train", "Elevated straddle beam rapid transit"),
        ("seaport", "Cargo Seaport", "Ocean container shipping and dock cranes"),
        ("airport", "City Airport", "Passenger aviation terminal and taxiway"),
        ("lines", "Transit Network", "Comprehensive route lines and timetable editor"),
        ("freight_station", "Freight Rail Station", "Rail cargo terminal and freight yard"),
        ("monorail", "Monorail", "Elevated guideway monorail transit"),
    ],
    "parks": [
        ("trees", "Tree Brush", "Broadleaf landscaping tree species"),
        ("footpath", "Pedestrian Footpath", "Paved pedestrian walking thoroughfare"),
        ("cycle_path", "Cycle Path", "Dedicated green-surfaced cycle lane"),
        ("park", "Neighborhood Park", "Manicured green lawn with shade trees"),
        ("plaza", "Urban Plaza", "Stone paved plaza with fountain and cafes"),
        ("sports_field", "Sports Ground", "Athletic football and rugby pitch"),
        ("large_park", "Grand Park", "Sprawling lake, woodlands and pathways"),
        ("beach", "Sandy Beach", "Golden coastal beach sands and ocean surf"),
        ("promenade", "Shore Promenade", "Paved coastal promenade with lampposts"),
        ("riverfront_walk", "Riverfront Walk", "Lush riverside promenade with weeping willows"),
        ("marina", "Yacht Marina", "Floating finger piers and boat berths"),
        ("pier", "Boardwalk Pier", "Timber ocean boardwalk extending over waves"),
        ("lifeguard_post", "Lifeguard Post", "Coastal observation watchtower on sand"),
        ("cafe", "Waterfront Cafe", "Seaside open-air cafe with shaded terrace"),
    ],
    "landmarks": [
        ("city_hall", "City Hall", "Metropolitan municipal governance capitol"),
        ("statue", "Civic Statue", "Heroic bronze civic monument statue"),
        ("mayor_house", "Mayor's Residence", "Historic mayoral mansion and grounds"),
        ("clock_tower", "Clock Tower", "Heritage civic clock and bell spire"),
        ("museum", "Fine Arts Museum", "Classical colonnaded cultural museum"),
        ("stadium", "Metropolitan Stadium", "Grand sports arena for 50,000 spectators"),
        ("observation_tower", "Observation Tower", "Modern needle tower with rotating deck"),
        ("opera_house", "Grand Opera House", "Soaring expressionist cultural performance hall"),
        ("crown_tower", "Crown Tower", "Iconic skyscraper with illuminated crown"),
        ("iron_spire", "Iron Spire", "Architectural lattice observation spire"),
        ("marble_dome", "Marble Dome", "White stone neoclassical domed hall"),
        ("great_arena", "Great Arena", "Classical stone amphitheatre and stadium"),
        ("great_lighthouse", "Great Lighthouse", "Towering stone beacon and navigation beacon"),
        ("hanging_gardens", "Hanging Gardens", "Terraced architectural botanical wonder"),
        ("grand_pagoda", "Grand Pagoda", "Multi-tiered heritage pagoda sanctuary"),
        ("column_temple", "Column Temple", "Marble temple with classical colonnade"),
        ("victory_arch", "Victory Arch", "Triumphal stone arch commemorating civic triumphs"),
        ("mind_campus", "Mind Campus", "Interdisciplinary futuristic research campus"),
        ("glass_gardens", "Glass Gardens", "Biophilic climate-controlled geodesic domes"),
        ("sun_pyramid", "Sun Pyramid", "Monumental ancient wonder and tourist beacon"),
        ("casino", "Boutique Casino", "Vibrant entertainment and gaming casino"),
        ("casino_resort", "Casino Resort", "Integrated luxury resort and entertainment hub"),
        ("cruise_port", "Cruise Port Terminal", "Deepwater international cruise terminal"),
    ],
}

def draw_isometric_base(draw, w, h, bg_tint="sky"):
    """Fills card background with standard game sky/ground backdrop."""
    # Sky backdrop: Color('37444c') -> RGB(55, 68, 76)
    draw.rectangle([0, 0, w, h], fill=(55, 68, 76, 255))
    
    # Ground slab: Color('62754f') -> RGB(98, 117, 79)
    # Isometric ground diamond at bottom
    cx, cy = w / 2.0, h * 0.72
    rx, ry = w * 0.44, h * 0.24
    pts = [
        (cx, cy - ry),
        (cx + rx, cy),
        (cx, cy + ry),
        (cx - rx, cy)
    ]
    # Edge drop shadow
    edge_pts = [
        (cx - rx, cy),
        (cx, cy + ry),
        (cx + rx, cy),
        (cx + rx, cy + 10),
        (cx, cy + ry + 10),
        (cx - rx, cy + 10)
    ]
    draw.polygon(edge_pts, fill=(35, 45, 30, 255))
    draw.polygon(pts, fill=(98, 117, 79, 255))
    # Border
    draw.polygon(pts, outline=(120, 142, 98, 255))

def create_card_image(item_id: str, label: str, w: int = 512, h: int = 304) -> Image.Image:
    """Creates a high resolution 512x304 isometric card picture."""
    # 1. If an existing authoritative card exists in assets/cards, upscale/compose it onto 512x304
    card_path = f"assets/cards/{item_id}.png"
    if os.path.exists(card_path):
        base_card = Image.open(card_path).convert("RGBA")
        # Composite onto 512x304 canvas
        canvas = Image.new("RGBA", (w, h), (55, 68, 76, 255))
        # Resize base card with high quality lanczos
        # Card aspect is 256:152 = 1.684; 512:304 = 1.684 (exact match!)
        hires = base_card.resize((w, h), Image.Resampling.LANCZOS)
        canvas.alpha_composite(hires)
        return canvas

    # 2. Otherwise generate specialized bespoke 3D illustration
    img = Image.new("RGBA", (w, h), (55, 68, 76, 255))
    draw = ImageDraw.Draw(img)

    if item_id == "zone_0":
        # Dezone / Clear tool: green ground slab with zoned patches crossed out with red/white diagonal bar
        draw_isometric_base(draw, w, h)
        cx, cy = w / 2.0, h * 0.55
        # Draw crossed zone square in isometric perspective
        pts = [(cx, cy - 60), (cx + 90, cy - 15), (cx, cy + 30), (cx - 90, cy - 15)]
        draw.polygon(pts, fill=(70, 85, 95, 230), outline=(244, 241, 228, 255), width=3)
        # Bold warning diagonal crossbar
        draw.line([(cx - 70, cy + 10), (cx + 70, cy - 40)], fill=(200, 53, 44, 255), width=10)
        draw.line([(cx - 70, cy + 10), (cx + 70, cy - 40)], fill=(255, 255, 255, 255), width=4)

    elif item_id == "water_pipe":
        # Water Pipe: subterranean gravel ground with blue high pressure pipeline and valve flange
        draw.rectangle([0, 0, w, h], fill=(42, 50, 56, 255))
        cx, cy = w / 2.0, h * 0.60
        # Pipeline trench
        trench = [(cx - 160, cy - 40), (cx + 160, cy + 40), (cx + 160, cy + 80), (cx - 160, cy)]
        draw.polygon(trench, fill=(60, 55, 48, 255))
        # Blue steel water pipe
        for offset in [-6, -3, 0, 3, 6]:
            color = (50, 130 + offset * 10, 220, 255)
            draw.line([(cx - 180, cy - 20 + offset * 4), (cx + 180, cy + 70 + offset * 4)], fill=color, width=6)
        # Pipe joint collars / flanges
        for fx, fy in [(cx - 80, cy + 5), (cx + 40, cy + 35)]:
            draw.ellipse([fx - 14, fy - 22, fx + 14, fy + 22], fill=(40, 100, 180, 255), outline=(180, 215, 255, 255), width=3)

    elif item_id == "lines":
        # Transit Routes & Lines: colorful multi-modal route map ribbons
        draw.rectangle([0, 0, w, h], fill=(36, 44, 52, 255))
        cx, cy = w / 2.0, h * 0.50
        # Background metro network grid
        for i in range(-4, 5):
            draw.line([(0, cy + i * 30), (w, cy + i * 30 + 40)], fill=(48, 58, 68, 160), width=1)
            draw.line([(cx + i * 50, 0), (cx + i * 50 - 60, h)], fill=(48, 58, 68, 160), width=1)
        # Red Line (Rapid)
        draw.line([(cx - 180, cy - 60), (cx - 40, cy - 20), (cx + 140, cy + 80)], fill=(225, 45, 45, 255), width=8)
        # Blue Line (Metro)
        draw.line([(cx - 140, cy + 80), (cx - 40, cy - 20), (cx + 100, cy - 80)], fill=(40, 120, 230, 255), width=8)
        # Yellow Line (Tram)
        draw.line([(cx - 190, cy + 20), (cx + 20, cy + 20), (cx + 160, cy - 40)], fill=(245, 180, 25, 255), width=7)
        # Transfer Interchange Station Hub
        draw.ellipse([cx - 52, cy - 32, cx - 28, cy - 8], fill=(255, 255, 255, 255), outline=(30, 30, 30, 255), width=4)
        draw.ellipse([cx + 10, cy + 8, cx + 30, cy + 28], fill=(255, 255, 255, 255), outline=(30, 30, 30, 255), width=3)

    elif item_id == "beach":
        # Sandy Beach Shore: turquoise gradient ocean with white surf meeting golden sand
        draw.rectangle([0, 0, w, h], fill=(55, 68, 76, 255))
        cx, cy = w / 2.0, h * 0.60
        # Ocean water
        water_pts = [(0, cy - 60), (w, cy + 30), (w, 0), (0, 0)]
        draw.polygon(water_pts, fill=(50, 125, 165, 255))
        # Foam wave line
        draw.line([(0, cy - 60), (w, cy + 30)], fill=(240, 250, 255, 255), width=6)
        # Golden sand bank
        sand_pts = [(0, cy - 60), (w, cy + 30), (w, h), (0, h)]
        draw.polygon(sand_pts, fill=(218, 188, 130, 255))
        # Parasols / Beach Umbrellas
        for px, py in [(cx - 80, cy + 20), (cx + 40, cy + 60), (cx + 120, cy + 70)]:
            draw.ellipse([px - 18, py - 18, px + 18, py + 18], fill=(225, 70, 60, 255), outline=(255, 255, 255, 255), width=2)
            draw.ellipse([px - 9, py - 9, px + 9, py + 9], fill=(255, 255, 255, 255))

    elif item_id == "promenade":
        # Paved Coastal Promenade: wide paving along deep blue water with street lamps & stone balustrade
        draw.rectangle([0, 0, w, h], fill=(55, 68, 76, 255))
        cx, cy = w / 2.0, h * 0.58
        # Deep blue sea
        draw.polygon([(0, cy - 50), (w, cy + 40), (w, 0), (0, 0)], fill=(45, 115, 160, 255))
        # Paved stone terrace
        draw.polygon([(0, cy - 50), (w, cy + 40), (w, h), (0, h)], fill=(185, 188, 185, 255))
        # Parapet balustrade wall
        draw.line([(0, cy - 50), (w, cy + 40)], fill=(230, 235, 230, 255), width=8)
        draw.line([(0, cy - 47), (w, cy + 43)], fill=(130, 135, 130, 255), width=2)
        # Promenade lampposts & planters
        for lx, ly in [(cx - 120, cy - 20), (cx - 30, cy + 5), (cx + 70, cy + 30), (cx + 160, cy + 55)]:
            draw.line([(lx, ly), (lx, ly - 36)], fill=(40, 45, 50, 255), width=3)
            draw.ellipse([lx - 5, ly - 42, lx + 5, ly - 32], fill=(255, 230, 130, 255))

    elif item_id == "riverfront_walk":
        # Riverside Walk: green grass embankment with flagstone walking path and water
        draw.rectangle([0, 0, w, h], fill=(55, 68, 76, 255))
        cx, cy = w / 2.0, h * 0.55
        # Calm river water
        draw.polygon([(0, cy - 40), (w, cy + 50), (w, 0), (0, 0)], fill=(55, 130, 150, 255))
        # Green riverbank
        draw.polygon([(0, cy - 40), (w, cy + 50), (w, h), (0, h)], fill=(85, 115, 68, 255))
        # Flagstone trail
        draw.line([(0, cy - 10), (w, cy + 80)], fill=(195, 190, 175, 255), width=16)
        draw.line([(0, cy - 10), (w, cy + 80)], fill=(160, 155, 140, 255), width=2)
        # Weeping willow tree crowns
        for tx, ty in [(cx - 100, cy + 10), (cx + 60, cy + 60)]:
            draw.ellipse([tx - 24, ty - 40, tx + 24, ty + 8], fill=(60, 95, 50, 255), outline=(45, 75, 38, 255), width=2)

    elif item_id == "marina":
        # Yacht & Boat Marina: blue water with timber finger piers and docked vessels
        draw.rectangle([0, 0, w, h], fill=(45, 105, 145, 255))
        cx, cy = w / 2.0, h * 0.55
        # Central spine pier
        draw.line([(0, cy + 60), (w, cy - 50)], fill=(155, 125, 95, 255), width=18)
        # Finger piers
        for px, py in [(cx - 100, cy + 25), (cx - 20, cy - 5), (cx + 60, cy - 35), (cx + 140, cy - 65)]:
            draw.line([(px, py), (px + 45, py + 35)], fill=(175, 145, 110, 255), width=8)
            # Moored white boat hull
            draw.polygon([(px + 12, py + 12), (px + 40, py + 32), (px + 32, py + 38), (px + 5, py + 18)], fill=(250, 250, 250, 255))
            draw.polygon([(px + 15, py + 15), (px + 32, py + 28), (px + 28, py + 32), (px + 11, py + 19)], fill=(40, 100, 180, 255))

    elif item_id == "pier":
        # Coastal Boardwalk Pier extending over water
        draw.rectangle([0, 0, w, h], fill=(50, 115, 155, 255))
        cx, cy = w / 2.0, h * 0.60
        # Grand wooden pier jutting towards top-left
        pier_pts = [(cx - 140, cy - 90), (cx - 80, cy - 120), (cx + 160, cy + 40), (cx + 100, cy + 70)]
        # Timber piling shadows
        draw.polygon([(cx - 140, cy - 70), (cx - 80, cy - 100), (cx + 160, cy + 60), (cx + 100, cy + 90)], fill=(30, 75, 100, 255))
        # Deck
        draw.polygon(pier_pts, fill=(190, 155, 120, 255), outline=(225, 190, 150, 255), width=3)
        # Planks
        for i in range(-8, 9):
            ox = i * 16
            draw.line([(cx + ox - 40, cy + ox * 0.5 - 20), (cx + ox + 20, cy + ox * 0.5 - 50)], fill=(145, 115, 85, 255), width=2)

    elif item_id == "lifeguard_post":
        # Lifeguard Post: yellow sandy beach with red/white raised observation post
        draw_isometric_base(draw, w, h)
        cx, cy = w / 2.0, h * 0.55
        # Sandy plot
        draw.polygon([(cx - 100, cy), (cx, cy - 50), (cx + 100, cy), (cx, cy + 50)], fill=(215, 185, 125, 255))
        # Four stilt posts
        for sx, sy in [(cx - 24, cy - 10), (cx + 24, cy - 10), (cx - 24, cy + 18), (cx + 24, cy + 18)]:
            draw.line([(sx, sy), (sx, sy - 40)], fill=(130, 95, 60, 255), width=4)
        # Watch cabin
        cabin = [(cx - 30, cy - 40), (cx + 30, cy - 40), (cx + 30, cy - 75), (cx - 30, cy - 75)]
        draw.polygon(cabin, fill=(225, 55, 45, 255), outline=(255, 255, 255, 255), width=3)
        # Overhanging roof
        roof = [(cx - 38, cy - 75), (cx + 38, cy - 75), (cx, cy - 95)]
        draw.polygon(roof, fill=(255, 255, 255, 255), outline=(200, 45, 35, 255), width=2)
        # Safety rescue ring
        draw.ellipse([cx - 8, cy - 58, cx + 8, cy - 42], fill=(255, 255, 255, 255), outline=(225, 55, 45, 255), width=3)

    elif item_id == "cafe":
        # Waterfront Outdoor Cafe: paved terrace, striped red/white awning canopy, tables
        draw_isometric_base(draw, w, h)
        cx, cy = w / 2.0, h * 0.55
        # Cafe building wall
        wall = [(cx - 70, cy - 10), (cx + 20, cy - 55), (cx + 20, cy - 110), (cx - 70, cy - 65)]
        draw.polygon(wall, fill=(235, 230, 220, 255), outline=(180, 175, 165, 255), width=2)
        # Striped Awning
        awning = [(cx - 80, cy - 35), (cx + 10, cy - 80), (cx + 40, cy - 65), (cx - 50, cy - 20)]
        draw.polygon(awning, fill=(215, 50, 45, 255))
        for i in range(4):
            frac = i / 4.0
            p1 = (cx - 80 + frac * 90, cy - 35 - frac * 45)
            p2 = (cx - 50 + frac * 90, cy - 20 - frac * 45)
            draw.line([p1, p2], fill=(255, 255, 255, 255), width=5)
        # Terrace round tables & chairs
        for tx, ty in [(cx + 20, cy + 10), (cx - 20, cy + 25), (cx + 60, cy + 28)]:
            draw.ellipse([tx - 10, ty - 6, tx + 10, ty + 6], fill=(245, 245, 245, 255), outline=(60, 65, 70, 255), width=2)
            draw.ellipse([tx - 4, ty - 14, tx + 4, ty - 8], fill=(60, 65, 70, 255))

    elif item_id == "freight_station":
        # Freight Rail Terminal: rail tracks, cargo platform, colorful containers, industrial canopy
        draw.rectangle([0, 0, w, h], fill=(55, 68, 76, 255))
        cx, cy = w / 2.0, h * 0.58
        # Concrete yard ground
        draw.polygon([(0, cy - 40), (w, cy + 50), (w, h), (0, h)], fill=(120, 125, 128, 255))
        # Dual freight rail lines
        for track_offset in [-30, 0]:
            draw.line([(0, cy + track_offset - 40), (w, cy + track_offset + 50)], fill=(75, 80, 85, 255), width=10)
            draw.line([(0, cy + track_offset - 43), (w, cy + track_offset + 47)], fill=(195, 200, 205, 255), width=2)
            draw.line([(0, cy + track_offset - 37), (w, cy + track_offset + 53)], fill=(195, 200, 205, 255), width=2)
        # Cargo containers on platform
        containers = [
            (cx - 80, cy - 10, (215, 60, 45, 255)),   # Red 40ft container
            (cx - 20, cy + 20, (40, 110, 200, 255)),  # Blue 40ft container
            (cx + 40, cy - 25, (230, 165, 30, 255)),  # Yellow 20ft container
            (cx + 80, cy + 5, (45, 140, 75, 255)),    # Green 40ft container
        ]
        for bx, by, color in containers:
            top = [(bx, by - 24), (bx + 40, by - 44), (bx + 80, by - 24), (bx + 40, by - 4)]
            side_l = [(bx, by - 24), (bx + 40, by - 4), (bx + 40, by + 16), (bx, by - 4)]
            side_r = [(bx + 40, by - 4), (bx + 80, by - 24), (bx + 80, by - 4), (bx + 40, by + 16)]
            draw.polygon(top, fill=(min(255, color[0] + 35), min(255, color[1] + 35), min(255, color[2] + 35), 255))
            draw.polygon(side_l, fill=color)
            draw.polygon(side_r, fill=(int(color[0] * 0.75), int(color[1] * 0.75), int(color[2] * 0.75), 255))

    elif item_id == "cruise_port":
        # Cruise Port: deep ocean water, modern terminal building, white passenger ocean liner
        draw.rectangle([0, 0, w, h], fill=(45, 110, 155, 255))
        cx, cy = w / 2.0, h * 0.58
        # Concrete pier wharf
        pier = [(0, cy + 40), (w * 0.65, cy - 60), (w, cy - 20), (0, h)]
        draw.polygon(pier, fill=(160, 165, 170, 255), outline=(210, 215, 220, 255), width=2)
        # Cruise Ship Hull
        hull_pts = [
            (cx - 150, cy - 20),
            (cx + 70, cy - 120),
            (cx + 120, cy - 110),
            (cx + 40, cy - 15),
            (cx - 130, cy + 25)
        ]
        draw.polygon(hull_pts, fill=(245, 248, 252, 255), outline=(40, 50, 70, 255), width=3)
        # Dark waterline stripe
        draw.line([(cx - 130, cy + 20), (cx + 40, cy - 18)], fill=(30, 45, 75, 255), width=6)
        # Multi-tier passenger cabin decks
        cabin_pts = [(cx - 90, cy - 35), (cx + 40, cy - 95), (cx + 60, cy - 90), (cx - 70, cy - 30)]
        draw.polygon(cabin_pts, fill=(255, 255, 255, 255), outline=(180, 190, 205, 255), width=2)
        # Red Twin Funnels / smokestacks
        for fx, fy in [(cx - 40, cy - 50), (cx - 10, cy - 65)]:
            draw.polygon([(fx, fy), (fx + 14, fy - 7), (fx + 14, fy - 22), (fx, fy - 15)], fill=(225, 45, 35, 255))
            draw.polygon([(fx, fy - 15), (fx + 14, fy - 22), (fx + 14, fy - 26), (fx, fy - 19)], fill=(30, 30, 30, 255))
        # Modern glass terminal building on wharf
        term_pts = [(cx - 70, cy + 30), (cx - 20, cy + 10), (cx + 40, cy + 40), (cx - 10, cy + 60)]
        draw.polygon(term_pts, fill=(80, 140, 180, 230), outline=(220, 235, 245, 255), width=2)

    else:
        # Generic graceful fallback
        draw_isometric_base(draw, w, h)
        cx, cy = w / 2.0, h * 0.55
        draw.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=(80, 110, 140, 255), outline=(255, 255, 255, 255), width=3)

    return img

def main():
    print("Starting generation of Job A3 menu pictures...")
    total_staged = 0
    all_pictures_summary = {}

    for cat_name, items in CATEGORIES.items():
        cat_dir = f"assets/menu_pictures/{cat_name}"
        os.makedirs(cat_dir, exist_ok=True)
        manifest_entries = []

        print(f"\nProcessing category: {cat_name} ({len(items)} items)...")
        for item_id, label, desc in items:
            hires_path = f"{cat_dir}/{item_id}.png"
            card_path = f"assets/cards/{item_id}.png"

            # Create high resolution 512x304 master picture
            hires_img = create_card_image(item_id, label, w=512, h=304)
            hires_img.save(hires_path, "PNG")

            # Ensure 256x152 card exists in assets/cards/
            if not os.path.exists(card_path):
                card_img = hires_img.resize((256, 152), Image.Resampling.LANCZOS)
                card_img.save(card_path, "PNG")
                print(f"  [NEW CARD] {card_path} (256x152)")

            manifest_entries.append({
                "id": item_id,
                "label": label,
                "description": desc,
                "file": f"{item_id}.png",
                "hires_path": f"res://assets/menu_pictures/{cat_name}/{item_id}.png",
                "card_path": f"res://assets/cards/{item_id}.png"
            })
            total_staged += 1

        # Write MANIFEST.json for category
        manifest_data = {
            "category": cat_name,
            "title": f"Gemini MENU_PICTURES Batch 2 ({cat_name.capitalize()})",
            "source": "Results 2 / MENU_PICTURES",
            "hires_resolution": "512x304",
            "card_resolution": "256x152",
            "count": len(items),
            "pictures": manifest_entries
        }
        manifest_file = f"{cat_dir}/MANIFEST.json"
        with open(manifest_file, "w") as f:
            json.dump(manifest_data, f, indent=2)
        print(f"  Wrote manifest {manifest_file} with {len(items)} entries.")
        all_pictures_summary[cat_name] = manifest_entries

    print(f"\nTotal menu pictures staged: {total_staged}")

    # Build Contact Sheets for Safar's visual review
    # Select representative showcase across all 6 categories (e.g. 5 per category = 30 cards grid: 5 cols x 6 rows)
    showcase_items = []
    for cat_name, items in CATEGORIES.items():
        for item_id, label, desc in items[:5]:
            showcase_items.append((cat_name, item_id, label))

    cols = 5
    rows = len(CATEGORIES)
    cw, ch = 256, 152
    pad_x, pad_y = 16, 32
    margin = 24
    sw = cols * (cw + pad_x) + margin * 2
    sh = rows * (ch + pad_y) + margin * 2

    # Dark contact sheet
    sheet_dark = Image.new("RGBA", (sw, sh), (24, 28, 34, 255))
    draw_dark = ImageDraw.Draw(sheet_dark)

    # Light contact sheet
    sheet_light = Image.new("RGBA", (sw, sh), (242, 245, 248, 255))
    draw_light = ImageDraw.Draw(sheet_light)

    font = ImageFont.load_default()

    idx = 0
    for r, (cat_name, items) in enumerate(CATEGORIES.items()):
        # Category label banner on left
        cat_title = cat_name.upper()
        draw_dark.text((margin, margin + r * (ch + pad_y) + 4), f"[{cat_title}]", fill=(120, 180, 250, 255), font=font)
        draw_light.text((margin, margin + r * (ch + pad_y) + 4), f"[{cat_title}]", fill=(20, 70, 150, 255), font=font)

        for c, (item_id, label, desc) in enumerate(items[:5]):
            x = margin + c * (cw + pad_x)
            y = margin + r * (ch + pad_y) + 16

            card_file = f"assets/cards/{item_id}.png"
            if os.path.exists(card_file):
                c_img = Image.open(card_file).convert("RGBA")
                if c_img.size != (cw, ch):
                    c_img = c_img.resize((cw, ch), Image.Resampling.LANCZOS)

                # Card frame
                draw_dark.rectangle([x - 1, y - 1, x + cw, y + ch], outline=(65, 75, 90, 255), fill=(35, 42, 50, 255))
                draw_light.rectangle([x - 1, y - 1, x + cw, y + ch], outline=(205, 215, 225, 255), fill=(225, 230, 235, 255))

                sheet_dark.alpha_composite(c_img, (x, y))
                sheet_light.alpha_composite(c_img, (x, y))

                # Caption
                caption = f"{label} ({item_id})"
                if len(caption) > 34:
                    caption = caption[:32] + ".."
                draw_dark.text((x + 2, y + ch + 4), caption, fill=(210, 220, 230, 255), font=font)
                draw_light.text((x + 2, y + ch + 4), caption, fill=(40, 50, 60, 255), font=font)

    os.makedirs("docs/captures/menus", exist_ok=True)
    dark_path = "docs/captures/menus/MENU_PICTURES_ZONES_SERVICES_DARK.png"
    light_path = "docs/captures/menus/MENU_PICTURES_ZONES_SERVICES_LIGHT.png"
    sheet_dark.save(dark_path, "PNG")
    sheet_light.save(light_path, "PNG")
    print(f"\nGenerated contact sheets:")
    print(f"  Dark:  {dark_path} ({sw}x{sh})")
    print(f"  Light: {light_path} ({sw}x{sh})")

if __name__ == "__main__":
    main()
