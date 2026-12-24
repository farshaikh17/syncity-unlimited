# V3-165 floating panels reproduced on main

Godot 4.8, Medium, title save at `assets/showcase/title.city`, main commit `2ce42f9`. Set the camera focus to `Vector3(992.0, 6.0, 254.4)` metres, zoom distance to 34 m, yaw to 48°, pitch to 42°, and use the 75° free-camera lens. The detached stack appears beside the park at tile (122, 31).

The camera eye is at (1010.78, 28.75, 271.31), inside the ten-storey walk-up at lot origin (125, 33). The view looks through its culled back faces while the outside of the balcony stack remains visible. At the same camera, rendering both sides on batch `Bld_3_1_walkup_2_2_10_1_7_ok` restores the wall and hides the apparent floating panels. This isolates the issue to the camera entering the building. The diagnostic material was applied in memory for the screenshot.

[Reported image](https://github.com/farshaikh17/syncity-unlimited/blob/main/docs/reviews/pictures-2026-12-23/6-floating-panels.jpg) · [Reproduced capture](floating-panels-reproduced.jpg) · [Matched diagnostic](camera-inside-walkup.jpg)
