#!/usr/bin/env python3
"""
Import nightlife (V15/G6_more_choices) from results-extract-2
into assets/models/owner/services/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR = Path(r"C:\Users\admin\Downloads\results-extract-2\Results\G6_more_choices")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\services")

# Model configurations for nightlife
NIGHTLIFE_CONFIGS = {
    "nl_01_jazz_club": {
        "rows": [{"type": "shops", "density": 2, "wealth": [2, 3], "weight": 1, "size": [2, 3], "height": [8, 20], "order": 801}]
    },
    "nl_02_rooftop_lounge": {
        "rows": [{"type": "shops", "density": 2, "wealth": [3, 3], "weight": 1, "size": [2, 3], "height": [15, 35], "order": 802}]
    },
    "nl_03_live_music_hall": {
        "rows": [{"type": "shops", "density": 2, "wealth": [1, 3], "weight": 1, "size": [3, 5], "height": [10, 25], "order": 803}]
    },
    "nl_04_night_club": {
        "rows": [{"type": "shops", "density": 2, "wealth": [2, 3], "weight": 1, "size": [2, 4], "height": [8, 20], "order": 804}]
    },
    "nl_05_retro_arcade": {
        "rows": [{"type": "shops", "density": 2, "wealth": [1, 2], "weight": 1, "size": [3, 4], "height": [6, 15], "order": 805}]
    },
    "nl_06_cocktail_bar": {
        "rows": [{"type": "shops", "density": 2, "wealth": [2, 3], "weight": 1, "size": [2, 3], "height": [6, 15], "order": 806}]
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
    
    for model_name, config in NIGHTLIFE_CONFIGS.items():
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
    
    print(f"\nDone! Copied {copied} nightlife models.")
    return 0

if __name__ == "__main__":
    exit(main())