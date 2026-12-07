extends TestSuite
## FPS1: what the frame-rate readout says, and in which colour (FrameRateReadout.describe and tier, pure). The frames
## per second of the last half second, rounded, as "60 FPS"; the slowest single frame of the last two seconds, rounded
## to a millisecond, as "slowest 22 ms"; white (the HUD's text colour) at 55 FPS or more, yellow below 55, red below
## 30 - by the number shown, so the colour never disagrees with it.


func test_the_words() -> void:
	var d := FrameRateReadout.describe(30, 0.5, 1.0 / 60.0)
	assert_eq(d.rate, "60 FPS", "30 frames in half a second")
	assert_eq(d.slowest, "slowest 17 ms", "a 16.7 ms frame, to the millisecond")
	assert_eq(d.tier, 0, "white")
	d = FrameRateReadout.describe(25, 0.5, 0.125)
	assert_eq([d.rate, d.slowest, d.tier], ["50 FPS", "slowest 125 ms", 1], "a hitch: 50 FPS in yellow")
	d = FrameRateReadout.describe(8, 0.5, 0.0625)
	assert_eq([d.rate, d.slowest, d.tier], ["16 FPS", "slowest 63 ms", 2], "16 FPS in red (62.5 ms rounds up)")
	d = FrameRateReadout.describe(72, 0.5, 0.0069)
	assert_eq([d.rate, d.slowest, d.tier], ["144 FPS", "slowest 7 ms", 0], "a fast screen")
	d = FrameRateReadout.describe(1, 1.5, 1.5)
	assert_eq([d.rate, d.slowest, d.tier], ["1 FPS", "slowest 1500 ms", 2], "one frame that took a second and a half")


func test_the_frames_per_second_are_frames_over_time_rounded() -> void:
	assert_eq(FrameRateReadout.describe(31, 0.5166, 0.017).rate, "60 FPS", "a half second that ran one frame long")
	assert_eq(FrameRateReadout.describe(27, 0.5, 0.02).rate, "54 FPS", "54")
	assert_eq(FrameRateReadout.describe(109, 2.0, 0.02).rate, "55 FPS", "54.5 rounds to 55")
	assert_eq(FrameRateReadout.describe(0, 0.0, 0.0).rate, "0 FPS", "nothing counted (no division by zero)")


func test_the_colour_tiers() -> void:
	var cases := {240: 0, 60: 0, 55: 0, 54: 1, 45: 1, 30: 1, 29: 2, 10: 2, 0: 2}
	for fps: int in cases:
		assert_eq(FrameRateReadout.tier(fps), cases[fps], "%d FPS" % fps)
	assert_eq([FrameRateReadout.FINE_FPS, FrameRateReadout.BAD_FPS], [55, 30], "yellow below 55, red below 30")
	# by the number shown: 54.5 shows as 55 and is white, 54.4 shows as 54 and is yellow
	assert_eq(FrameRateReadout.describe(109, 2.0, 0.02).tier, 0, "55 shown: white")
	assert_eq(FrameRateReadout.describe(272, 5.0, 0.02).tier, 1, "54 shown: yellow")
	assert_eq(FrameRateReadout.describe(149, 5.0, 0.04).tier, 1, "30 shown (29.8): yellow")
	assert_eq(FrameRateReadout.describe(147, 5.0, 0.04).tier, 2, "29 shown (29.4): red")


func test_the_colours() -> void:
	var c := FrameRateReadout.COLORS
	assert_eq(c.size(), 3, "one colour per tier")
	assert_eq(c[0], UiKit.TEXT, "fine: the HUD's text colour")
	assert_eq(c[2], UiKit.BAD, "red: the UI's red")
	var yellow: Color = c[1]
	assert_true(yellow.r > 0.9 and yellow.g > 0.75 and yellow.b < 0.45, "yellow is yellow (%s)" % yellow)
	assert_true(absf(yellow.g - (c[2] as Color).g) > 0.3, "and far from the red")
