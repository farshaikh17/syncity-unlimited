# 36: A sample region with finished cities (V3-801, V3-802)

**Approved by the owner, 24 December.** GPT builds the cities, the residential one first (V3-801). Antigravity writes the check (V3-802).

The owner's idea (24 December): one region with finished cities that between them use every feature, plus empty plots for the player. It shows new players what is possible and lets us check changes without building from scratch.

- Reuse the region map (`sim/region.gd`): industrial, residential, high-tech, futuristic, port, and a tourism city, each on its own plot.
- **V3-801:** a script builds each city through the command bus, so it can be rebuilt after any change to saving. One city first (industrial or residential), then the rest one at a time.
- A player opens a **copy**; the master is never written over.
- **V3-802:** an automatic check loads every sample city, runs a year, and fails on an error, on a city that empties, or on a lost feature.
- **Rule once it exists:** a new feature is not finished until it is added to the matching sample city.
- Looks are Antigravity's; a finished city must also stay within the speed budgets.
