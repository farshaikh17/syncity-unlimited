#!/usr/bin/env python3
"""
Import data center campuses (SC57, SC86) from results-extract-1
into assets/models/owner/services/ with .model.json files.
"""

import os
import shutil
import json
from pathlib import Path

# Source and destination paths
SRC_DIR_SC57 = Path(r"C:\Users\admin\Downloads\results-extract-1\Results\SC57_data_center_campus")
SRC_DIR_SC86 = Path(r"C:\Users\admin\Downloads\results-extract-1\Results\SC86_data_center_campus")
DST_DIR = Path(r"C:\Users\admin\Documents\Claude\syncity-buildings-b\assets\models\owner\services")

# Model configurations for data centers
DATA_CENTER_CONFIGS = {
    "sc57_data_center_campus": {
        "rows": [{"type": "industry", "density": 2, "wealth": [2, 3], "weight": 1, "size": [4, 6], "height": [15, 35], "order": 1401}]
    },
    "sc86_data_center_campus": {
        "rows": [{"type": "industry", "density": 2, "wealth": [2, 3], "weight": 1, "size": [5, 8], "height": [20, 50], "order": 1402}]
    },
}

def main():
    print(f"Destination: {DST_DIR}")
    
    DST_DIR.mkdir(parents=True, exist_ok=True)
    
    copied = 0
    
    for model_name, config in DATA_CENTER_CONFIGS.items():
        # Determine source directory
        if model_name == "sc57_data_center_campus":
            src_dir = SRC_DIR_SC57
        else:
            src_dir = SRC_DIR_SC86
        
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
    
    print(f"\nDone! Copied {copied} data center models.")
    return 0

if __name__ == "__main__":
    exit(main())