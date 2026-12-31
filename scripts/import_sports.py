#!/usr/bin/env python3
"""
Import sports grounds (b7_sports_grounds sets 1 & 2, softball ground v1)
from results-extract-1 and results-extract-2
into assets/models/owner/parks/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR_1 = Path(r"C:\Users\admin\Downloads\results-extract-1\Results")
SRC_DIR_2 = Path(r"C:\Users\admin\Downloads\results-extract-2\Results")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\parks")

# Model configurations for sports grounds
# These are park/sports buildings - type "parks" isn't a zone type, but they can be
# placed as park buildings. Using "homes" type with low density for catalogue.
SPORTS_CONFIGS = {
    "b7_athletics_track": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [6, 8], "height": [4, 10], "order": 601}]
    },
    "b7_baseball_field": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [5, 7], "height": [4, 12], "order": 602}]
    },
    "b7_basketball_court": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 2, "size": [2, 3], "height": [4, 8], "order": 603}]
    },
    "b7_cricket_ground": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [6, 8], "height": [4, 10], "order": 604}]
    },
    "b7_football_ground": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 2, "size": [5, 7], "height": [4, 12], "order": 605}]
    },
    "b7_swimming_pool": {
        "rows": [{"type": "homes", "density": 1, "wealth": [2, 3], "weight": 1, "size": [3, 4], "height": [6, 15], "order": 606}]
    },
    "b7_tennis_court": {
        "rows": [{"type": "homes", "density": 1, "wealth": [2, 3], "weight": 2, "size": [2, 3], "height": [4, 8], "order": 607}]
    },
    "b7_volleyball_court": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 2, "size": [2, 3], "height": [4, 8], "order": 608}]
    },
    "softball_ground_v1": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [4, 5], "height": [4, 10], "order": 609}]
    },
}

def main():
    print(f"Destination: {DST_DIR}")
    
    DST_DIR.mkdir(parents=True, exist_ok=True)
    
    copied = 0
    
    for model_name, config in SPORTS_CONFIGS.items():
        # Determine source directory
        if model_name == "softball_ground_v1":
            src_dir = SRC_DIR_2
        else:
            src_dir = SRC_DIR_1
        
        # Check if source files exist
        near_src = src_dir / f"{model_name}_near.glb"
        mid_src = src_dir / f"{model_name}_mid.glb"
        far_src = src_dir / f"{model_name}_far.glb"
        
        if not near_src.exists():
            print(f"  WARNING: Missing near file for {model_name} in {src_dir}")
            continue
        if not far_src.exists():
            print(f"  WARNING: Missing far file for {model_name} in {src_dir}")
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
    
    print(f"\nDone! Copied {copied} sports models.")
    return 0

if __name__ == "__main__":
    exit(main())