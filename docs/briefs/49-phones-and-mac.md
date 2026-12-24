# 49. Phones and Macs: plan only (25 December)

The owner wants the game on phones and Macs. **Which platforms belong to the first release is not decided, so no building tasks yet.** Nothing here has been tried on a Mac or a phone. Store prices are Apple's and Google's usual ones; check before paying.

| | Needs | Money |
|---|---|---|
| Mac | A Mac export (Godot can make one without a Mac). Without Apple signing and notarisation the player sees a security warning and must allow the app by hand. Testing needs a real Mac | Apple Developer Program, about $99 a year, for signing |
| Android phone | Touch controls, small screen layout, lighter graphics. An install file can be shared free | Google Play account, about $25 once, only for the store |
| iPhone | The same, plus a Mac with Xcode to build it | Apple Developer Program, about $99 a year, to give it to others |

**What each needs in the game**
- **Touch:** drag to move, pinch to zoom, two fingers to turn; tap to place with a Build/Cancel step; no action that needs hover, right click or a keyboard.
- **Small screens:** bigger buttons, one panel at a time, text that stays readable. Design this inside the new menus (V3-880), not after.
- **Lighter graphics:** Godot's Mobile renderer, fewer shadows and cars, lower detail far away. Check every shader on it.
- **Memory:** cap map size and population on phones, set from measurements on a real phone.
- **Saves:** one save format everywhere, so a city moves between devices by copying the file; phones save when the app goes to the background.

**Cheap to prepare now:** keep input behind one place (`game/tool_controller.gd`, the camera code); no new feature that only works with hover or keys; screens in V3-880 designed to scale; keep file paths under `user://`; a Mac export preset and a build in GitHub Actions (untested until someone has a Mac).

**Must wait:** touch controls, phone layout, phone speed and memory work (after the first release list and the new menus; needs a real phone); Apple and Google accounts (only with the owner's yes); iPhone builds (needs a Mac).
