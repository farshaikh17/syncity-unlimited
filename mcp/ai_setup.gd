class_name AiSetup
extends RefCounted
## The files an AI program needs to find the game: the address with its secret while the AI player is on, and the small helper
## program (mcp/bridge/index.js) that the AI program starts. Packed as Syncity.mcpb the Claude app installs it with one click.

const DIR: String = "user://ai"
const CONNECTION: String = "user://ai/connection.json"
const EXTENSION: String = "user://ai/Syncity.mcpb"
const HELPER: String = "res://mcp/bridge/index.js"
const README: String = """These files let an AI program on this computer play Syncity Unlimited.

Claude app: open Syncity.mcpb with it and press Install.

Other AI programs that can use MCP servers: add a server with the command "node" and the path of index.js in this
folder. It needs Node.js 18 or newer from nodejs.org. For Claude Code, for example:
  claude mcp add syncity -- node "%s"

In the game, switch on "AI player" in the menu each time you want an AI to play.
"""


static func write_connection(port: int, secret: String) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	forget_connection()
	var f: FileAccess = FileAccess.open(CONNECTION, FileAccess.WRITE)
	if f == null:
		return false
	# On Windows the folder already belongs to this user alone.
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(CONNECTION, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	f.store_string(JSON.stringify({"port": port, "secret": secret}))
	f.close()
	return FileAccess.get_open_error() == OK


static func forget_connection() -> void:
	if FileAccess.file_exists(CONNECTION):
		DirAccess.remove_absolute(CONNECTION)


## Writes the helper and the package for the Claude app. Returns false when the disk refuses.
static func write_files() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var helper: PackedByteArray = FileAccess.get_file_as_bytes(HELPER)
	var tools: PackedByteArray = FileAccess.get_file_as_bytes(AiTools.TOOLS_PATH)
	if helper.is_empty() or tools.is_empty():
		return false
	var index_path: String = DIR.path_join("index.js")
	if not (_write(index_path, helper) and _write(DIR.path_join("ai_tools.json"), tools)
			and _write(DIR.path_join("README.txt"), (README % ProjectSettings.globalize_path(index_path)).to_utf8_buffer())):
		return false
	var zip: ZIPPacker = ZIPPacker.new()
	if zip.open(EXTENSION) != OK:
		return false
	var ok: bool = true
	for entry: Array in [["manifest.json", JSON.stringify(manifest(), "  ").to_utf8_buffer()], ["server/index.js", helper], ["server/ai_tools.json", tools]] as Array[Array]:
		ok = zip.start_file(str(entry[0])) == OK and zip.write_file(entry[1] as PackedByteArray) == OK and zip.close_file() == OK and ok
	return zip.close() == OK and ok


static func manifest() -> Dictionary:
	var tools: Array[Dictionary] = []
	for t_v: Variant in (AiTools.definitions().get("tools", []) as Array):
		tools.append({"name": (t_v as Dictionary)["name"], "description": (t_v as Dictionary)["description"]})
	return {
		"manifest_version": "0.3", "name": "syncity-unlimited", "display_name": "Syncity Unlimited", "version": "1.0.0",
		"description": "Lets Claude play the city that is open in Syncity Unlimited on this computer.",
		"author": {"name": "Syncity Unlimited"},
		"server": {"type": "node", "entry_point": "server/index.js", "mcp_config": {"command": "node", "args": ["${__dirname}/server/index.js", ProjectSettings.globalize_path(CONNECTION)]}},
		"tools": tools,
		"compatibility": {"runtimes": {"node": ">=18.0.0"}},
	}


static func _write(path: String, bytes: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	return f != null and f.store_buffer(bytes)
