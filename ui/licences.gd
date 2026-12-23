class_name Licences
extends RefCounted
## The words of the "Credits and licences" page (V3-98). The engine's licences come from the engine itself, so they are always
## those of the version the game was built with.

const OFL_PATH: String = "res://assets/fonts/OFL.txt"

const OURS: String = "Syncity Unlimited\n\nThe buildings, textures, pictures, icon, music and streets of this game were made for it and are dedicated to the public domain (CC0 1.0).\nThe lettering is the Overpass typeface by Red Hat and the Overpass authors, under the SIL Open Font License 1.1.\nThe game is built with the Godot Engine."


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
	return "\n".join(out)
