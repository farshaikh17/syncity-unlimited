class_name AiServer
extends Node
## V3-221 The door through which an AI program on this computer reaches the game: one address, POST /call, with
## {"tool": "...", "arguments": {...}} in and {"ok": true, "text": "..."} out. mcp/bridge/index.js speaks MCP and calls it.
##
## Safety rules, please keep them:
## - Listens on 127.0.0.1 only, so no other computer can connect.
## - Needs a secret that is new every time it is switched on. Only programs of this Windows user can read it.
## - Refuses every request that comes from a web page (they carry an Origin header) or that names another host.
## - Knows only the tools in AiTools. There is no way to reach files, settings or programs.

signal called(tool_name: String)

const FIRST_PORT: int = 47810
const PORTS_TO_TRY: int = 20
const MAX_HEADER: int = 16_384
const MAX_BODY: int = 262_144
const MAX_CONNECTIONS: int = 8
const SECONDS_TO_SEND: float = 5.0

## Takes (tool name, arguments) and gives back {"text", "image"?} or {"error"}. It may await.
var handler: Callable
var port: int = 0
var secret: String = ""
var _tcp: TCPServer = TCPServer.new()
var _open: Array[Dictionary] = [] # {"peer", "data", "age"}
var _busy: bool = false


func start() -> bool:
	stop()
	for i: int in range(PORTS_TO_TRY):
		if _tcp.listen(FIRST_PORT + i, "127.0.0.1") == OK:
			port = FIRST_PORT + i
			secret = Crypto.new().generate_random_bytes(32).hex_encode()
			return true
	return false


func stop() -> void:
	_tcp.stop()
	for c: Dictionary in _open:
		(c["peer"] as StreamPeerTCP).disconnect_from_host()
	_open.clear()
	port = 0
	secret = ""


func is_running() -> bool:
	return _tcp.is_listening()


func _process(delta: float) -> void:
	if not _tcp.is_listening():
		return
	while _tcp.is_connection_available():
		var peer: StreamPeerTCP = _tcp.take_connection()
		if _open.size() >= MAX_CONNECTIONS:
			peer.disconnect_from_host()
		else:
			_open.append({"peer": peer, "data": PackedByteArray(), "age": 0.0})
	for i: int in range(_open.size() - 1, -1, -1):
		if i < _open.size() and _read(_open[i], delta):
			_open.remove_at(i)


## Reads what has arrived. True when this connection needs no more reading: answered, handed on or closed.
func _read(c: Dictionary, delta: float) -> bool:
	var peer: StreamPeerTCP = c["peer"] as StreamPeerTCP
	peer.poll()
	c["age"] = float(c["age"]) + delta
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or float(c["age"]) > SECONDS_TO_SEND:
		peer.disconnect_from_host()
		return true
	var waiting: int = peer.get_available_bytes()
	if waiting <= 0:
		return false
	var got: Array = peer.get_partial_data(mini(waiting, MAX_BODY))
	var data: PackedByteArray = c["data"] as PackedByteArray
	data.append_array(got[1] as PackedByteArray)
	c["data"] = data
	var end: int = _header_end(data)
	if end < 0:
		if data.size() > MAX_HEADER:
			_answer(peer, 431, {"ok": false, "text": "Header too long"})
			return true
		return false
	var request: Dictionary = parse_header(data.slice(0, end).get_string_from_ascii())
	var problem: Array = check(request, secret, port)
	if int(problem[0]) != 0:
		_answer(peer, int(problem[0]), {"ok": false, "text": str(problem[1])})
		return true
	var length: int = int(request["length"])
	if data.size() < end + 4 + length:
		return false
	_handle(peer, data.slice(end + 4, end + 4 + length).get_string_from_utf8())
	return true


static func _header_end(data: PackedByteArray) -> int:
	var at: int = data.find(13)
	while at >= 0 and at + 3 < data.size() and at <= MAX_HEADER:
		if data[at + 1] == 10 and data[at + 2] == 13 and data[at + 3] == 10:
			return at
		at = data.find(13, at + 1)
	return -1


