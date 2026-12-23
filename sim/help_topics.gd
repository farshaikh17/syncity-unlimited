class_name HelpTopics
extends RefCounted
## What the Help page says. Every line describes something the game really does. Search matches the title, the words and the tags.

const TOPICS: Array[Dictionary] = [
	{"title": "Roads, power and water", "tags": "road street electricity pipe", "text": "Roads carry power and water to everything beside them. Build a road, then put a power plant and a water tower right next to it. Buildings with no road beside them get nothing."},
	{"title": "Zoning homes, shops and industry", "tags": "zone residential commercial factory", "text": "Pick Homes, Shops or Industry and drag a block beside a road. People build the houses and shops themselves. Keep Industry away from homes because it makes smoke and noise."},
	{"title": "The demand bars", "tags": "wish want homes shops industry top", "text": "The three bars at the top show what the city wants next: homes, shops or industry. A bar growing to the right means more is wanted, to the left means there is too much. Click the bars, or press N, for the numbers."},
	{"title": "Why is nothing growing?", "tags": "empty zone not growing held back limit stuck", "text": "Select a zone or building and read the answer: it names what is missing, such as road, power, water or demand. If growth is held back by a limit, the What the city wants screen (N) says what raises it, for example parks for homes or a road to a neighbour for shops and factories."},
	{"title": "Looking at a building", "tags": "inspect select query click", "text": "Choose Select and click a building to see who lives or works there, how good the place is, and what people like or dislike about it."},
	{"title": "Advisors", "tags": "faces left advice help", "text": "The faces on the left are your advisors. Click one to hear what needs attention. Show me moves the camera to the problem, and Pick buttons choose the tool for the fix."},
	{"title": "Money, budget and taxes", "tags": "funds loan tax cost", "text": "Money and the monthly change are at the top left. Budget (B) is where you set taxes, spending on each department and loans. Services cost money every month, so watch the monthly figure."},
	{"title": "Graphs", "tags": "chart history people money statistics", "text": "Press G or click Graphs to see how the city is doing: people, workers, money and more, over one year, ten years or a hundred years."},
	{"title": "Undo and redo", "tags": "undo redo mistake ctrl z", "text": "Ctrl+Z undoes your last road, zone or service and gives back the money. Ctrl+Y redoes it. Bulldozing, taxes, policies and loans cannot be undone, and a zone cannot be undone once buildings have grown on it."},
	{"title": "Camera", "tags": "move zoom rotate view c wasd mouse", "text": "W A S D or the arrow keys move the camera, Q and E turn the city, the mouse wheel or Page Up and Page Down zoom. C switches between the city view and the free 3D camera. Ctrl+F6 to Ctrl+F9 save a camera place and F6 to F9 go back to it."},
	{"title": "Music", "tags": "song track sound volume own mp3", "text": "Menu, Settings, Choose the music. Pick a kind of music, tick the tracks you like, or press Play to hear one. Your own MP3, OGG or WAV files can play too: the page has a button for their folder."},
	{"title": "Hiding the interface for photos", "tags": "screenshot hide ui h", "text": "Press H to hide every panel and button, and H again to bring them back."},
	{"title": "The region and neighbours", "tags": "world map plot neighbour trade travel", "text": "The World button opens the region map. Each plot can hold a city, neighbouring cities trade with yours, and you can travel to another plot. The box Computer towns there switches off the towns you did not build, so only your own cities are neighbours. When you start a new city you can choose which plot of the region to build on."},
	{"title": "Looks of the city", "tags": "theme style indian american european glass futuristic colour", "text": "The New City page lets you choose the look of the city, for example Indian, American, European, glass, futuristic or one colour. You can change it later."},
	{"title": "Tourists and visitors", "tags": "tourism visitors hotel sights attraction", "text": "Visitors spend money in the city. They want sights, clean air, safe streets and easy ways in. Each sight adds tourist points, and tourism has three levels, reached at 150, 700 and 2,200 visitors a month. City Hall has a Specialities tab for your tourism and a Sights tab for what each special building does. People from neighbouring cities also come to shop if a road leads to them."},
	{"title": "Special buildings (landmarks)", "tags": "landmark crown tower sun pyramid iron spire marble dome wonder", "text": "You can build one of each. The Crown Tower brings 2,400 jobs. The Sun Pyramid draws 160 tourist points, raises the wish for shops and hotels and makes room for 1,200 more shops. The Iron Spire adds 150 jobs and 45 tourist points. The Marble Dome draws 60 tourist points and makes room for 400 more homes. Open City Hall and the Sights tab for the full list."},
	{"title": "Cheats", "tags": "money unlimited free sandbox", "text": "The Cheats button at the bottom right gives money, unlimited power and water, always high demand, unlocks everything, finishes building at once, paints ponds, rivers and coal, oil, ore or farmland deposits, fills the ground again and can keep coal, oil and ore from ever running out. There are no difficulty levels."},
	{"title": "City options", "tags": "difficulty growth speed disasters weather coal oil futuristic neighbours resign settings", "text": "The New City page ends with options for how the city works: growth speed, disasters, futuristic buildings, computer towns, coal and oil running out, small streets, weather, resigning over debt and unlimited money. Everything can be changed later with City Options in the menu."},
	{"title": "Saving and loading", "tags": "save load f5 file", "text": "F5 saves the city. Load City on the main menu opens saved cities, and Open the folder in Settings shows where they are kept."},
	{"title": "Making the game faster", "tags": "slow lag fps quality speed test graphics", "text": "Settings has a picture quality setting and a speed test. The speed test tries each quality in three views and picks the highest one that stays smooth, then you choose Use that quality. F3 shows frames per second."},
]


## Topics that match every word of the query. An empty query gives all of them.
static func search(query: String) -> Array[Dictionary]:
	var words: PackedStringArray = query.strip_edges().to_lower().split(" ", false)
	var out: Array[Dictionary] = []
	for t: Dictionary in TOPICS:
		var hay: String = ("%s %s %s" % [t["title"], t["tags"], t["text"]]).to_lower()
		var ok: bool = true
		for w: String in words:
			if not hay.contains(w):
				ok = false
				break
		if ok:
			out.append(t)
	return out
