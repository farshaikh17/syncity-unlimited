# Review: look and speed (23 Dec 2026)

From playing and from pictures, on `main` at `966bbb9`. For the Graphics team, most important first.

1. **Fog hides the city almost completely at zoom steps 4 and 5.** The saved city had Fog with amount 1.0, and `weather_view.gd` multiplies it by up to 6.5. Fog should thin out as the camera goes up. (V3-106)
2. **At night some busy roads are solid bright white strips** at zoom steps 3 and 4. A guess, not confirmed: overlapping headlight pools. (V3-106)
3. Even in clear weather the far zooms look pale grey-green, and empty land is one flat colour. (V3-109)
4. Many trees are brownish-pink and look dead, even in spring. (V3-109)
5. The Classic look repeats the same few towers side by side. (V3-110)

Good: the Indian theme is clearly different, and close and middle zooms and night windows look right.

## Speed
`tools/draw_budget.gd`, 47,553 people, Medium, 1920x1080, worst direction:
- Triangles 280,000 to 564,000: inside the budget of 700,000.
- Draw calls 1,055 to 1,196 at zoom steps 3 to 6: slightly over the budget of 1,000. (V3-102)
- Simulation: 1.9 ms per step in the middle case, 27.8 ms at worst, on a cloud machine.
- Frame rate on the laptop: not measured.
