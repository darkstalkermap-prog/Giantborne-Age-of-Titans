class_name ReportSender
extends RefCounted
## REPORT1: sends a report from the pause menu's "Send a report" (docs/systems/REPORT1.md), once.
##
## On the Web it hands the report, as one line of JSON, to the page: window.giantbornReport.send(text) (web/launcher.html,
## the only code that reaches the page's document store) answers with a Promise of one status, read back through a
## JavaScriptBridge callback:
##   "sent:<id>"        the store took it (outcome "sent");
##   "no_store"         the page has no store (another host, a plain browser);
##   "refused:<code>"   the store said no (not the artifact's owner, the store full, too many writes);
##   "failed:<code>"    anything else (no answer in time, the store unreachable).
## Anything but "sent:" - and a page without the function, and no answer within WAIT_S - copies the report to the
## clipboard instead (outcome "copied", DisplayServer.clipboard_set); on the Web it is also copied as Send is pressed,
## while the press still lets the page write the clipboard. Outside the Web there is no store: the report is
## copied and also saved under user://reports/ (outcome "file").
## One send at a time: send() while one is in flight returns that one.

signal finished(outcome: Dictionary)

## The page's function (web/launcher.html).
const BRIDGE := "giantbornReport"
const SAVE_DIR := "user://reports"
## The longest the game waits for the page's answer; the page gives up first (its own waits add up to about a minute).
const WAIT_S := 90.0

## Tests: where a report is saved outside the Web. Put it back to SAVE_DIR after use.
static var save_dir := SAVE_DIR
## Tests: (text: String) -> void, called instead of the clipboard. Put it back to Callable() after use.
static var copy_hook := Callable()

static var _current: ReportSender = null

## True until the outcome is known.
var busy := false
## {"status": "sent" | "copied", "detail": the page's status or "no_store", "id": the stored document's id (sent),
## "file": where it was saved (outside the Web)}; {} while busy.
var outcome: Dictionary = {}
## The report as sent, copied and saved.
var json_text := ""
var _callback: Variant = null   ## the page's answer (a JavaScriptBridge callback), kept alive until it comes
var _timer: SceneTreeTimer = null


## Sends `report` (the tree times the wait for the page). A send still in flight is returned instead of a new one.
static func send(report: Dictionary, tree: SceneTree) -> ReportSender:
	if _current != null and _current.busy:
		return _current
	var s := ReportSender.new()
	_current = s
	s._start(ReportBuilder.json(report), tree)
	return s


## The send in flight (null when none is).
static func in_flight() -> ReportSender:
	return _current if _current != null and _current.busy else null


func _start(text: String, tree: SceneTree) -> void:
	busy = true
	json_text = text
	if OS.has_feature("web"):
		# A browser lets a page write the clipboard only soon after a press, and the page's answer can come a minute
		# later: the copy is made now, while Send's press is fresh (a report that is sent stays on the clipboard too).
		copy(json_text)
		var bridge: Variant = JavaScriptBridge.get_interface(BRIDGE)
		if bridge != null:
			_callback = JavaScriptBridge.create_callback(_on_page_answer)
			var promise: Variant = bridge.send(json_text)
			if promise != null:
				promise.then(_callback)
				if tree != null:
					_timer = tree.create_timer(WAIT_S, true, false, true)
					_timer.timeout.connect(_finish.bind("failed:timeout"))
				return
	_finish("no_store")


func _on_page_answer(args: Array) -> void:
	_finish(str(args[0]) if not args.is_empty() else "failed:no_answer")


## The outcome of `status` (the page's, or "no_store"): kept, or the report copied (and saved outside the Web).
func _finish(status: String) -> void:
	if not busy:
		return   # already answered (a late answer after the wait ran out)
	busy = false
	if status.begins_with("sent:"):
		outcome = {"status": "sent", "detail": status, "id": status.substr(5)}
	else:
		outcome = {"status": "copied", "detail": status}
		copy(json_text)
		if not OS.has_feature("web"):
			outcome["file"] = save(json_text)
	finished.emit(outcome)


## Puts `text` on the clipboard (where the display has one).
static func copy(text: String) -> void:
	if copy_hook.is_valid():
		copy_hook.call(text)
	elif DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)


## Saves `text` as save_dir/report_<UTC date>_<time>.json (a second one in the same second gets _2, _3, ...). Returns
## its path, or "" when it could not be written.
static func save(text: String) -> String:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var stamp := Time.get_datetime_string_from_system(true).replace("-", "").replace(":", "").replace("T", "_")
	var path := save_dir.path_join("report_%s.json" % stamp)
	var n := 1
	while FileAccess.file_exists(path):
		n += 1
		path = save_dir.path_join("report_%s_%d.json" % [stamp, n])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(text)
	f.close()
	return path
