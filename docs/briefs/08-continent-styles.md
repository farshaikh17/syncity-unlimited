# 08. Continent styles (V3-155)

## In the game
A city or district can pick a theme (`data/themes.json`). New ids: `east_asian`, `middle_eastern`, `latin_american`, `african`. Colours and rules exist; shapes are missing. `game/buildinggen/theme_looks.gd` chooses by role: `low` home, `mid` home, `tall` home, `shop`, `kiosk`, `office`, `factory`, `works` (`role()`), and calls a builder per theme. Add one file per theme like `theme_european.gd`, using `theme_kit.gd`, plus street furniture (`street_style.gd`), yards and industry (`theme_industry.gd`). Start each from the palettes already in `themes.json`.

## Look (several regions each, respectful, no flags, no religious text)
- **East Asian:** tiled roofs with upturned eaves on low homes, narrow mixed shophouses with stacked signs (our own lettering), slim towers with AC ledges, covered walkways, maples, pines, bamboo.
- **Middle Eastern:** thick rendered and stone walls, small deep windows, arches, screens, roof terraces, wind catchers, courtyards, souk awnings, palms; glass towers with patterned shading.
- **Latin American:** strong painted colours, clay tile, iron balconies, arcades, inner patios, hillside stacking, jacaranda and palm.
- **African:** earth and painted plaster, deep verandas, sun-shading screens, corrugated roofs on small shops, market stalls, modern towers with brise-soleil, acacia and baobab-like trees.

Per theme at least: 4 low homes, 3 mid, 3 tall, 3 shops, 1 kiosk, 3 offices, 2 factories. Budgets and quality as the showcase block. One pull request per theme.
