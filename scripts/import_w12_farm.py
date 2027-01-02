#!/usr/bin/env python3
"""
Import W12 farm buildings from results-extract-1
into assets/models/owner/industry/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR = Path(r"C:\Users\admin\Downloads\results-extract-1\Results\W12_farm_buildings")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\industry")

# Model configurations for W12 farm buildings
W12_CONFIGS = {
    "w12_farm_barn": {
        "rows": [{"type": "industry", "density": 1, "wealth": [1, 2], "weight": 2, "size": [3, 4], "height": [6, 15], "order": 1601}]
    },
    "w12_farm_house": {
        "rows": [{"type": "homes", "density": 1, "wealth": [1, 2], "weight": 2, "size": [2, 3], "height": [5, 12], "order": 1602}]
    },
    "w12_farm_sheds": {
        "rows": [{"type": "industry", "density": 1, "wealth": [1, 2], "weight": 2, "size": [2, 3], "height": [4, 8], "order": 1603}]
    },
    "w12_farm_silo": {
        "rows": [{"type": "industry", "density": 1, "wealth": [1, 2], "weight": 1, "size": [1, 2], "height": [15, 30], "order": 1604}]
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
    
    for model_name, config in W12_CONFIGS.items():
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
    
    print(f"\nDone! Copied {copied} W12 farm building models.")
    return 0

if __name__ == "__main__":
    exit(main())