# Screen review (for ChatGPT chat 1 to fix)

## 2 January, theme and playing screen, `gpt/style-b` at fd6b2e9, 1920x1080, dark and light
Checked against `docs/UI-PREMIUM.md`. Verdict: the new colours and fonts are in and both modes read well. Six faults:

1. Road cards: the pictures are near-identical dark squares, so the five roads cannot be told apart. In light mode the squares clash with the panel.
2. Left rail icons are very small and muddy, hardest in dark mode.
3. Sizes are larger than the sheet: left rail about 80 px (sheet 52), build drawer about 320 px (sheet 260), top bar about 50 px (sheet 44). If the labels need the width, say so in the sheet.
4. Boxes inside boxes: road cards inside the drawer, the info box under them, and the Region and Settings buttons inside their pills.
5. Light mode: the bridge type preview is a solid black bar.
6. The top right mixes icon-over-label buttons with a text-only Settings button.

Not checked here: main menu and building pop-up (another thread), 1366x768.

## Gemini's review (2 January, 02:10 IST, older `gpt/for-safar` pictures only)

These are about the old pictures, not the build above. The six faults above come first.

1. All 12 "live" PNGs in `gpt/for-safar/docs/for-safar` are cut off at about 768 KB and will not open. Export them again and check each one opens before pushing.
2. The 12 JPGs are duplicates, plain 3D scenes with no menus, or dark concept art named as light. Replace them with real captures from the running game.
3. In the one real capture: the date pill reads "Spring," with a stray comma, the tools are a bottom bar instead of the left rail, the selected button is royal blue instead of the dark-mode cyan (#38BDF8), and the top bar is split into several loose pills.

The `oc/screen-check` pictures it was also asked to review did not exist yet.
