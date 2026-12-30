#!/usr/bin/env python3
"""
Import W13 dairy/orchard/vineyard farms from results-extract-1
into assets/models/owner/industry/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR = Path(r"C:\Users\admin\Downloads\results-extract-1\Results\W13_dairy_orchard_vineyard_farms")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\industry")

# Model configurations for W13 farms
W13_CONFIGS = {
    "w13_dairy_farm": {
        "rows": [{"type": "industry", "density": 1, "wealth": [1, 2], "weight": 2, "size": [3, 5], "height": [6, 15], "order": 1701}]
    },
    "w13_orchard_farm": {
        "rows": [{"type": "industry", "density": 1, "wealth": [1, 2], "weight": 2, "size": [4, 6], "height": [4, 10], "order": 1702}]
    },
    "w13_vineyard_farm": {
        "rows": [{"type": "industry", "density": 1, "wealth": [2, 3], "weight": 1, "size": [4, 6], "height": [4, 10], "order": 1703}]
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
    
    for model_name, config in W13_CONFIGS.items():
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
    
    print(f"\nDone! Copied {copied} W13 farm models.")
    return 0

if __name__ == "__main__":
    exit(main())