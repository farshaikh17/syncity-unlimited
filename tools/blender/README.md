# Buildings made with Blender

    pip install bpy                      # free; Blender as a Python module (Python 3.13)
    python tools/blender/make_apartment.py assets/models/blender

Each apartment style has a close and a lighter `_mid` version.
The game uses the checked-in GLBs and needs no Blender install. Re-run the
exporter only when changing the geometry. A new style needs an entry in the
exporter's `STYLES` and in the game's asset selector.

See them: `godot --path . --script res://tools/blender/lineup.gd -- out.png`
Compare with GPT's specimen: `godot --path . --script res://tools/capture.gd -- blender 1280 block_apartment_front,block_apartment_roof medium european blender:buff`

Normal play uses the Blender pair for established medium- and high-density
homes, with the existing far shapes and shadows. Low uses the vertex colours
without surface maps. Other presets share the existing CC0 maps in
`assets/textures/`.
