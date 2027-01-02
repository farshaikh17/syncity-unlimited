class_name Licences
extends RefCounted
## The words of the "Credits and licences" page (V3-98). The engine's licences come from the engine itself, so they are always
## those of the version the game was built with.

const OFL_PATH: String = "res://assets/fonts/OFL.txt"

const OURS: String = "Syncity Unlimited\n\nThe buildings, textures, pictures, icon, music and streets of this game were made for it and are dedicated to the public domain (CC0 1.0).\nThe interface uses Inter and Plus Jakarta Sans under the SIL Open Font License 1.1. Space Grotesk, Overpass and Figtree remain bundled under the same licence.\nThe game is built with the Godot Engine.\n\nTHE MUMBAI MAP\nProduced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.\n\nTHE REGIONS (Mumbai, Mountain valley, Island chain, Desert river, Northern lakes, Tropical delta, High plateau)\nHeights: Copernicus DEM GLO-30, produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.\nHighways, railways, places and peaks: map data © OpenStreetMap contributors, available under the Open Database Licence (ODbL) 1.0, https://www.openstreetmap.org/copyright"


static func text() -> String:
	var out: PackedStringArray = PackedStringArray([OURS, "\n\nGODOT ENGINE\n", Engine.get_license_text()])
	out.append("\n\nPARTS INSIDE THE ENGINE\n")
	for part: Dictionary in Engine.get_copyright_info():
		var names: PackedStringArray = PackedStringArray()
		var holders: PackedStringArray = PackedStringArray()
		for p: Dictionary in (part["parts"] as Array):
			if not names.has(str(p["license"])):
				names.append(str(p["license"]))
			for who: Variant in (p["copyright"] as Array):
				holders.append(str(who))
		out.append("%s: %s. Copyright %s" % [str(part["name"]), ", ".join(names), "; ".join(holders)])
	out.append("\n\nLICENCE TEXTS")
	var texts: Dictionary = Engine.get_license_info()
	for name: Variant in texts.keys():
		out.append("\n%s\n%s" % [str(name), str(texts[name])])
	var font: String = FileAccess.get_file_as_string(OFL_PATH)
	if font != "":
		out.append("\nOVERPASS FONT LICENCE\n" + font)
	for path: String in ["res://assets/fonts/OFL-space-grotesk.txt", "res://assets/fonts/OFL-figtree.txt", "res://assets/fonts/OFL-inter.txt", "res://assets/fonts/OFL-plus-jakarta-sans.txt"]:
		var additional: String = FileAccess.get_file_as_string(path)
		if not additional.is_empty():
			out.append("\n" + additional)
	return "\n".join(out)
