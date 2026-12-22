class_name TestHelpTopics
extends RefCounted
## The Help page search.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(HelpTopics.search("").size() == HelpTopics.TOPICS.size(), "Help: an empty search shows every topic")
	var undo: Array[Dictionary] = HelpTopics.search("undo")
	assert_fn.call(undo.size() >= 1 and "Undo" in str(undo[0]["title"]), "Help: searching undo finds the undo topic")
	assert_fn.call(HelpTopics.search("UNDO redo").size() >= 1, "Help: search ignores case and wants every word")
	assert_fn.call(HelpTopics.search("zzzqqq").is_empty(), "Help: a nonsense word finds nothing")
	var all_ok: bool = true
	for t: Dictionary in HelpTopics.TOPICS:
		if str(t["title"]).is_empty() or str(t["text"]).length() < 30:
			all_ok = false
	assert_fn.call(all_ok, "Help: every topic has a title and real text")
	var cams: Array[Dictionary] = HelpTopics.search("f6")
	assert_fn.call(cams.size() == 1, "Help: the camera topic mentions the camera places")
