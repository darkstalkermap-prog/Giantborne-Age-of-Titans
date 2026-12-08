#!/usr/bin/env bash
# The definition-of-done sequence of the M2-M5 plan (§1.1), failing on the first bad step:
#   1. import   2. build scenes (only with --only=... or --build)   3. import again
#   4. full test suite, silent (--no-audio; audio suites switch audio on for their own tests),
#      plus the slow suites with --slow and the gate tier with --gate; with --slow it also compiles every
#      script (tests/slow/test_scripts_compile.gd, moved out of the default tier by A2; without --slow a
#      NOTE line before CHECK PASSED names what the plain run left out);
#      the suite times are printed and kept in .userdata/check/suite_times.txt; B4: the titans' balance duels
#      (tests/titans) run as a second process after the others with --gate or --titans (their own log,
#      tests_titans.log, their own time limit and their own budget: 40 minutes beside the gate's 50; F2-7)
#   5. 120 s autoplay with 0 errors; a soak of 120 s or more must also break a fence, fill the
#      debris pool and award loot (the M1 breakable path stays covered; M2 gate)
#
# Usage: tools/check.sh [--slow] [--gate] [--titans] [--audio] [--giant] [--giant-full] [--people] [--people-full] [--web-tools]
#                       [--require] [--strict-times]
#                       [--only=<builder>[,<builder>]] [--build] [--build-args=<args>] [--autoplay=SECONDS]
#   --only=...    rebuild the named scene builders (before P04's builder split: all of them)
#   --build       rebuild every scene
#   --build-args=...  extra arguments for the builders, after "--" (P25: --build-args=--chunks=c2_6,c3_6
#                 makes the world builder rebuild those chunks and their eight neighbours); a build
#                 that ran the world builder is followed by the world's seam check on the chunks it
#                 rebuilt (tools/world/seam_check.gd: heights equal across the seams, no walkable border
#                 face over 35 degrees)
#   --autoplay=S  soak length in seconds (default 120; 0 skips the soak)
#   --slow        also run tests/slow (the tier's budget: 8 minutes)
#   --gate        also run tests/gate (walkthroughs, oath combinations, boss runs, soaks; P19) and the titans' duels
#   --titans      (B4) also run tests/titans, the signature titans' balance duels (Stoneback's, the Ogre King's, the
#                 Rootwarden's in his test arena and in his real grove; --gate includes them), as their own process
#   --audio       before the suites: the audio pipeline's own tests (tools/audio/test_synth.py)
#                 and build_audio.py --verify (every master and every Ogg regenerated into a
#                 temporary folder and compared with assets/audio/manifest.json, bit-exact on the
#                 reference toolchain); skipped with a note when python3, numpy or ffmpeg with
#                 libvorbis is missing. The audio asset suites run in the default suite (P19).
#   --giant       (P41, plan M10 §2.5) before the suites: the giant pipeline's tests
#                 (tools/giant/test_giant_tools.py), build_giant.py --verify --skip-bake (every giant
#                 file regenerated into a temporary folder with the cheap bake passes, AO and thickness
#                 read back from the committed tex_hi/orm.png, and compared with manifest.json:
#                 bit-exact on the reference toolchain, a Cycles map within the bake's own jitter of a
#                 texel or so) and --budget (the estimated Web share); run with the venv GIANT_VENV (default
#                 $HOME/.cache/giantborn/giant-venv) under nice -n 19; skipped with a note when the
#                 venv is missing
#   --giant-full  as --giant, but --verify re-bakes every pass, AO and thickness included (the full
#                 regeneration, about 4 minutes on a quiet machine, 15-20 on a busy one; for packages
#                 that change the bake's inputs: the body, its UVs, the skin code, the bake settings)
#   --people      (P59, plan M11 §2.8) before the suites: the people pipeline's tests
#                 (tools/giant/test_people_tools.py), build_people.py --verify --skip-bake (every file of
#                 assets/people/ regenerated into a temporary folder, the ambient occlusion read back from the
#                 committed ORM maps, and compared with assets/people/manifest.json: bit-exact, the bake is the
#                 project's own code) and --budget (the estimated Web share against 12.0 MiB); the giant's venv,
#                 under nice -n 19; skipped with a note when the venv is missing (budget: 6 minutes)
#   --people-full as --people, but --verify ray casts the ambient occlusion too (the full regeneration; for
#                 packages that change a people bake input; budget: 45 minutes)
#   --web-tools   (P49, plan M11 §3.2) before the suites: the Web tools' own tests that need no browser
#                 (node tools/web/test_launcher_parts.mjs: the launcher's own unpacking lines on packs
#                 of one to four parts; node tools/web/test_world_check.mjs --no-browser: the audio
#                 recorder's piecewise clock; P64: node tools/web/test_people_check.mjs --no-browser: the people
#                 check's judgement; C3: node tools/web/test_sfx_check.mjs: the sound check's analysis; REPORT1: node
#                 tools/web/test_report_bridge.mjs: the launcher's report bridge on stand-in stores); skipped with a
#                 note when node is missing. The tests
#                 that drive Chromium (test_audio_check, test_creator_check, test_stream_check,
#                 test_world_check, test_memory_guard) stay by hand: minutes each, a quiet machine
#   --require     (P41, plan M10 §1.1) a skipped check is a failure, not a note: a missing giant venv,
#                 a missing audio toolchain, and any suite's skip note in the test log (a line with
#                 "skipped - ": no xvfb-run for the rendered suites, no Chromium, a missing tool)
#   --strict-times (P41, plan M10 §1.7 rule 5) when the default tier takes over 75 s or the slow tier
#                 over 8 minutes, that tier runs once more and the faster run decides: over budget
#                 twice fails the check (without it, an over-budget tier only warns); both runs are
#                 recorded in suite_times.txt
# Every Godot call goes through tools/gd.sh (this worktree's own user:// folder). Logs of the
# last run are kept in .userdata/check/.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
GD="$ROOT/tools/gd.sh"
LOGS="${GB_USERDATA:-$ROOT/.userdata}/check"
mkdir -p "$LOGS"

