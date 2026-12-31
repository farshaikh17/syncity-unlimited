#!/usr/bin/env python3
"""
Import cemeteries (R11_cemeteries_redo) from results-extract-1
into assets/models/owner/parks/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR = Path(r"C:\Users\admin\Downloads\results-extract-1\Results\R11_cemeteries_redo")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\parks")

# Model configurations for cemeteries
CEMETERY_CONFIGS = {
    "cem_01_classic_lawn_redo": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 2, "size": [4, 6], "height": [3, 8], "order": 701}]
    },
    "cem_02_victorian_garden_redo": {
        "rows": [{"type": "homes", "density": 1, "wealth": [2, 3], "weight": 1, "size": [4, 6], "height": [3, 10], "order": 702}]
    },
    "cem_03_memorial_park_redo": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 2, "size": [5, 7], "height": [3, 8], "order": 703}]
    },
    "cem_04_columbarium_wall_redo": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [4, 12], "order": 704}]
    },
    "cem_05_forest_burial_redo": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 2], "weight": 1, "size": [4, 6], "height": [3, 8], "order": 705}]
    },
    "cem_06_modern_chapel_redo": {
        "rows": [{"type": "homes", "density": 1, "wealth": [2, 3], "weight": 1, "size": [3, 5], "height": [8, 20], "order": 706}]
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
    
    for model_name, config in CEMETERY_CONFIGS.items():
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
    
    print(f"\nDone! Copied {copied} cemetery models.")
    return 0

if __name__ == "__main__":
    exit(main())