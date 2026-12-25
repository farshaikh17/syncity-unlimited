# 35: A guided run through the game (V3-800)

**In the first release (the owner, 25 December).** Owner: Antigravity B, after V3-604. Use today's menu style.

A short walk through one ready map that shows what each thing does and how a city gets built. Not a full tutorial.

- Map: the "First Steps" scenario (`data/scenarios.json`): quiet valley, money and locks as in a normal game.
- Build on the guide that exists (`ui/guide_panel.gd`): one step at a time, a short sentence, the button to press highlighted, and the step ticks itself when done.
- Order: roads, zones, power, water, watching it grow, money and taxes, services, map views, traffic and buses, then "it is your city now".
- Skip and leave at any moment. It never blocks a click or spends money for the player.
- Done when: a new player reaches a small town with power and water without other help; every step is checked by a test that plays it through the command bus.
