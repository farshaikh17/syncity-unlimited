#!/usr/bin/env python3
"""Connects new models to the game without any AI.

    python3 tools/model_import/import_models.py --source <checkout of drive/models> --repo <this repo> [--dry-run]

What it does, in order:
  1. Looks in the source for models (<id>_near.glb, <id>_mid.glb, <id>_far.glb) that the repo does not have yet.
  2. Leaves out what is not approved (not_approved.txt), what is connected by hand (handled_by_hand.txt) and what is broken
     or the wrong size, and says why in plain English.
  3. Copies the files in, and adds what the game needs:
       homes, shops, industry : the description file (<id>.model.json), see docs/MODEL-CATALOGUE.md
       parks, sports, civic, services, power and water buildings : an entry in data/imported/services.json or
       data/imported/utilities.json (cost, size, upkeep from a similar building), which the game draws from the model
       and puts on a build menu (see game/model_defs.gd)
       bridges, tunnels, containers and the like : the files only; the game code that uses them picks them up by name
  4. Writes docs/MODEL-IMPORT-REPORT.md.
Services and landmarks are never registered as homes or shops. Running it twice changes nothing the second time.
Afterwards, run tools/check_models.gd in Godot; tools/model_import/prune_refused.py takes out what Godot refuses.
"""
import argparse
import fnmatch
import json
import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_info import GlbError, read_glb  # noqa: E402
from approval import ApprovalGate  # noqa: E402

TILE = 8.0
OWNER = os.path.join("assets", "models", "owner")
BUILDING_FOLDERS = ["homes", "shops", "industry", "parks", "services", "street_items"]
ZONE_FOLDERS = {"homes": "homes", "shops": "shops", "industry": "industry"}
# The limits in data/owner_buildings.json ("catalogue").
MAX_NEAR_TRIS = 60000
MAX_FAR_TRIS = 2000

# Names that are services or landmarks whatever folder they sit in: never a home or a shop.
LANDMARK_NAME = re.compile(r"^(sc\d+_|l4_|l5_|b6_|b7_|x2_|x6_|x8_|x14_|x22_|utility_|g2_|b12_|wind_turbine|softball)")
PIECES = re.compile(r"(_kit$|_pieces|_growth$|_growth_steps_|^construction_|^damaged_|^night_)")

TEXTS = {
    "police_station": "Keeps crime down nearby.",
    "fire_station": "Puts out fires nearby.",
    "fire_hq": "More engines, longer reach.",
    "health_clinic": "Keeps the area healthy.",
    "hospital": "Beds for the seriously ill.",
    "care_home": "Residential care for older residents.",
    "day_centre": "Daytime care and company.",
    "library": "Learning for everyone nearby.",
    "high_school": "Prepares for better jobs.",
    "recycling_center": "Takes rubbish without the smell.",
    "landfill": "Takes rubbish. Smells badly.",
    "sports_field": "Loved by families.",
    "plaza": "A pleasant place to sit. Good by shops.",
    "museum": "A sight for visitors, and learning for the city.",
    "clock_tower": "A landmark people like to live near.",
    "visitor_centre": "A public building that brings visitors.",
    "coal_plant": "Cheap power, with smoke.",
    "gas_plant": "Strong power, less smoke.",
    "oil_plant": "Strong, smoky and costly to run.",
    "nuclear_plant": "Clean power for a huge city.",
    "geothermal_plant": "Clean steady power from hot ground.",
    "solar_farm": "Clean. Needs a lot of room.",
    "wind_turbine": "Clean power when the wind blows.",
    "waste_plant": "Burns rubbish to make power.",
    "water_tower": "Water that works anywhere.",
    "water_works": "Supplies a city. Build at the shore.",
    "water_treatment": "Cleans dirty tap water.",
    "water_pump": "Much more water. Build at the shore.",
    "coal_mine": "Digs coal to sell. Build on a coal deposit.",
    "ore_mine": "Digs ore to sell. Build on an ore deposit.",
    "oil_well": "Pumps oil. Build on an oil deposit.",
}

