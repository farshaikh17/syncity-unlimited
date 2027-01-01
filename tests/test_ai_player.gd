extends RefCounted
## V3-221 The AI player: it plays by the player's rules, and only programs with the secret on this computer get in.


static func run(check: Callable) -> void:
	_lists_agree(check)
	_door_is_shut(check)
	_plays_a_city(check)
	_bad_requests(check)
	_files(check)


static func _lists_agree(check: Callable) -> void:
	var names: Array[String] = []
	for t_v: Variant in (AiTools.definitions().get("tools", []) as Array):
		names.append(str((t_v as Dictionary)["name"]))
	var known: Array = AiPlayer.DOING.keys()
	names.sort()
	known.sort()
	check.call(names.size() > 15 and names == Array(known, TYPE_STRING, "", null), "Every tool an AI is told about has a line for the sign, and the other way round")
	var tools: AiTools = _tools()
	var missing: Array[String] = []
	for tool_name: String in names:
		if not tool_name in ["let_time_pass", "set_speed", "take_picture"] and str(tools.call_tool(tool_name, {}).get("error", "")).begins_with("Unknown tool"):
			missing.append(tool_name)
	check.call(missing.is_empty(), "Every tool is carried out, and none falls over without its fields (%s)" % str(missing))


static func _door_is_shut(check: Callable) -> void:
	var good: String = "POST /call HTTP/1.1\r\nHost: 127.0.0.1:47810\r\nAuthorization: Bearer abc\r\nContent-Length: 2"
	check.call(_status(good) == 0, "A request with the right secret gets in")
	check.call(_status(good.replace("abc", "abd")) == 401, "A wrong secret is refused")
	check.call(_status(good.replace("Authorization: Bearer abc\r\n", "")) == 401, "No secret is refused")
	check.call(int(AiServer.check(AiServer.parse_header(good.replace("abc", "")), "", 47810)[0]) == 401, "An empty secret never fits")
	check.call(_status(good + "\r\nOrigin: https://example.com") == 403, "A web page is refused, even with the secret")
	check.call(_status(good.replace("127.0.0.1:47810", "example.com")) == 403, "Another host name is refused")
	check.call(_status(good.replace("POST", "GET")) == 404 and _status(good.replace("/call", "/")) == 404, "There is one address only")
	for length: String in ["-1", "x", "99999999", "999999999999999999999"]:
		check.call(_status(good.replace("Content-Length: 2", "Content-Length: " + length)) == 413, "A body of length %s is refused" % length)
	var server: AiServer = AiServer.new()
	var on: bool = server.start()
	var first: String = server.secret
	server.stop()
	check.call(on and first.length() == 64 and not server.is_running() and server.secret.is_empty(), "Switching off closes the door and forgets the secret")
	server.start()
	check.call(server.secret != first, "Every time it is switched on the secret is new")
	server.stop()
	server.free()


static func _status(header: String) -> int:
	return int(AiServer.check(AiServer.parse_header(header), "abc", 47810)[0])


static func _tools() -> AiTools:
	var tools: AiTools = AiTools.new()
	tools.world = SimWorld.new(42)
	return tools


