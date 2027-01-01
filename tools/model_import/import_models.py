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
import hashlib
import json
import os
import re
import shutil
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_info import GlbError, read_glb  # noqa: E402

TILE = 8.0
OWNER = os.path.join("assets", "models", "owner")
BUILDING_FOLDERS = ["homes", "shops", "industry", "parks", "services", "street_items"]
ZONE_FOLDERS = {"homes": "homes", "shops": "shops", "industry": "industry"}
# The limits in data/owner_buildings.json ("catalogue").
MAX_NEAR_TRIS = 60000
MAX_FAR_TRIS = 2000

# Names that are services or landmarks whatever folder they sit in: never a home or a shop.
LANDMARK_NAME = re.compile(r"^(sc\d+_|l4_|l5_|b6_|b7_|x2_|x6_|x8_|x14_|x22_|utility_|g2_|b12_|wind_turbine|softball)")
PIECES = re.compile(r"(_kit$|_pieces|_growth$|^construction_|^damaged_|^night_)")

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
    "recycling_center": "Takes garbage without the smell.",
    "landfill": "Takes garbage. Smells badly.",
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
    "waste_plant": "Burns garbage to make power.",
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


ANIM = "_anim"
## What drive/models held (git blob id) for every model file the game last took. A file that differs from this on drive/models
## has been repaired or redone there and replaces the game's copy. A copy changed only in the game is left alone.
SHAS = os.path.join("tools", "model_import", "source_shas.txt")


def blob_id(path):
    with open(path, "rb") as fh:
        data = fh.read()
    return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def read_shas(path):
    out = {}
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            parts = line.split()
            if len(parts) == 2:
                out[parts[1]] = parts[0]
    return out


def owner_glbs(root):
    """{path under assets/models/owner: full path} of every .glb."""
    base, out = os.path.join(root, OWNER), {}
    for dp, _dn, files in os.walk(base):
        for f in files:
            if f.endswith(".glb"):
                full = os.path.join(dp, f)
                out[os.path.relpath(full, base).replace(os.sep, "/")] = full
    return out


## "<git blob id of the near file> <model id>" for each model Godot refused: not tried again until the file changes.
REFUSED = os.path.join("tools", "model_import", "refused.txt")


def model_of_file(name):
    m = re.match(r"(.+)_(near|mid|far)\.glb$", name)
    return (m.group(1), m.group(2)) if m else (name[:-4], None)


def update_files(source, repo, shas, dry_run):
    """Replaces game files that were repaired on drive/models. Returns (updated [(id, text)], refused [(id, why)], paths)."""
    src, mine = owner_glbs(source), owner_glbs(repo)
    groups, refused, updated, changed = {}, [], [], []
    for rel in sorted(set(src) & set(mine)):
        new, old = blob_id(src[rel]), blob_id(mine[rel])
        if new == old:
            shas[rel] = new
        elif shas.get(rel) != new:
            folder, name = rel.rsplit("/", 1)
            groups.setdefault((folder, model_of_file(name)[0]), []).append((rel, new))
    for (folder, model_id), files in sorted(groups.items()):
        # Judged as the whole model would be after the change: the new files over the old ones.
        with tempfile.TemporaryDirectory() as tmp:
            for suffix in ("near", "mid", "far"):
                rel = "%s/%s_%s.glb" % (folder, model_id, suffix)
                pick = src.get(rel) if any(r == rel for r, _ in files) else mine.get(rel)
                if pick:
                    shutil.copy2(pick, os.path.join(tmp, "%s_%s.glb" % (model_id, suffix)))
            problem = ""
            if folder in BUILDING_FOLDERS and folder != "street_items" and os.path.exists(os.path.join(tmp, model_id + "_near.glb")):
                problem = check_files(tmp, model_id)[1]
            if not problem:
                for rel, _ in files:
                    try:
                        read_glb(src[rel])
                    except GlbError as e:
                        problem = "%s: %s" % (rel, e)
        if problem:
            refused.append((model_id, "the repaired file is broken, the old one stays: " + problem))
            continue
        for rel, new in files:
            shas[rel] = new
            changed.append(os.path.join(OWNER, rel).replace(os.sep, "/"))
            if not dry_run:
                shutil.copy2(src[rel], mine[rel])
        updated.append((model_id, "%d file(s) replaced" % len(files)))
    return updated, refused, changed


