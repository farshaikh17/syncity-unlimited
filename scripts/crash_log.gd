class_name CrashLog
extends RefCounted
## Notices when the game didn't close properly last time and keeps a report about it: version, computer, and the end of the log.

const FLAG_PATH: String = "user://running.flag"
const REPORT_PATH: String = "user://last_crash.txt"
const LOG_DIR: String = "user://logs"
const LOG_LINES: int = 200


## Marks the game as running. Returns true when the last run ended without closing, and then writes the report.
static func begin(flag_path: String = FLAG_PATH, report_path: String = REPORT_PATH, log_dir: String = LOG_DIR) -> bool:
	var crashed: bool = FileAccess.file_exists(flag_path)
	if crashed:
		_write_report(report_path, FileAccess.get_file_as_string(flag_path), _last_log(log_dir))
	var flag: FileAccess = FileAccess.open(flag_path, FileAccess.WRITE)
	if flag != null:
		flag.store_string("Started %s" % Time.get_datetime_string_from_system(false, true))
	return crashed


## The game is closing the normal way.
static func end(flag_path: String = FLAG_PATH) -> void:
	if FileAccess.file_exists(flag_path):
		DirAccess.remove_absolute(flag_path)


static func open_folder() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


static func _write_report(path: String, started: String, log_text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_line("Syncity Unlimited %s did not close properly." % version())
	file.store_line(started)
	file.store_line("Computer: %s, %s, %d threads" % [OS.get_name(), OS.get_processor_name(), OS.get_processor_count()])
	file.store_line("Graphics: %s, driver %s" % [RenderingServer.get_video_adapter_name(), " ".join(OS.get_video_adapter_driver_info())])
	file.store_line("")
	file.store_line("End of the log:")
	file.store_string(log_text)


## Godot moves the log of the run before to a name with its date, so the newest of those belongs to the run that broke.
static func _last_log(log_dir: String) -> String:
	var newest: String = ""
	var newest_time: int = -1
	for file_name: String in DirAccess.get_files_at(log_dir) if DirAccess.dir_exists_absolute(log_dir) else PackedStringArray():
		if file_name == "godot.log" or not file_name.ends_with(".log"):
			continue
		var t: int = FileAccess.get_modified_time(log_dir.path_join(file_name))
		if t > newest_time:
			newest_time = t
			newest = log_dir.path_join(file_name)
	if newest.is_empty():
		return "(no log was found)"
	var lines: PackedStringArray = FileAccess.get_file_as_string(newest).split("\n")
	return "\n".join(lines.slice(maxi(0, lines.size() - LOG_LINES)))