# (regex on the id, where, template building in the game, build menu). First match wins.
SERVICE_RULES = [
    (r"coal_power|coal_plant", "utilities", "coal_plant", "power"),
    (r"gas_power", "utilities", "gas_plant", "power"),
    (r"oil_power", "utilities", "oil_plant", "power"),
    (r"nuclear", "utilities", "nuclear_plant", "power"),
    (r"geothermal|tidal", "utilities", "geothermal_plant", "power"),
    (r"solar", "utilities", "solar_farm", "power"),
    (r"wind", "utilities", "wind_turbine", "power"),
    (r"incinerator", "utilities", "waste_plant", "power"),
    (r"water_tower", "utilities", "water_tower", "water"),
    (r"water_treatment", "utilities", "water_treatment", "water"),
    (r"desalination", "utilities", "water_works", "water"),
    (r"water_pump", "utilities", "water_pump", "water"),
    (r"refinery", "utilities", "fuel_refinery", "industry"),
    (r"megaport|salvage|logistics", "services", "trade_depot", "special"),
    (r"coal_mine", "utilities", "coal_mine", "special"),
    (r"iron_mine|ore_mine|quarry", "utilities", "ore_mine", "special"),
    (r"oil_well", "utilities", "oil_well", "special"),
    (r"recycling", "services", "recycling_center", "services"),
    (r"garbage_dump|landfill", "services", "landfill", "services"),
    (r"police|jail|cell_block", "services", "police_station", "services"),
    (r"emergency_operations", "services", "fire_hq", "services"),
    (r"fire_", "services", "fire_station", "services"),
    (r"hospital", "services", "hospital", "services"),
    (r"clinic", "services", "health_clinic", "services"),
    (r"old_age_home", "services", "care_home", "services"),
    (r"day_care|orphanage|animal_shelter", "services", "day_centre", "services"),
    (r"library", "services", "library", "schools"),
    (r"school|academy|vocational", "services", "high_school", "schools"),
    (r"museum|gallery|heritage|market_hall|culinary", "services", "museum", "rewards"),
    (r"meditation_garden", "services", "plaza", "parks"),
    (r"b6_|temple|mosque|church|cathedral|gurdwara|synagogue", "services", "clock_tower", "rewards"),
    (r"x8_", "services", "museum", "future"),
    (r"town_hall|courthouse|post_office|community_hall|convention|stock_exchange|bullion|broadcast|radio_tower|data_center|data_vault|"
     r"ev_supercharging|drone_parcel|robotics|pharmaceutical|carbon_capture|geothermal_experimental", "services", "visitor_centre", "rewards"),
]
PARK_RULES = [
    (r"sports|arena|rowing|softball|ground|court|pool|field", "sports_field", "parks"),
    (r"garden|pavilion|peace", "plaza", "parks"),
    (r"aquarium|planetarium|conservatory|palace|observatory|museum", "museum", "rewards"),
    (r"", "clock_tower", "rewards"),
]
# Not registered, with the reason the owner gets to read.
SKIP_RULES = [
    (r"hydro|dam$", "the game has no hydro-power building yet (dams are a separate feature), so there is nothing to connect it to"),
    (r"substation", "the game has no substation building, so there is nothing to connect it to"),
    (r"depot|airport|helipad|runway|gondola|cable_car", "it is a transport building: it needs the transport code (stops, lines), which a data entry cannot give it"),
    (r"_kit$|_pieces", "it is a kit of pieces for another feature, not a building to place"),
]


def title(model_id):
    s = re.sub(r"^(sc\d+_|l\d+_\d+_(civic_)?|b\d+_|x\d+_|w\d+_|v\d+_|g\d+_)", "", model_id)
    s = re.sub(r"_(v\d+|redo|sample)$", "", s)
    s = re.sub(r"_v\d+_redo$", "", s)
    return " ".join(w.capitalize() for w in s.split("_") if w)