SLOW=0
GATE=0
TITANS=0
AUDIO=0
GIANT=0
PEOPLE=0
WEB_TOOLS=0
REQUIRE=0
STRICT_TIMES=0
BUILD=""
BUILD_EXTRA=""
AUTOPLAY=120
for arg in "$@"; do
	case "$arg" in
		--slow) SLOW=1 ;;
		--gate) GATE=1; TITANS=1 ;;
		--titans) TITANS=1 ;;
		--audio) AUDIO=1 ;;
		--giant) [ "$GIANT" = "full" ] || GIANT=1 ;;
		--giant-full) GIANT=full ;;
		--people) [ "$PEOPLE" = "full" ] || PEOPLE=1 ;;
		--people-full) PEOPLE=full ;;
		--web-tools) WEB_TOOLS=1 ;;
		--require) REQUIRE=1 ;;
		--strict-times) STRICT_TIMES=1 ;;
		--only=*) BUILD="$arg" ;;
		--build) BUILD="all" ;;
		--build-args=*) BUILD_EXTRA="${arg#--build-args=}" ;;
		--autoplay=*) AUTOPLAY="${arg#--autoplay=}" ;;
		-h|--help) sed -n '2,/^set -uo pipefail/p' "$0" | sed '$d'; exit 0 ;;
		*) echo "check.sh: unknown option '$arg'" >&2; exit 2 ;;
	esac
done

# run_limited SECONDS COMMAND...: runs COMMAND, killed after SECONDS when coreutils timeout exists.
run_limited() {
	local secs="$1"
	shift
	if command -v timeout >/dev/null 2>&1; then
		timeout --kill-after=30 "$secs" "$@"
	else
		"$@"
	fi
}

fail() {
	echo "CHECK FAILED: $1" >&2
	if [ -n "${2:-}" ] && [ -f "$2" ]; then
		echo "---- last lines of $2 ----" >&2
		tail -n 40 "$2" >&2
	fi
	exit 1
}

step() {
	echo "== $1"
}

# skipped NOTE: a check that could not run. A note normally; a failure with --require (P41).
skipped() {
	echo "== $1"
	if [ "$REQUIRE" = "1" ]; then
		fail "a required check was skipped (--require): $1"
	fi
}

step "import"
run_limited 600 "$GD" --headless --path . --import >"$LOGS/import1.log" 2>&1 \
	|| fail "import exited with $?" "$LOGS/import1.log"

