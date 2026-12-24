# Buildings made with Blender (trial)

    pip install bpy                      # free; Blender as a Python module (Python 3.13)
    python tools/blender/make_apartment.py assets/models/blender

About 35 seconds for four styles, each in a close and a lighter `_mid` version.
A new style is one more entry in `STYLES` (colours, floors, bays, balconies, seed).
The `.glb` files are not committed: make them with the line above.

See them: `godot --path . --script res://tools/blender/lineup.gd -- out.png`
Compare with GPT's specimen: `godot --path . --script res://tools/capture.gd -- blender 1280 block_apartment_front,block_apartment_roof medium european blender:buff`

Not done: the game does not use these yet (no swapping by distance, only the
review plot). Textures are the Poly Haven (CC0) maps already in `assets/textures/`.