## {method, path, host, origin, secret, length}; length is -1 when it is missing or not a number.
static func parse_header(text: String) -> Dictionary:
	var lines: PackedStringArray = text.split("\r\n")
	var first: PackedStringArray = lines[0].split(" ")
	var fields: Dictionary = {}
	for i: int in range(1, lines.size()):
		var colon: int = lines[i].find(":")
		if colon > 0:
			fields[lines[i].left(colon).strip_edges().to_lower()] = lines[i].substr(colon + 1).strip_edges()
	var length: String = str(fields.get("content-length", ""))
	return {
		"method": first[0], "path": first[1] if first.size() > 1 else "", "host": str(fields.get("host", "")).to_lower(),
		"from_web": fields.has("origin") or fields.has("sec-fetch-site"), "secret": str(fields.get("authorization", "")).trim_prefix("Bearer "),
		"length": int(length) if length.is_valid_int() and length.length() < 9 else -1,
	}


## [0, ""] when the request may go on, otherwise the HTTP status and the reason.
static func check(request: Dictionary, wanted_secret: String, own_port: int) -> Array:
	if bool(request["from_web"]):
		return [403, "Web pages can't use the game"]
	if not str(request["host"]) in ["127.0.0.1:%d" % own_port, "localhost:%d" % own_port]:
		return [403, "Wrong host"]
	var given: PackedByteArray = str(request["secret"]).to_utf8_buffer()
	if wanted_secret.is_empty() or not Crypto.new().constant_time_compare(wanted_secret.to_utf8_buffer(), given):
		return [401, "Wrong secret. Switch the AI player off and on in the game"]
	if str(request["method"]) != "POST" or str(request["path"]) != "/call":
		return [404, "Only POST /call is here"]
	var length: int = int(request["length"])
	if length < 0 or length > MAX_BODY:
		return [413, "Body missing or too long"]
	return [0, ""]


func _handle(peer: StreamPeerTCP, body: String) -> void:
	var json: JSON = JSON.new()
	var ok: bool = json.parse(body) == OK and json.data is Dictionary
	if not ok or not ((json.data as Dictionary).get("tool") is String) or not ((json.data as Dictionary).get("arguments", {}) is Dictionary):
		_answer(peer, 400, {"ok": false, "text": "Send {\"tool\": \"name\", \"arguments\": {}}"})
		return
	if _busy:
		_answer(peer, 200, {"ok": false, "text": "The game is still working on the last request. Try again in a moment."})
		return
	_busy = true
	var tool_name: String = str((json.data as Dictionary)["tool"])
	called.emit(tool_name)
	@warning_ignore("redundant_await")
	var result: Dictionary = await handler.call(tool_name, (json.data as Dictionary).get("arguments", {}))
	_busy = false
	var out: Dictionary = {"ok": not result.has("error"), "text": str(result.get("error", result.get("text", "")))}
	if result.has("image"):
		out["image"] = result["image"]
	_answer(peer, 200, out)


func _answer(peer: StreamPeerTCP, status: int, out: Dictionary) -> void:
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var body: PackedByteArray = JSON.stringify(out).to_utf8_buffer()
	var head: String = "HTTP/1.1 %d %s\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [status, "OK" if status == 200 else "Refused", body.size()]
	_send(peer, head.to_ascii_buffer() + body)


## A picture is bigger than the system takes at once, so it goes out over some frames.
func _send(peer: StreamPeerTCP, bytes: PackedByteArray) -> void:
	var at: int = 0
	var began: int = Time.get_ticks_msec()
	while at < bytes.size() and Time.get_ticks_msec() - began < 10_000:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return
		var sent: Array = peer.put_partial_data(bytes.slice(at, at + 65_536))
		if int(sent[0]) != OK:
			return
		at += int(sent[1])
		if int(sent[1]) == 0:
			await get_tree().process_frame
	# Closing at once could cut off what is still on its way, so the other side closes first or a second passes.
	var waited: int = Time.get_ticks_msec()
	while peer.get_status() == StreamPeerTCP.STATUS_CONNECTED and Time.get_ticks_msec() - waited < 1000:
		await get_tree().process_frame
		peer.poll()
	peer.disconnect_from_host()