if [ -n "$BUILD" ]; then
	step "build scenes (${BUILD}${BUILD_EXTRA:+ $BUILD_EXTRA})"
	BUILD_ARGS=()
	if [ "$BUILD" != "all" ]; then
		BUILD_ARGS=(-- "$BUILD")
	fi
	if [ -n "$BUILD_EXTRA" ]; then
		[ ${#BUILD_ARGS[@]} -eq 0 ] && BUILD_ARGS=(--)
		# shellcheck disable=SC2206
		BUILD_ARGS+=($BUILD_EXTRA)
	fi
	# P25: the world builder needs about a minute (several on a slow machine): the limit is 1,500 s.
	run_limited 1500 "$GD" --headless --path . res://tools/build_scenes.tscn ${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"} \
		>"$LOGS/build.log" 2>&1 || fail "scene build exited with $?" "$LOGS/build.log"
	if grep -E "SCRIPT ERROR|^ERROR" "$LOGS/build.log" >/dev/null; then
		fail "errors while building scenes" "$LOGS/build.log"
	fi
	# P25: the world's seams, on the chunks the world builder rebuilt (all without --chunks=).
	if grep -q "^build_scenes: world -> " "$LOGS/build.log"; then
		SEAM_ARGS=()
		for a in $BUILD_EXTRA; do
			case "$a" in --chunks=*) SEAM_ARGS=(-- "$a") ;; esac
		done
		step "world seam check${SEAM_ARGS[1]:+ (${SEAM_ARGS[1]})}"
		run_limited 600 "$GD" --headless --path . -s res://tools/world/seam_check.gd ${SEAM_ARGS[@]+"${SEAM_ARGS[@]}"} \
			>"$LOGS/seam_check.log" 2>&1 || fail "the world's seam check failed" "$LOGS/seam_check.log"
		grep -m1 "^SEAM_CHECK" "$LOGS/seam_check.log"
	fi
fi

step "import (register new classes and resources)"
run_limited 600 "$GD" --headless --path . --import >"$LOGS/import2.log" 2>&1 \
	|| fail "second import exited with $?" "$LOGS/import2.log"

# P19: the audio pipeline (generators, bit-exact regeneration, budgets) before the suites.
if [ "$AUDIO" = "1" ]; then
	if ! command -v python3 >/dev/null 2>&1; then
		skipped "audio: SKIPPED (python3 is not installed; the generators need Python 3 and numpy)"
	elif ! python3 -c "import numpy" >/dev/null 2>&1; then
		skipped "audio: SKIPPED (numpy is not installed)"
	elif ! command -v ffmpeg >/dev/null 2>&1 || ! ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libvorbis; then
		skipped "audio: SKIPPED (ffmpeg with the libvorbis encoder is not installed)"
	else
		step "audio pipeline tests (tools/audio/test_synth.py)"
		run_limited 600 python3 tools/audio/test_synth.py >"$LOGS/audio_synth.log" 2>&1 \
			|| fail "the audio pipeline's tests failed" "$LOGS/audio_synth.log"
		step "audio regeneration (build_audio.py --verify)"
		run_limited 1800 python3 tools/audio/build_audio.py --verify >"$LOGS/audio_verify.log" 2>&1
		VERIFY_EXIT=$?
		grep -E "^(AUDIO VERIFY|TOOLCHAIN DIFFERS|CONTENT DIFFERS|SHIPPED FILE)" "$LOGS/audio_verify.log" | head -n 40
		[ "$VERIFY_EXIT" = "0" ] || fail "audio regeneration is not bit-exact" "$LOGS/audio_verify.log"
		run_limited 300 python3 tools/audio/build_audio.py --budget >"$LOGS/audio_budget.log" 2>&1 \
			|| fail "the audio is over its budget (decision 8)" "$LOGS/audio_budget.log"
		grep -E "imported size|registered SFX" "$LOGS/audio_budget.log"
	fi
fi

# P41 (plan M10 §2.5): the giant pipeline (tools/giant/) in the shared venv, before the suites.
GIANT_VENV="${GIANT_VENV:-$HOME/.cache/giantborn/giant-venv}"
if [ "$GIANT" != "0" ]; then
	if [ ! -x "$GIANT_VENV/bin/python" ] || ! "$GIANT_VENV/bin/python" -c "import bpy, numpy, scipy, PIL" >/dev/null 2>&1; then
		skipped "giant: SKIPPED (the giant venv $GIANT_VENV is missing or incomplete; tools/giant/setup_venv.sh makes it)"
	else
		step "giant pipeline tests (tools/giant/test_giant_tools.py)"
		run_limited 900 nice -n 19 "$GIANT_VENV/bin/python" -B tools/giant/test_giant_tools.py >"$LOGS/giant_tests.log" 2>&1 \
			|| fail "the giant pipeline's tests failed" "$LOGS/giant_tests.log"
		grep -E "^Ran [0-9]+ tests" "$LOGS/giant_tests.log"
		if [ "$GIANT" = "full" ]; then
			step "giant regeneration, every bake pass (build_giant.py --verify)"
			run_limited 5400 nice -n 19 "$GIANT_VENV/bin/python" -B tools/giant/build_giant.py --verify \
				>"$LOGS/giant_verify.log" 2>&1
		else
			step "giant regeneration, the cheap bake passes (build_giant.py --verify --skip-bake)"
			run_limited 2700 nice -n 19 "$GIANT_VENV/bin/python" -B tools/giant/build_giant.py --verify --skip-bake \
				>"$LOGS/giant_verify.log" 2>&1
		fi
		VERIFY_EXIT=$?
		grep -E "^(GIANT VERIFY|TOOLCHAIN DIFFERS|CONTENT DIFFERS|SHIPPED FILE|TOLERATED)" "$LOGS/giant_verify.log" | head -n 40
		[ "$VERIFY_EXIT" = "0" ] || fail "the giant's regeneration differs from assets/giant/manifest.json" "$LOGS/giant_verify.log"
		run_limited 300 "$GIANT_VENV/bin/python" -B tools/giant/build_giant.py --budget >"$LOGS/giant_budget.log" 2>&1 \
			|| fail "the giant is over its Web share (plan M10 §2.12)" "$LOGS/giant_budget.log"
		grep -E "^GIANT_ESTIMATE" "$LOGS/giant_budget.log"
	fi
fi

# P59 (plan M11 §2.8): the people pipeline (tools/giant/build_people.py) in the giant's venv, before the suites.
if [ "$PEOPLE" != "0" ]; then
	if [ ! -x "$GIANT_VENV/bin/python" ] || ! "$GIANT_VENV/bin/python" -c "import bpy, numpy, scipy, PIL" >/dev/null 2>&1; then
		skipped "people: SKIPPED (the giant venv $GIANT_VENV is missing or incomplete; tools/giant/setup_venv.sh makes it)"
	else
		PEOPLE_T0=$(date +%s)
		step "people pipeline tests (tools/giant/test_people_tools.py)"
		run_limited 600 nice -n 19 "$GIANT_VENV/bin/python" -B tools/giant/test_people_tools.py >"$LOGS/people_tests.log" 2>&1 \
			|| fail "the people pipeline's tests failed" "$LOGS/people_tests.log"
		grep -E "^Ran [0-9]+ tests" "$LOGS/people_tests.log"
		if [ "$PEOPLE" = "full" ]; then
			step "people regeneration, every pass (build_people.py --verify)"
			run_limited 2700 nice -n 19 "$GIANT_VENV/bin/python" -B tools/giant/build_people.py --verify \
				>"$LOGS/people_verify.log" 2>&1
		else
			step "people regeneration, the ambient occlusion read back (build_people.py --verify --skip-bake)"
			run_limited 360 nice -n 19 "$GIANT_VENV/bin/python" -B tools/giant/build_people.py --verify --skip-bake \
				>"$LOGS/people_verify.log" 2>&1
		fi
		VERIFY_EXIT=$?
		grep -E "^(PEOPLE VERIFY|TOOLCHAIN DIFFERS|CONTENT DIFFERS|SHIPPED FILE)" "$LOGS/people_verify.log" | head -n 40
		[ "$VERIFY_EXIT" = "0" ] || fail "the people's regeneration differs from assets/people/manifest.json" "$LOGS/people_verify.log"
		run_limited 120 "$GIANT_VENV/bin/python" -B tools/giant/build_people.py --budget >"$LOGS/people_budget.log" 2>&1 \
			|| fail "the people are over their Web share (plan M11 §2.12)" "$LOGS/people_budget.log"
		grep -E "^PEOPLE_ESTIMATE" "$LOGS/people_budget.log"
		echo "people: $(( $(date +%s) - PEOPLE_T0 )) s in all"
	fi
fi

# P49 (plan M11 §3.2): the Web tools' tests that need no browser.
if [ "$WEB_TOOLS" = "1" ]; then
	if ! command -v node >/dev/null 2>&1; then
		skipped "web tools: SKIPPED (node is not installed)"
	else
		step "web tools (the launcher's unpacking, the recorder's clock, the report bridge)"
		run_limited 300 node tools/web/test_launcher_parts.mjs >"$LOGS/web_launcher_parts.log" 2>&1 \
			|| fail "the launcher's unpacking test failed" "$LOGS/web_launcher_parts.log"
		tail -n 1 "$LOGS/web_launcher_parts.log"
		run_limited 300 node tools/web/test_world_check.mjs --no-browser >"$LOGS/web_clock.log" 2>&1 \
			|| fail "the recorder's clock mapping test failed" "$LOGS/web_clock.log"
		tail -n 1 "$LOGS/web_clock.log"
		# P64: the people check's judgement (tools/web/people_check.mjs's helpers)
		run_limited 300 node tools/web/test_people_check.mjs --no-browser >"$LOGS/web_people_check.log" 2>&1 \
			|| fail "the people check's test failed" "$LOGS/web_people_check.log"
		tail -n 1 "$LOGS/web_people_check.log"
		# C3: the Web sound check's analysis (tools/web/sfx_check.mjs's helpers)
		run_limited 300 node tools/web/test_sfx_check.mjs >"$LOGS/web_sfx_check.log" 2>&1 \
			|| fail "the sound check's test failed" "$LOGS/web_sfx_check.log"
		tail -n 1 "$LOGS/web_sfx_check.log"
		# REPORT1: the launcher's report bridge (window.giantbornReport.send) on stand-in stores
		run_limited 300 node tools/web/test_report_bridge.mjs >"$LOGS/web_report_bridge.log" 2>&1 \
			|| fail "the report bridge's test failed" "$LOGS/web_report_bridge.log"
		tail -n 1 "$LOGS/web_report_bridge.log"
	fi
fi

TEST_ARGS=(-- --no-user-settings --no-audio)
TIERS="tests"
if [ "$SLOW" = "1" ]; then
	TEST_ARGS+=(--slow)
	TIERS="$TIERS, slow suites"
fi
if [ "$GATE" = "1" ]; then
	TEST_ARGS+=(--gate)
	TIERS="$TIERS, gate suites"
fi
TEST_ARGS+=(--no-titans)   # (B4: the titans' duels are the second process below)
step "$TIERS"
# (B4: the limit is a guard against a hung suite, not the budget: default, slow and gate together took 3,020 s at B3 on
# a quiet machine, close to the 3,600 s it was - the milestone B gate's first run was cut off by it)
run_limited 4800 "$GD" --headless --path . --fixed-fps 60 res://tests/run_tests.tscn "${TEST_ARGS[@]}" \
	>"$LOGS/tests.log" 2>&1
TEST_EXIT=$?
grep -E "^RESULT:|^FAIL|^TIMES:" "$LOGS/tests.log" | head -n 60
# M9 gate (final): a wall-clock CPU budget over its limit on a loaded machine only warns (tests/support/budget_rule.gd):
# its line is shown here, next to CHECK PASSED, not left inside tests.log.
grep -E "^BUDGET WARNING|^WARNINGS: [1-9]" "$LOGS/tests.log" | head -n 20
[ "$TEST_EXIT" = "0" ] || fail "tests exited with $TEST_EXIT" "$LOGS/tests.log"
grep -q "^RESULT: .* 0 failures" "$LOGS/tests.log" || fail "no passing RESULT line" "$LOGS/tests.log"
# B4: the titans' balance duels (tests/titans), their own process and time limit (with --gate or --titans).
TITANS_S=""
if [ "$TITANS" = "1" ]; then
	step "the titans' duels (tests/titans)"
	run_limited 3600 "$GD" --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- --no-user-settings --no-audio \
		--titans --filter=res://tests/titans/ >"$LOGS/tests_titans.log" 2>&1
	TITANS_EXIT=$?
	grep -E "^RESULT:|^FAIL|^TIMES:" "$LOGS/tests_titans.log" | head -n 40
	[ "$TITANS_EXIT" = "0" ] || fail "the titans' duels exited with $TITANS_EXIT" "$LOGS/tests_titans.log"
	grep -q "^RESULT: .* 0 failures" "$LOGS/tests_titans.log" || fail "no passing RESULT line" "$LOGS/tests_titans.log"
	TITANS_S="$(grep -m1 "^TIMES:" "$LOGS/tests_titans.log" | sed -E "s/.*titans ([0-9.]+) s.*/\1/")"
fi
# P41 (plan M10 §1.1): with --require, a suite's skip note is a failure (a rendered suite without
# xvfb-run, a web check without Chromium, a tool that is missing).
if [ "$REQUIRE" = "1" ]; then
	SKIP_NOTES="$(grep -E "skipped - " "$LOGS/tests.log" || true)"
	if [ "$TITANS" = "1" ]; then
		SKIP_NOTES="$SKIP_NOTES$(grep -E "skipped - " "$LOGS/tests_titans.log" || true)"
	fi
	if [ -n "$SKIP_NOTES" ]; then
		echo "$SKIP_NOTES" | head -n 20
		fail "suites skipped checks (--require): install the missing tools (xvfb-run, Chromium) or drop --require"
	fi
fi
# The suite times (decision 34: default under 75 s, slow under 8 minutes, gate under 50 minutes; B4: the titans'
# duels under 40 minutes, F2-7: ten titans and their world duels measured 34 minutes), kept for the wave merge's record.
tier_time() { echo "$1" | sed -E "s/.*$2 ([0-9.]+) s.*/\1/"; }
over() { awk "BEGIN { exit !($1 > $2) }" 2>/dev/null; }
TIMES_LINE="$(grep -m1 "^TIMES:" "$LOGS/tests.log" || true)"
if [ -n "$TITANS_S" ] && [ -n "$TIMES_LINE" ]; then
	TIMES_LINE="$(echo "$TIMES_LINE" | sed -E "s/titans [0-9.]+ s/titans $TITANS_S s/")"
	echo "$TIMES_LINE"
	over "$TITANS_S" 2400 && echo "WARNING: the titans' duels took ${TITANS_S} s, over their 40 minute budget"
fi
if [ -n "$TIMES_LINE" ] && [ "$GATE" = "1" ]; then
	GATE_S="$(tier_time "$TIMES_LINE" gate)"
	over "$GATE_S" 3000 && echo "WARNING: the gate suites took ${GATE_S} s, over their 50 minute budget (decision 34)"
fi
if [ -n "$TIMES_LINE" ]; then
	echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $(git rev-parse --short HEAD 2>/dev/null || echo '?') $TIMES_LINE" \
		>>"$LOGS/suite_times.txt"
	DEFAULT_S="$(tier_time "$TIMES_LINE" default)"
	SLOW_S="$(tier_time "$TIMES_LINE" slow)"
	OVER_DEFAULT=0
	OVER_SLOW=0
	over "$DEFAULT_S" 75 && OVER_DEFAULT=1
	[ "$SLOW" = "1" ] && over "$SLOW_S" 480 && OVER_SLOW=1
	if [ "$STRICT_TIMES" = "1" ] && [ "$OVER_DEFAULT$OVER_SLOW" != "00" ]; then
		# P41 (plan M10 §1.7 rule 5): the tier over budget runs once more; the faster run decides.
		RERUN_ARGS=(-- --no-user-settings --no-audio)
		if [ "$OVER_SLOW" = "1" ]; then
			RERUN_ARGS+=(--slow)
			[ "$OVER_DEFAULT" = "1" ] || RERUN_ARGS+=(--filter=res://tests/slow/)
		fi
		step "strict times: default ${DEFAULT_S} s, slow ${SLOW_S} s; the tier over budget runs once more"
		run_limited 3600 "$GD" --headless --path . --fixed-fps 60 res://tests/run_tests.tscn "${RERUN_ARGS[@]}" \
			>"$LOGS/tests_rerun.log" 2>&1
		RERUN_EXIT=$?
		grep -E "^RESULT:|^FAIL|^TIMES:" "$LOGS/tests_rerun.log" | head -n 20
		[ "$RERUN_EXIT" = "0" ] || fail "the re-run tier exited with $RERUN_EXIT" "$LOGS/tests_rerun.log"
		grep -q "^RESULT: .* 0 failures" "$LOGS/tests_rerun.log" || fail "the re-run has no passing RESULT line" "$LOGS/tests_rerun.log"
		RERUN_LINE="$(grep -m1 "^TIMES:" "$LOGS/tests_rerun.log" || true)"
		echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $(git rev-parse --short HEAD 2>/dev/null || echo '?') $RERUN_LINE (strict-times re-run)" \
			>>"$LOGS/suite_times.txt"
		if [ "$OVER_DEFAULT" = "1" ]; then
			D2="$(tier_time "$RERUN_LINE" default)"
			over "$D2" 75 && fail "the default tier took ${DEFAULT_S} s and then ${D2} s, both over its 75 s budget (--strict-times)"
			echo "strict times: the default tier's faster run, ${D2} s, is within 75 s"
		fi
		if [ "$OVER_SLOW" = "1" ]; then
			S2="$(tier_time "$RERUN_LINE" slow)"
			over "$S2" 480 && fail "the slow tier took ${SLOW_S} s and then ${S2} s, both over its 8 minute budget (--strict-times)"
			echo "strict times: the slow tier's faster run, ${S2} s, is within 8 minutes"
		fi
	elif [ "$OVER_DEFAULT" = "1" ]; then
		echo "WARNING: the default suite took ${DEFAULT_S} s, over its 75 s budget (decision 34)"
	fi
fi

if [ "$AUTOPLAY" != "0" ]; then
	step "autoplay ${AUTOPLAY} s"
	run_limited 1200 "$GD" --headless --path . --fixed-fps 60 -- --no-user-settings \
		"--autoplay=$AUTOPLAY" >"$LOGS/autoplay.log" 2>&1
	AUTO_EXIT=$?
	RESULT_LINE="$(grep -m1 "^AUTOPILOT_RESULT " "$LOGS/autoplay.log" || true)"
	echo "${RESULT_LINE:-no AUTOPILOT_RESULT line}" | cut -c1-400
	[ "$AUTO_EXIT" = "0" ] || fail "autoplay exited with $AUTO_EXIT" "$LOGS/autoplay.log"
	[ -n "$RESULT_LINE" ] || fail "autoplay printed no AUTOPILOT_RESULT" "$LOGS/autoplay.log"
	echo "$RESULT_LINE" | grep -q '"errors":0[,}]' || fail "autoplay logged errors" "$LOGS/autoplay.log"
	# Coverage: the seeded sandbox soak must keep exercising the breakable, the debris pool and
	# loot. (After P04 added the wolf pack it silently stopped breaking the fence.)
	if [ "$AUTOPLAY" -ge 120 ] 2>/dev/null; then
		for key in fence_breaks max_debris loot_awards; do
			value="$(echo "$RESULT_LINE" | grep -o "\"$key\":[0-9]*" | head -n 1 | cut -d: -f2)"
			[ "${value:-0}" -ge 1 ] || fail "the soak no longer covers the breakable path (${key}: ${value:-missing})" "$LOGS/autoplay.log"
		done
	fi
fi

# A5: a plain run passes without the suites A2 moved out of the default tier (FOLLOWUPS, From A2); say so.
if [ "$SLOW" = "0" ]; then
	echo "NOTE: not run without --slow: every script's compile check, saves and their migration (test_data_and_saves),"
	echo "      the M2 abilities, grab and throw, the world and flow integration, the tutorial, the titans' scenes"
	echo "      (Stoneback, his topple, the Rootwarden; B4) and the other slow suites"
fi
if [ "$GATE" = "0" ]; then
	echo "NOTE: not run without --gate: the world build, the walkthroughs, the seeded boss runs, the schema 3 play"
	echo "      of the fixtures, the world's seams and walks and the armour rendered (B4) and the other gate suites"
fi
if [ "$TITANS" = "0" ]; then
	echo "NOTE: not run without --gate or --titans: the titans' balance duels (tests/titans)"
fi
echo "CHECK PASSED"