static func _plays_a_city(check: Callable) -> void:
	var tools: AiTools = _tools()
	var world: SimWorld = tools.world
	var s: Vector2i = world.terrain.find_start_tile()
	var before: int = world.funds
	var road: Dictionary = tools.call_tool("build_road", {"from": {"x": s.x - 8, "y": s.y}, "to": {"x": s.x + 8, "y": s.y}})
	check.call(road.has("text") and world.road_graph.has_road(s) and world.funds < before, "An AI builds a road and pays for it")
	check.call(tools.call_tool("build", {"id": "coal_plant", "x": s.x + 7, "y": s.y + 1}).has("text"), "It builds a power plant")
	var lonely: String = str(tools.call_tool("build", {"id": "wind_turbine", "x": s.x, "y": s.y + 3}).get("text", ""))
	var beside: String = str(tools.call_tool("build", {"id": "wind_turbine", "x": s.x, "y": s.y + 1}).get("text", ""))
	check.call(lonely.contains("does not touch a road") and beside.contains("Built") and not beside.contains("does not touch"), "It hears when a building stands away from the road")
	var homes: Dictionary = tools.call_tool("zone", {"x": s.x - 8, "y": s.y - 3, "width": 8, "height": 3, "use": "homes"})
	check.call(str(homes.get("text", "")).contains("building plots") and not str(homes["text"]).contains("0 building plots"), "It zones homes and hears how many plots there are")
	tools.call_tool("zone", {"x": s.x + 1, "y": s.y - 3, "width": 6, "height": 3, "use": "industry"})
	for day: int in range(world.ticks_per_month * 4):
		world.tick()
	check.call(world.demand_model.pop_total > 0 and int(tools.report()["people"]) == world.demand_model.pop_total, "People move into the AI's city (%d)" % world.demand_model.pop_total)
	var locked: Dictionary = tools.call_tool("build", {"id": "nuclear_plant", "x": s.x, "y": s.y + 3})
	check.call(not str(locked.get("error", "")).contains("Locked"), "Nothing is locked for an AI either: no level, no unlock")
	world.funds = 0
	var poor: Dictionary = tools.call_tool("build", {"id": "coal_plant", "x": s.x - 4, "y": s.y + 1})
	check.call(poor.has("error") and world.funds == 0, "Without money it can't build, and it hears why (%s)" % str(poor.get("error", "")))
	var map: String = str(tools.call_tool("look_at_map", {"x": s.x - 10, "y": s.y - 5, "width": 20, "height": 10})["text"])
	check.call(map.contains("#") and map.contains("PP"), "The map it reads shows the road and the power plant")
	check.call(str(tools.call_tool("look_at_map", {})["text"]).length() < 8000, "The whole map fits in a short text")


static func _bad_requests(check: Callable) -> void:
	var tools: AiTools = _tools()
	var before: String = tools.world.state_hash()
	var bad: Array[Array] = [
		["build_road", {"from": 5, "to": "x"}], ["build_road", {"from": {"x": 1e30, "y": NAN}, "to": {"x": -5, "y": 3}}], ["build_road", {"from": {"x": 1, "y": 1}, "to": {"x": 9, "y": 1}, "type": "motorway"}],
		["zone", {"x": 1, "y": 1, "width": -4, "height": 1e18, "use": "homes"}], ["zone", {"x": 1, "y": 1, "width": 4, "height": 4, "use": "NONE"}],
		["build", {"id": "../../save", "x": 1, "y": 1}], ["build", {"id": null}], ["set_tax", {"who": "mayor", "percent": 5}], ["set_rule", {"id": "x"}],
		["take_loan", {"amount": 1000000}], ["change_junction", {"x": 1, "y": 1, "to": "bomb"}], ["build_transport_line", {"mode": "rocket", "stops": [1, 2]}], ["build_transport_line", {"mode": "bus", "stops": {}}],
		["set_funding", {"department": "army", "percent": 100}], ["bulldoze", {}], ["remove_transport_line", {"line": 99}], ["quit", {}],
	]
	var accepted: Array[String] = []
	for request: Array in bad:
		if not tools.call_tool(str(request[0]), request[1] as Dictionary).has("error"):
			accepted.append(str(request))
	check.call(accepted.is_empty(), "Nonsense gets an explanation, not a crash (%s)" % ", ".join(accepted))
	check.call(tools.world.state_hash() == before, "And it changes nothing in the city")


static func _files(check: Callable) -> void:
	check.call(AiSetup.write_files(), "The files for AI programs are written")
	var zip: ZIPReader = ZIPReader.new()
	var opened: bool = zip.open(AiSetup.EXTENSION) == OK
	var manifest: Dictionary = JSON.parse_string(zip.read_file("manifest.json").get_string_from_utf8()) as Dictionary if opened else {}
	check.call(opened and zip.get_files().has("server/index.js") and zip.get_files().has("server/ai_tools.json") and str(manifest.get("name", "")) == "syncity-unlimited", "The package for the Claude app has its description, helper and tools")
	zip.close()
	var ok: bool = AiSetup.write_connection(1234, "x")
	AiSetup.forget_connection()
	check.call(ok and not FileAccess.file_exists(AiSetup.CONNECTION), "The address file goes away again")
