extends TestSuite
## ARM1: no skin through the armour, rendered. tests/support/armour_skin_probe.tscn in a child Godot under Xvfb with the
## Compatibility renderer (opengl3, two llvmpipe threads, 256x256): every armour piece but the trinkets, on the giant
## at his fullest build (brawn and girth 1: the most skin to keep in), in the stand, the run's stride, the jump's
## crouch and the stomp, seen from his front-left and from behind-right, a leg's or an arm's pair one half at a time.
## The skin of the regions the piece's slot covers that shows inside the piece's silhouette and less than the probe's
## BAND_M in front of it is skin through the piece (docs/systems/ARM1.md, "Measured"); per piece it is at most
## MAX_SHARE of the silhouette summed over the frames and MAX_WORST_PX in any one frame (the calves showed through
## the greaves before SkinCover sank the skin under them). Without xvfb-run it is skipped with a note.

const PROBE := "res://tests/support/armour_skin_probe.tscn"
const CHILD_TIMEOUT_S := 900
const PREFIX := "ARMOUR_SKIN "
const POSES := "idle,run_b,crouch,stomp"
const BUILDS := "1:1"
const YAWS := "30,150"
## The share of a piece's silhouette that may be skin in front of it, summed over its frames, and the most skin pixels
## one frame may show (measured at 256 x 256: docs/systems/ARM1.md).
## Measured after, these frames: at most 0.0084 and 151 px (the helms: the face seen through the helm's opening, in
## front of its far inside); before, 613 px in one frame (the wayfarer's tunic).
const MAX_SHARE := 0.011
const MAX_WORST_PX := 180
## The legs pieces (the owner's report) are held to less: measured after at most 0.00032 and 35 px, before 0.00052 and
## 52 px.
const MAX_LEGS_SHARE := 0.00045
const MAX_LEGS_WORST_PX := 45


static func _have(tool: String) -> bool:
	var out: Array = []
	return OS.execute("sh", ["-c", "command -v %s" % tool], out, true) == 0


static func _pieces() -> String:
	var ids := PackedStringArray()
	for sid: String in Armour.set_ids():
		for id: Variant in Armour.set_pieces(sid):
			if str(Armour.piece(str(id)).slot) != "trinket":
				ids.append(str(id))
	return ",".join(ids)


func test_no_skin_shows_through_any_piece() -> void:
	if not _have("xvfb-run"):
		print("    test_armour_skin: skipped - xvfb-run is not installed (the rendered check needs a display)")
		return
	var args := PackedStringArray(["LP_NUM_THREADS=2", "timeout", str(CHILD_TIMEOUT_S), "xvfb-run", "-a", "-s",
		"-screen 0 1280x720x24", OS.get_executable_path(), "--path", ProjectSettings.globalize_path("res://"),
		"--rendering-driver", "opengl3", "--resolution", "256x256", "--audio-driver", "Dummy", PROBE, "--",
		"--pieces=" + _pieces(), "--poses=" + POSES, "--builds=" + BUILDS, "--yaws=" + YAWS,
		"--watchdog=%d" % (CHILD_TIMEOUT_S - 10)])
	var output: Array = []
	var code := OS.execute("env", args, output, true)
	var text := "\n".join(output)
	var line := ""
	var errors := PackedStringArray()
	for l in text.split("\n"):
		if l.begins_with(PREFIX):
			line = l.substr(PREFIX.length()).strip_edges()
		elif l.contains("SHADER ERROR") or l.contains("SCRIPT ERROR"):
			errors.append(l.strip_edges())
	assert_eq(code, 0, "the probe ran (exit %d)" % code)
	assert_eq(errors, PackedStringArray(), "no shader or script error")
	var r: Variant = JSON.parse_string(line)
	assert_true(typeof(r) == TYPE_DICTIONARY and not (r as Dictionary).has("error"), "it reported: %s" % (line if line != "" else text.right(800)))
	if typeof(r) != TYPE_DICTIONARY or (r as Dictionary).has("error"):
		return
	assert_true(bool(r.hiding), "the skin's hiding under armour is on")
	var pieces: Dictionary = r.pieces
	assert_eq(pieces.size(), _pieces().split(",").size(), "every piece measured")
	var worst := PackedStringArray()
	for id: String in pieces:
		var p: Dictionary = pieces[id]
		assert_false(p.has("error"), "%s: %s" % [id, str(p.get("error", ""))])
		var legs := str(p.slot) == "legs"
		var share := float(p.skin) / maxf(1.0, float(p.area))
		assert_true(int(p.area) > 0, "%s draws" % id)
		assert_true(share <= (MAX_LEGS_SHARE if legs else MAX_SHARE), "%s: %.4f of it is skin through it (%s)" % [id, share, str(p)])
		assert_true(int(p.worst[0]) <= (MAX_LEGS_WORST_PX if legs else MAX_WORST_PX),
			"%s: at most %d px of skin through it in a frame (%s)" % [id, MAX_LEGS_WORST_PX if legs else MAX_WORST_PX, str(p.worst)])
		if int(p.worst[0]) > 0:
			worst.append("%s %d" % [id.trim_prefix("armour."), int(p.worst[0])])
	print("    test_armour_skin: %d frames on %s; the most skin through a piece in a frame: %s" % [int(r.frames),
		str(r.adapter), ", ".join(worst)])