def load_patterns(path):
    out = []
    if not os.path.exists(path):
        return out
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        pat, _, why = line.partition("#")
        out.append((pat.strip(), why.strip()))
    return out


def ids_in_tree(root):
    found = {}
    for dp, _dn, files in os.walk(root):
        for f in files:
            if f.endswith("_near.glb"):
                found[f[: -len("_near.glb")]] = dp
    return found


def read_json(path, default):
    if not os.path.exists(path):
        return default
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def dump_defs(path, defs):
    with open(path, "w", encoding="utf-8") as f:
        f.write("{\n")
        items = list(defs.items())
        for i, (k, v) in enumerate(items):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(v), "," if i < len(items) - 1 else ""))
        f.write("}\n")


def footprint(size):
    return [max(1, min(12, int(-(-(size[0] / TILE - 0.15) // 1)))), max(1, min(12, int(-(-(size[2] / TILE - 0.15) // 1))))]


def check_files(src_dir, model_id):
    """Returns (info, reason). reason is "" when the model can be used."""
    near, far = [os.path.join(src_dir, "%s_%s.glb" % (model_id, lv)) for lv in ("near", "far")]
    if not os.path.exists(far):
        return None, "the far file (%s_far.glb) is missing" % model_id
    mid = os.path.join(src_dir, "%s_mid.glb" % model_id)
    try:
        n = read_glb(near)
    except (GlbError, ValueError, TypeError, KeyError, IndexError, OverflowError, RecursionError) as e:
        return None, "the near file: %s" % e
    try:
        f = read_glb(far)
    except (GlbError, ValueError, TypeError, KeyError, IndexError, OverflowError, RecursionError) as e:
        return None, "the far file: %s" % e
    if os.path.exists(mid):
        try:
            read_glb(mid)
        except (GlbError, ValueError, TypeError, KeyError, IndexError, OverflowError, RecursionError) as e:
            return None, "the middle file: %s" % e
    if n["triangles"] > MAX_NEAR_TRIS:
        return None, "the near file has %d triangles, too heavy to draw (limit %d)" % (n["triangles"], MAX_NEAR_TRIS)
    if f["triangles"] > MAX_FAR_TRIS:
        return None, "the far file has %d triangles; it has to be a simple box (limit %d)" % (f["triangles"], MAX_FAR_TRIS)
    sx, sy, sz = f["size"]
    if min(sx, sz) < 1.0 or sy < 1.0 or max(sx, sz) > 200.0 or sy > 500.0:
        return None, "it is %.1f x %.1f x %.1f m, which is the wrong size: it has to be exported in metres" % (sx, sy, sz)
    nx, ny, nz = n["size"]
    if max(nx, sx) > 2.2 * max(1.0, min(nx, sx)) or max(nz, sz) > 2.2 * max(1.0, min(nz, sz)):
        return None, "the near file (%.0f x %.0f m) and the far file (%.0f x %.0f m) are not the same size" % (nx, nz, sx, sz)
    return {"size": f["size"], "near_tris": n["triangles"], "far_tris": f["triangles"], "has_mid": os.path.exists(mid)}, ""


def zone_description(folder, model_id, size):
    """A starting description for a zone model that came without one."""
    low = model_id.lower()
    if folder == "homes":
        density = 3 if re.search(r"tower|flats|apartment|high_rise|block|tenement", low) else (2 if re.search(r"terrace|row|duplex|six_family|town", low) else 1)
        wealth = 3 if re.search(r"luxury|mansion|villa|estate|penthouse", low) else (1 if re.search(r"cheap|cottage|council|slum|hut", low) else 2)
        return {"type": "homes", "density": density, "wealth": wealth}
    if folder == "shops":
        density = 1 if re.search(r"kiosk|stall|bakery|cafe|corner|small", low) else (3 if re.search(r"tower|mall|office|supermarket|department", low) else 2)
        return {"type": "shops", "density": density, "wealth": 2}
    density = 3 if re.search(r"steel|chemical|cement|refinery|shipyard|power|mega", low) else (1 if re.search(r"farm|field|barn|workshop|shed|grove|garden", low) else 2)
    return {"type": "industry", "density": density, "wealth": 1}


def description_problem(desc):
    """The same rules as game/model_catalogue.gd, in short. Godot checks again afterwards."""
    if not isinstance(desc, dict):
        return "the description is not a JSON object"
    rows = desc["rows"] if "rows" in desc else [desc]
    if not isinstance(rows, list) or not rows:
        return "the description has an empty list of rows"
    known = {"type", "density", "wealth", "weight", "corner", "height", "size", "kinds", "order"}
    for r in rows:
        if not isinstance(r, dict) or "type" not in r or "density" not in r:
            return "the description needs \"type\" and \"density\""
        if set(r) - known:
            return "the description uses unknown words: %s" % ", ".join(sorted(set(r) - known))
        for t in (r["type"] if isinstance(r["type"], list) else [r["type"]]):
            if t not in ("homes", "shops", "industry"):
                return "the description's \"type\" must be homes, shops or industry"
    return ""


def scaled(template, new_id, name, size_tiles, model_id, menu, text, folder, like):
    t = json.loads(json.dumps(template))
    area = size_tiles[0] * size_tiles[1]
    base_area = max(1, int(template.get("size", [2, 2])[0]) * int(template.get("size", [2, 2])[1]))
    k = max(0.6, min(3.0, area / base_area))
    for key in ("cost", "upkeep"):
        if key in t:
            t[key] = int(round(t[key] * k, -1 if t[key] * k >= 100 else 0))
    if t.get("kind") in ("power_plant", "water_source", "extractor") and "capacity" in t:
        t["capacity"] = int(round(t["capacity"] * k))
    if "capacity" in t and "category" in t and t["category"] in ("police", "fire", "health", "education"):
        t["capacity"] = int(round(t["capacity"] * k))
    for key in ("once", "population"):
        t.pop(key, None)
    t.update({"unlock": like, "id": new_id, "name": name, "size": size_tiles, "model": model_id, "folder": folder, "menu": menu, "text": text})
    return t


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--source", required=True, help="a checkout of the branch the models are pushed to (drive/models)")
    ap.add_argument("--repo", default=".", help="the game repository")
    ap.add_argument("--verdicts", help="trusted owner-verdict document from the designated gemini/verdicts branch, never from the model source")
    ap.add_argument("--dry-run", action="store_true", help="say what would happen, change nothing")
    ap.add_argument("--regenerate", action="store_true", help="write the data entries of already imported buildings again (after a rule or number was changed)")
    ap.add_argument("--report", default=os.path.join("docs", "MODEL-IMPORT-REPORT.md"))
    args = ap.parse_args()

    repo, source = os.path.abspath(args.repo), os.path.abspath(args.source)
    denied = load_patterns(os.path.join(repo, "tools", "model_import", "not_approved.txt"))
    by_hand = {p for p, _ in load_patterns(os.path.join(repo, "tools", "model_import", "handled_by_hand.txt"))}

    approval = ApprovalGate(repo, args.verdicts)

    have = ids_in_tree(os.path.join(repo, OWNER))
    services = read_json(os.path.join(repo, "data", "services.json"), {})
    utilities = read_json(os.path.join(repo, "data", "utilities.json"), {})
    imp_services = read_json(os.path.join(repo, "data", "imported", "services.json"), {})
    imp_utilities = read_json(os.path.join(repo, "data", "imported", "utilities.json"), {})
    known_defs = set(services) | set(utilities) | set(imp_services) | set(imp_utilities)
    known_models = {str(d.get("model")) for d in list(services.values()) + list(utilities.values()) + list(imp_services.values()) + list(imp_utilities.values()) if isinstance(d, dict)}

    # Regeneration updates a definition only after its source passes every gate.
    # A missing or now-rejected input must not erase unrelated definitions.
    regenerate_ids = set(imp_services) | set(imp_utilities) if args.regenerate else set()

    added = {"zone": [], "defs": [], "files": []}  # (id, text)
    left_out = []  # (id, why)

    candidates = {}
    src_owner = os.path.join(source, OWNER)
    for folder in sorted(os.listdir(src_owner)) if os.path.isdir(src_owner) else []:
        if folder not in BUILDING_FOLDERS or os.path.islink(os.path.join(src_owner, folder)):
            continue
        fdir = os.path.join(src_owner, folder)
        for f in sorted(os.listdir(fdir)):
            if f.endswith("_near.glb"):
                candidates.setdefault(f[: -len("_near.glb")], folder)
    # A model that has a far file but no near file is broken too.
    for folder in BUILDING_FOLDERS:
        fdir = os.path.join(src_owner, folder)
        if os.path.isdir(fdir) and not os.path.islink(fdir):
            for f in sorted(os.listdir(fdir)):
                if f.endswith("_far.glb") and f[: -len("_far.glb")] not in candidates:
                    left_out.append((f[: -len("_far.glb")], "the near file is missing"))
                    candidates[f[: -len("_far.glb")]] = None

    for model_id, folder in sorted(candidates.items()):
        if folder is None:
            continue
        if model_id not in regenerate_ids and (model_id in have or model_id in known_models or model_id in known_defs):
            continue  # already in the game: skipped quietly (duplicates)
        if model_id in by_hand:
            left_out.append((model_id, "someone connects it by hand on another branch"))
            continue
        why = next((w for pat, w in denied if fnmatch.fnmatch(model_id, pat)), None)
        if why is not None:
            left_out.append((model_id, "not approved yet: " + why))
            continue
        src_dir = os.path.join(src_owner, folder)
        problem = approval.problem(model_id, folder, src_dir)
        if problem:
            left_out.append((model_id, "not approved: " + problem))
            continue
        info, problem = check_files(src_dir, model_id)
        if problem:
            left_out.append((model_id, problem))
            continue
        footprint_tiles = footprint(info["size"])
        nice = title(model_id)
        route, detail = None, None

        piece_or_skip = next((w for pat, w in SKIP_RULES if re.search(pat, model_id)), None)
        if PIECES.search(model_id) and piece_or_skip is None:
            piece_or_skip = "it is a piece for another feature (construction, damage, night or growth look), not a building to place"
        zone_ok = folder in ZONE_FOLDERS and not LANDMARK_NAME.search(model_id) and not PIECES.search(model_id)

        if folder == "street_items":
            route = ("files", "files only: the game code for this kind of thing (bridges, tunnels, harbour pieces) picks it up by name")
        elif zone_ok:
            desc_path = os.path.join(src_dir, model_id + ".model.json")
            desc = None
            if os.path.islink(desc_path):
                left_out.append((model_id, "symbolic link for the description is not allowed"))
                continue
            if os.path.exists(desc_path):
                try:
                    desc = json.load(open(desc_path, encoding="utf-8"))
                except ValueError:
                    left_out.append((model_id, "its description file is not valid JSON"))
                    continue
                bad = description_problem(desc)
                if bad:
                    left_out.append((model_id, bad))
                    continue
            else:
                desc = zone_description(folder, model_id, info["size"])
            route = ("zone", desc)
        elif piece_or_skip is not None:
            left_out.append((model_id, piece_or_skip))
            continue
        elif folder == "parks":
            for pat, tmpl, menu in PARK_RULES:
                if re.search(pat, model_id):
                    route = ("def", ("services", tmpl, menu))
                    break
        else:
            for pat, where, tmpl, menu in SERVICE_RULES:
                if re.search(pat, model_id):
                    route = ("def", (where, tmpl, menu))
                    break
            if route is None:
                left_out.append((model_id, "no building in the game it could stand for (it is not a home, shop, factory, park, service or power or water building)"))
                continue
        if route is None:
            left_out.append((model_id, "no rule for it"))
            continue

        if route[0] == "def":
            where, tmpl, menu = route[1]
            table = services if where == "services" else utilities
            if tmpl not in table and tmpl not in (utilities if where == "services" else services):
                left_out.append((model_id, "the template building (%s) is missing" % tmpl))
                continue

        # Copy only the approved GLB levels; Godot extracts their embedded textures.
        # Do not copy arbitrary files supplied alongside a model.
        dest_dir = os.path.join(repo, OWNER, folder)
        if not args.dry_run and model_id not in have:
            os.makedirs(dest_dir, exist_ok=True)
            for level in ("near", "mid", "far"):
                f = model_id + "_" + level + ".glb"
                if os.path.isfile(os.path.join(src_dir, f)):
                    shutil.copy2(os.path.join(src_dir, f), os.path.join(dest_dir, f))
        kind, data = route
        if kind == "files":
            added["files"].append((model_id, data))
        elif kind == "zone":
            if not args.dry_run:
                with open(os.path.join(dest_dir, model_id + ".model.json"), "w", encoding="utf-8") as fh:
                    json.dump(data, fh, indent=2)
                    fh.write("\n")
            rows = data["rows"] if "rows" in data else [data]
            added["zone"].append((model_id, "%s, density %s, wealth %s" % (rows[0]["type"], rows[0]["density"], rows[0].get("wealth", "any"))))
        else:
            where, tmpl, menu = data
            table = (services if where == "services" else utilities)
            template = table.get(tmpl) or (utilities if where == "services" else services).get(tmpl)
            if template is None:
                left_out.append((model_id, "the building it should be based on (%s) is not in the game any more" % tmpl))
                continue
            entry = scaled(template, model_id, nice, footprint_tiles, model_id, menu, TEXTS.get(tmpl, "A new building."), folder, tmpl)
            target = imp_services if where == "services" else imp_utilities
            other = imp_utilities if where == "services" else imp_services
            other.pop(model_id, None)
            target[model_id] = entry
            added["defs"].append((model_id, "%s on the \"%s\" menu, %d x %d tiles, cost %s, upkeep %s (like the %s)" % ("service" if where == "services" else "utility building", menu, footprint_tiles[0], footprint_tiles[1], entry.get("cost"), entry.get("upkeep"), template.get("name", tmpl))))

    if not args.dry_run:
        os.makedirs(os.path.join(repo, "data", "imported"), exist_ok=True)
        dump_defs(os.path.join(repo, "data", "imported", "services.json"), imp_services)
        dump_defs(os.path.join(repo, "data", "imported", "utilities.json"), imp_utilities)

    lines = ["# Model import report", "", "Written by `tools/model_import/import_models.py`. Nothing here was judged by looks: Safar decides that.", ""]
    lines.append("## Added and connected (%d)" % (len(added["zone"]) + len(added["defs"])))
    lines += ["- `%s`: %s" % (i, t) for i, t in added["zone"] + added["defs"]] or ["- nothing new"]
    lines += ["", "## Added as files only (%d)" % len(added["files"])]
    lines += ["- `%s`: %s" % (i, t) for i, t in added["files"]] or ["- nothing"]
    lines += ["", "## Left out (%d)" % len(left_out)]
    lines += ["- `%s`: %s" % (i, w) for i, w in left_out] or ["- nothing"]
    text = "\n".join(lines) + "\n"
    print(text)
    if not args.dry_run:
        with open(os.path.join(repo, args.report), "w", encoding="utf-8") as fh:
            fh.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
