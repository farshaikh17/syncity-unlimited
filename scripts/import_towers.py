#!/usr/bin/env python3
"""
Import downtown tower models (b2_modern_downtown) from results-extract-2
into assets/models/owner/towers/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR = Path(r"C:\Users\admin\Downloads\results-extract-2\Results\B2_modern_downtown")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\towers")

# Model configurations for downtown towers
# These are high-density commercial/residential towers for downtown zones
TOWER_CONFIGS = {
    "dt_01_apex_spire": {
        "rows": [{"type": ["homes", "shops"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [80, 200], "order": 301}]
    },
    "dt_02_meridian_bank": {
        "rows": [{"type": ["shops"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [60, 150], "order": 302}]
    },
    "dt_03_horizon_plaza": {
        "rows": [{"type": ["homes", "shops"], "density": 3, "wealth": [1, 3], "weight": 3, "height": [40, 120], "order": 303}]
    },
    "dt_04_cobalt_exchange": {
        "rows": [{"type": ["shops"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [50, 140], "order": 304}]
    },
    "dt_05_solstice_residences": {
        "rows": [{"type": ["homes"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [70, 180], "order": 305}]
    },
    "dt_06_vertex_tech": {
        "rows": [{"type": ["shops"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [60, 160], "order": 306}]
    },
    "dt_07_beacon_media": {
        "rows": [{"type": ["shops"], "density": 3, "wealth": [1, 3], "weight": 3, "height": [50, 130], "order": 307}]
    },
    "dt_08_granite_chambers": {
        "rows": [{"type": ["homes", "shops"], "density": 3, "wealth": [1, 3], "weight": 3, "height": [45, 110], "order": 308}]
    },
    "dt_09_prisma_square": {
        "rows": [{"type": ["homes", "shops"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [55, 140], "order": 309}]
    },
    "dt_10_citadel_north": {
        "rows": [{"type": ["homes", "shops"], "density": 3, "wealth": [2, 3], "weight": 3, "height": [90, 220], "order": 310}]
    },
}

def main():
    print(f"Source: {SRC_DIR}")
    print(f"Destination: {DST_DIR}")
    
    if not SRC_DIR.exists():
        print(f"ERROR: Source directory not found: {SRC_DIR}")
        return 1
    
    DST_DIR.mkdir(parents=True, exist_ok=True)
    
    copied = 0
    skipped = 0
    
    for model_name, config in TOWER_CONFIGS.items():
        # Check if source files exist
        near_src = SRC_DIR / f"{model_name}_near.glb"
        mid_src = SRC_DIR / f"{model_name}_mid.glb"
        far_src = SRC_DIR / f"{model_name}_far.glb"
        
        if not near_src.exists():
            print(f"  WARNING: Missing near file for {model_name}")
            continue
        if not far_src.exists():
            print(f"  WARNING: Missing far file for {model_name}")
            continue
        
        # Copy files
        near_dst = DST_DIR / f"{model_name}_near.glb"
        mid_dst = DST_DIR / f"{model_name}_mid.glb"
        far_dst = DST_DIR / f"{model_name}_far.glb"
        
        shutil.copy2(near_src, near_dst)
        print(f"  Copied: {near_dst.name}")
        
        if mid_src.exists():
            shutil.copy2(mid_src, mid_dst)
            print(f"  Copied: {mid_dst.name}")
        
        shutil.copy2(far_src, far_dst)
        print(f"  Copied: {far_dst.name}")
        
        # Write .model.json
        json_dst = DST_DIR / f"{model_name}.model.json"
        with open(json_dst, 'w') as f:
            json.dump(config, f, indent=2)
        print(f"  Created: {json_dst.name}")
        
        copied += 1
    
    print(f"\nDone! Copied {copied} tower models.")
    return 0

if __name__ == "__main__":
    exit(main())