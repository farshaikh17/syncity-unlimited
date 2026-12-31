#!/usr/bin/env python3
"""
Import places of worship (b6) from results-extract-2
into assets/models/owner/civic/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR = Path(r"C:\Users\admin\Downloads\results-extract-2\Results")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\civic")

# Model configurations for places of worship
# These are civic buildings - not zone buildings, so they don't need type/density/wealth
# They will be placed manually or via civic building system
WORSHIP_CONFIGS = {
    "b6_buddhist_temple": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [8, 25], "order": 401}]
    },
    "b6_cathedral": {
        "rows": [{"type": "homes", "density": 1, "wealth": [2, 3], "weight": 1, "size": [3, 6], "height": [15, 45], "order": 402}]
    },
    "b6_church": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 2, "size": [2, 4], "height": [10, 30], "order": 403}]
    },
    "b6_gurdwara": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [8, 25], "order": 404}]
    },
    "b6_hindu_temple": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [10, 30], "order": 405}]
    },
    "b6_jain_temple": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [8, 25], "order": 406}]
    },
    "b6_meditation_garden": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 3], "height": [4, 12], "order": 407}]
    },
    "b6_mosque": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [10, 35], "order": 408}]
    },
    "b6_synagogue": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 3], "weight": 1, "size": [2, 4], "height": [8, 25], "order": 409}]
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
    
    for model_name, config in WORSHIP_CONFIGS.items():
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
    
    print(f"\nDone! Copied {copied} worship models.")
    return 0

if __name__ == "__main__":
    exit(main())