def add_animated(source, repo, is_allowed, dry_run, before):
    """Animated versions (<id>_anim) are a look of <id>, not another building: they are put beside it and the game draws them
    instead (see OwnerModels.building_files). Returns (added [(id, text)], refused [(id, why)], paths)."""
    src, mine = owner_glbs(source), owner_glbs(repo)
    have = {}
    for rel in mine:
        folder, name = rel.rsplit("/", 1)
        mid, level = model_of_file(name)
        if level == "near":
            have[mid] = folder
    added, refused, changed = [], [], []
    for rel in sorted(src):
        folder, name = rel.rsplit("/", 1)
        anim_id, level = model_of_file(name)
        if level != "near" or not anim_id.endswith(ANIM):
            continue
        base = anim_id[: -len(ANIM)]
        if base not in have or anim_id in have:
            continue  # the design itself is not in the game (its own line says why), or already done (update_files repairs it)
        why = is_allowed(base)
        if not why and before.get(anim_id) == blob_id(src[rel]):
            why = "Godot refused this file before"
        if why:
            refused.append((anim_id, why))
            continue
        src_dir = os.path.dirname(src[rel])
        problem = check_files(src_dir, anim_id)[1]
        if problem:
            refused.append((anim_id, problem))
            continue
        for lv in ("near", "mid", "far"):
            f = "%s_%s.glb" % (anim_id, lv)
            if os.path.exists(os.path.join(src_dir, f)):
                out = os.path.join(OWNER, have[base], f).replace(os.sep, "/")
                changed.append(out)
                if not dry_run:
                    shutil.copy2(os.path.join(src_dir, f), os.path.join(repo, out))
        added.append((anim_id, "the moving version of `%s`" % base))
    return added, refused, changed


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
    except GlbError as e:
        return None, "the near file: %s" % e
    try:
        f = read_glb(far)
    except GlbError as e:
        return None, "the far file: %s" % e
    if os.path.exists(mid):
        try:
            read_glb(mid)
        except GlbError as e:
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
    t.update({"always_open": True, "id": new_id, "name": name, "size": size_tiles, "model": model_id, "folder": folder, "menu": menu, "text": text})
    return t


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--source", required=True, help="a checkout of the branch the models are pushed to (drive/models)")
    ap.add_argument("--repo", default=".", help="the game repository")
    ap.add_argument("--dry-run", action="store_true", help="say what would happen, change nothing")
    ap.add_argument("--regenerate", action="store_true", help="write the data entries of already imported buildings again (after a rule or number was changed)")
    ap.add_argument("--ids-out", default="", help="write the ids of newly connected models here")
    ap.add_argument("--changed-out", default="", help="write the paths of replaced and moving-version files here")
    ap.add_argument("--report", default=os.path.join("docs", "MODEL-IMPORT-REPORT.md"))
    args = ap.parse_args()

    repo, source = os.path.abspath(args.repo), os.path.abspath(args.source)
    here = os.path.dirname(os.path.abspath(__file__))
    denied = load_patterns(os.path.join(here, "not_approved.txt"))
    by_hand = {p for p, _ in load_patterns(os.path.join(here, "handled_by_hand.txt"))}
    # Only models the owner approved (docs/APPROVED-MODELS.md, via build_approved.py) may be connected.
    allow, block = [], []
    approved_file = os.path.join(here, "approved_ids.txt")
    if os.path.exists(approved_file):
        for ln in open(approved_file, encoding="utf-8"):
            ln = ln.strip()
            if ln and not ln.startswith("#"):
                (block if ln.startswith("!") else allow).append(ln.lstrip("!"))

    def is_approved(mid):
        if any(fnmatch.fnmatch(mid, b) for b in block):
            return False
        return any(fnmatch.fnmatch(mid, a) or (("*" not in a) and mid.startswith(a + "_")) for a in allow)

    have = ids_in_tree(os.path.join(repo, OWNER))
    services = read_json(os.path.join(repo, "data", "services.json"), {})
    utilities = read_json(os.path.join(repo, "data", "utilities.json"), {})
    imp_services = read_json(os.path.join(repo, "data", "imported", "services.json"), {})
    imp_utilities = read_json(os.path.join(repo, "data", "imported", "utilities.json"), {})
    known_defs = set(services) | set(utilities) | set(imp_services) | set(imp_utilities)
    known_models = {str(d.get("model")) for d in list(services.values()) + list(utilities.values()) + list(imp_services.values()) + list(imp_utilities.values()) if isinstance(d, dict)}

    if args.regenerate:
        for table in (imp_services, imp_utilities):
            for did, d in list(table.items()):
                have.pop(str(d.get("model")), None)
                known_defs.discard(did)
                known_models.discard(str(d.get("model")))
            table.clear()

    added = {"zone": [], "defs": [], "files": []}  # (id, text)
    left_out = []  # (id, why)

    candidates = {}
    src_owner = os.path.join(source, OWNER)
    for folder in sorted(os.listdir(src_owner)) if os.path.isdir(src_owner) else []:
        if folder not in BUILDING_FOLDERS:
            continue
        fdir = os.path.join(src_owner, folder)
        for f in sorted(os.listdir(fdir)):
            if f.endswith("_near.glb"):
                candidates.setdefault(f[: -len("_near.glb")], folder)
    # A model that has a far file but no near file is broken too.
    for folder in BUILDING_FOLDERS:
        fdir = os.path.join(src_owner, folder)
        if os.path.isdir(fdir):
            for f in sorted(os.listdir(fdir)):
                if f.endswith("_far.glb") and f[: -len("_far.glb")] not in candidates:
                    left_out.append((f[: -len("_far.glb")], "the near file is missing"))
                    candidates[f[: -len("_far.glb")]] = None

    before = read_shas(os.path.join(repo, REFUSED))
    for model_id, folder in sorted(candidates.items()):
        if folder is None or model_id.endswith(ANIM):
            continue
        if model_id in have or model_id in known_models or model_id in known_defs:
            continue  # already in the game: skipped quietly (duplicates)
        if model_id in by_hand:
            left_out.append((model_id, "someone connects it by hand on another branch"))
            continue
        why = next((w for pat, w in denied if fnmatch.fnmatch(model_id, pat)), None)
        if why is not None:
            left_out.append((model_id, "not approved yet: " + why))
            continue
        if allow and not is_approved(model_id):
            left_out.append((model_id, "not on the list of approved models (docs/APPROVED-MODELS.md)"))
            continue
        src_dir = os.path.join(src_owner, folder)
        if before.get(model_id) == blob_id(os.path.join(src_dir, model_id + "_near.glb")):
            left_out.append((model_id, "Godot refused this file before"))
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

        # Copy every file of this model (levels and texture files that belong to it).
        dest_dir = os.path.join(repo, OWNER, folder)
        if not args.dry_run:
            os.makedirs(dest_dir, exist_ok=True)
            for f in sorted(os.listdir(src_dir)):
                if (f.startswith(model_id + "_") or f.startswith(model_id + ".")) and not f.endswith(".import") and not f.endswith(".uid"):
                    if f == model_id + ".model.json":
                        continue
                    if re.match(re.escape(model_id) + r"_(near|mid|far)(\.|_)", f) or f == model_id + "_near.glb":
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
            target[model_id] = entry
            added["defs"].append((model_id, "%s on the \"%s\" menu, %d x %d tiles, cost %s, upkeep %s (like the %s)" % ("service" if where == "services" else "utility building", menu, footprint_tiles[0], footprint_tiles[1], entry.get("cost"), entry.get("upkeep"), template.get("name", tmpl))))

    def refusal(model_id):
        why = next((w for pat, w in denied if fnmatch.fnmatch(model_id, pat)), None)
        if why is not None:
            return "not approved yet: " + why
        if allow and not is_approved(model_id):
            return "not on the list of approved models (docs/APPROVED-MODELS.md)"
        return ""

    shas = read_shas(os.path.join(repo, SHAS))
    updated, bad_updates, changed = update_files(source, repo, shas, args.dry_run)
    moving, bad_moving, moving_paths = add_animated(source, repo, refusal, args.dry_run, before)
    left_out += bad_updates + bad_moving
    changed += moving_paths

    if not args.dry_run:
        # Remember what was taken from drive/models for everything the game now has.
        mine = owner_glbs(repo)
        for rel, path in owner_glbs(source).items():
            if rel in mine and blob_id(mine[rel]) == blob_id(path):
                shas[rel] = blob_id(path)
        with open(os.path.join(repo, SHAS), "w", encoding="utf-8") as fh:
            fh.write("".join("%s %s\n" % (shas[k], k) for k in sorted(shas)))
        if args.ids_out:
            with open(args.ids_out, "w") as fh:
                fh.write("".join(i + "\n" for i, _ in added["zone"] + added["defs"] + added["files"]))
        if args.changed_out:
            with open(args.changed_out, "w") as fh:
                fh.write("".join(p + "\n" for p in changed))
        os.makedirs(os.path.join(repo, "data", "imported"), exist_ok=True)
        dump_defs(os.path.join(repo, "data", "imported", "services.json"), imp_services)
        dump_defs(os.path.join(repo, "data", "imported", "utilities.json"), imp_utilities)

    lines = ["# Model import report", "", "Written by `tools/model_import/import_models.py`. Nothing here was judged by looks: Safar decides that.", ""]
    lines.append("## Added and connected (%d)" % (len(added["zone"]) + len(added["defs"])))
    lines += ["- `%s`: %s" % (i, t) for i, t in added["zone"] + added["defs"]] or ["- nothing new"]
    lines += ["", "## Added as files only (%d)" % len(added["files"])]
    lines += ["- `%s`: %s" % (i, t) for i, t in added["files"]] or ["- nothing"]
    lines += ["", "## Repaired or redone, old file replaced (%d)" % len(updated)]
    lines += ["- `%s`: %s" % (i, t) for i, t in updated] or ["- nothing"]
    lines += ["", "## Moving versions connected (%d)" % len(moving)]
    lines += ["- `%s`: %s" % (i, t) for i, t in moving] or ["- nothing"]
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
