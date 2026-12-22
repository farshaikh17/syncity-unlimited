class_name TestCrashLog
extends RefCounted
## A run that never closed leaves a report; a normal close leaves nothing.


static func run(assert_fn: Callable) -> void:
	var flag: String = "user://test_running.flag"
	var report: String = "user://test_crash.txt"
	var logs: String = "user://test_logs"
	CrashLog.end(flag)
	assert_fn.call(not CrashLog.begin(flag, report, logs), "The first start is not taken for a crash")
	CrashLog.end(flag)
	assert_fn.call(not CrashLog.begin(flag, report, logs), "A normal close leaves nothing to report")
	DirAccess.make_dir_recursive_absolute(logs)
	var f: FileAccess = FileAccess.open(logs.path_join("godot2026.log"), FileAccess.WRITE)
	f.store_string("line one\nthe last thing that happened")
	f.close()
	assert_fn.call(CrashLog.begin(flag, report, logs), "A run that never closed is noticed at the next start")
	var text: String = FileAccess.get_file_as_string(report)
	assert_fn.call(text.contains("the last thing that happened") and text.contains(CrashLog.version()), "The report holds the version and the end of the log")
	CrashLog.end(flag)
	DirAccess.remove_absolute(logs.path_join("godot2026.log"))
	DirAccess.remove_absolute(logs)
	DirAccess.remove_absolute(report)
