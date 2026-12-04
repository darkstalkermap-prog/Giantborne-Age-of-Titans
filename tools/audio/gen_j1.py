"""J1's sounds (docs/systems/J1.md): Jack and the beanstalk - the stalk growing, the beans pressed into the earth,
the millpond's water scooped and poured, the goose's honk, Last Hearth's coals, the cloud harp,
a fire's crackle and the steam of one stamped out, the climb through the leaves and the stalk felled. Every sound is
original and synthesized here (no recordings); WAV samples on the SFX bus, mono, at 22.05 kHz. bank_world_j1.json
names them.

* grow: the stalk shooting up - long wood creaks stretching (stick-slip pulses rising in rate through wood modes),
  a deep groan under them and a wash of leaves unfurling.
* beans: a giant's foot pressing beans into soft earth - a soft low thud and a squelching crumble of soil.
* scoop / pour: water lifted in cupped hands (a slap, a gulp, drops falling back) and poured out (a broad splashing
  wash narrowing to a trickle, the soil drinking it).
* honk: the goose - two nasal calls (a buzzy pulse train through a goose's formants, falling at the end).
* coals: hot coals tipped into a clay pot - ember crackle, a clink of the pot, a soft hiss.
* harp: a rising arpeggio of plucked strings in a bright mode, with a little shimmer (the cloud harp).
* fire: a burning heap - a roar of low noise under a bed of crackles and pops.
* steam: a fire stamped out - the stamp's thud and a long steam hiss falling away.
* climb: a giant hauling himself up through leaves and vine - leaves shaken, vine creaks, a grunt-less effort.
* fell: the stalk felled - a deep split, a long tearing groan and the crash of its leaves far off.
Seeds 301001-301099.
"""

from __future__ import annotations

import math

import numpy as np

from synth import core, fx
from synth import instruments as ins

FAMILY = "j1"
RATE = 22050
_P = "res://assets/audio/sfx/world/j1/"


def _norm(x):
    return np.asarray(x) / max(core.peak(x), 1e-9)


def grow(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    c1 = ins.creak(rng, seconds, [(0.0, 18.0), (seconds * 0.6, 55.0), (seconds, 30.0)],
                   rate, sweep_points=[(0.0, 300.0), (seconds, 700.0)], noise_level=0.25,
                   grip_points=[(0.0, 0.5), (seconds * 0.5, 0.95), (seconds, 0.4)])
    c2 = ins.creak(rng, seconds, [(0.0, 9.0), (seconds, 22.0)], rate,
                   body=(140.0, 260.0, 430.0, 690.0, 1000.0), grip_points=[(0.0, 0.3), (seconds * 0.7, 0.8), (seconds, 0.2)])
    groan = ins.rumble(rng, n, rate, 160.0, seconds * 0.3, seconds * 0.5, 2.0 + variant, 0.4)
    env = fx.env_points([(0.0, 0.0), (seconds * 0.3, 0.6), (seconds * 0.75, 1.0), (seconds, 0.2)], n, rate)
    leaf = ins.leaves(rng, n, rate, env, 700.0)
    x = 0.55 * _norm(c1) + 0.35 * _norm(c2) * fx.env_swell(n, rate, seconds * 0.6, 1.5, seconds * 0.4) \
        + 0.45 * _norm(groan) + 0.35 * _norm(leaf)
    return fx.finish(x, rate, fade_in_s=0.05, floor_db=-48.0)


def beans(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    body = ins.thump(n, rate, 120.0, 60.0, 0.06, 0.12, 0.004, 0.2, 0.3)
    squelch = ins.burst(rng, n, rate, 250.0, 1800.0, 0.01, 0.09, "pink")
    crumble = ins.crunch(rng, n, rate, 0.04, seconds * 0.6, 900.0, 300.0, 2600.0)
    x = 0.8 * body + 0.35 * _norm(squelch) + 0.3 * _norm(crumble)
    return fx.finish(fx.lowpass(x, 3500.0, 2.0, rate), rate, floor_db=-48.0)


def _drops(rng, n, rate, start_s, span_s, count, lo=700.0, hi=2400.0):
    out = np.zeros(n)
    for _k in range(count):
        m = fx.frames(rng.uniform(0.008, 0.025), rate)
        f0 = rng.uniform(lo, hi)
        d = core.sine(np.linspace(f0, f0 * rng.uniform(1.4, 2.0), m), m, rate) * np.hanning(m)
        at = start_s + span_s * rng.uniform(0.0, 1.0) ** 1.3
        core.mix_into(out, min(fx.frames(at, rate), n - m - 1), d, rng.uniform(0.1, 0.5))
    return out


def scoop(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    slap = ins.burst(rng, n, rate, 400.0, 4500.0, 0.002, 0.04)
    gulp = ins.thump(n, rate, 260.0, 140.0, 0.04, 0.07, 0.01, 0.2, 0.2)
    src = fx.noise(n, rng, 0.0, 0.0, rate, "pink")
    wash = fx.swept_band(src, [(0.0, 600.0), (seconds * 0.25, 1600.0), (seconds, 500.0)],
                         [(0.0, 1.0), (seconds, 1.2)], rate, frame=512) * fx.env_swell(n, rate, seconds * 0.2, 1.5, seconds * 0.2)
    drops = _drops(rng, n, rate, 0.2, seconds * 0.7, 18)
    x = 0.4 * _norm(slap) + 0.5 * gulp + 0.5 * _norm(wash) + 0.35 * _norm(drops)
    return fx.finish(x, rate, floor_db=-50.0)


def pour(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    src = fx.noise(n, rng, 0.0, 0.0, rate, "pink")
    wash = fx.swept_band(src, [(0.0, 900.0), (seconds * 0.15, 2200.0), (seconds * 0.7, 1400.0), (seconds, 2600.0)],
                         [(0.0, 0.9), (seconds, 2.5)], rate, frame=512)
    env = fx.env_points([(0.0, 0.0), (0.08, 1.0), (seconds * 0.55, 0.8), (seconds * 0.85, 0.25), (seconds, 0.0)], n, rate)
    splash = ins.crunch(rng, n, rate, 0.05, seconds * 0.8, 700.0, 1200.0, 6000.0)
    drops = _drops(rng, n, rate, seconds * 0.5, seconds * 0.45, 22, 900.0, 2800.0)
    x = 0.7 * _norm(wash) * env + 0.3 * _norm(splash) + 0.3 * _norm(drops)
    return fx.finish(x, rate, fade_in_s=0.02, floor_db=-50.0)


def honk(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    out = np.zeros(n)
    calls = [(0.0, 0.2), (0.27, 0.26)]
    base = 330.0 * (1.0 + 0.06 * variant)
    for k, (at, dur) in enumerate(calls):
        m = fx.frames(dur, rate)
        t = fx.t_axis(m, rate)
        f = base * (1.0 + 0.12 * np.exp(-t / 0.03)) * (1.0 - 0.18 * (t / dur) ** 2) * (1.0 + 0.03 * k)
        buzz = core.saw(f, m, rate) + 0.4 * core.square(f * 0.5, m, rate, 0.3)
        # a goose's nasal formants
        y = fx.shape(buzz, fx.r_product(fx.r_resonance(820.0, 260.0), fx.r_resonance(1650.0, 420.0),
                                       fx.r_resonance(2900.0, 700.0)), rate)
        y = y * fx.env_points([(0.0, 0.0), (0.015, 1.0), (dur * 0.7, 0.8), (dur, 0.0)], m, rate)
        core.mix_into(out, fx.frames(at, rate), _norm(y), 1.0 if k == 0 else 0.85)
    return fx.finish(out, rate, floor_db=-50.0)


def coals(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    crack = ins.crackle(rng, n, rate, 0.0, seconds * 0.9, 90.0, 1500.0, 6500.0)
    clink = ins.ring(rng, n, rate, [620.0, 1340.0, 2210.0], 0.05, 0.12, 0.02)
    hiss = fx.noise(n, rng, 3000.0, 9000.0, rate, "white") * fx.env_swell(n, rate, 0.15, 1.5, seconds * 0.35)
    x = 0.6 * _norm(crack) + 0.25 * _norm(clink) + 0.25 * _norm(hiss)
    return fx.finish(x, rate, floor_db=-50.0)


# the cloud harp's mode (a Lydian colour, an original figure)
_HARP = [(0, 0.0), (4, 0.11), (7, 0.22), (11, 0.33), (14, 0.44), (18, 0.58), (19, 0.74)]


def harp(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    out = np.zeros(n)
    root = 196.0 * (1.0 if variant == 0 else 1.122)
    for semis, at in _HARP:
        f0 = root * 2.0 ** (semis / 12.0)
        m = n - fx.frames(at, rate)
        y = ins.pluck(rng, m, rate, f0, 0.9, 10, 1.1, 0.02, 0.0004)
        core.mix_into(out, fx.frames(at, rate), _norm(y), 0.7 + 0.3 * rng.uniform())
    shimmer = fx.tremolo(out, 5.5, 0.12, rate)
    x = fx.reflections(shimmer, rng, rate, 5)
    return fx.finish(x, rate, floor_db=-50.0)


def fire(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    roar = fx.noise(n, rng, 60.0, 900.0, rate, "brown") * (0.8 + 0.2 * fx.wander(n, rng, 3.0, rate))
    crack = ins.crackle(rng, n, rate, 0.0, seconds, 35.0, 1200.0, 6000.0)
    pops = ins.crackle(rng, n, rate, 0.0, seconds, 5.0, 400.0, 2000.0)
    x = 0.6 * _norm(roar) + 0.5 * _norm(crack) + 0.35 * _norm(pops)
    return fx.finish(x, rate, fade_in_s=0.15, fade_out_s=0.2, floor_db=-50.0)


def steam(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    stamp = ins.thump(n, rate, 110.0, 55.0, 0.05, 0.1, 0.003, 0.2, 0.3)
    src = fx.noise(n, rng, 0.0, 0.0, rate, "white")
    hiss = fx.swept_band(src, [(0.0, 5200.0), (seconds, 2600.0)], [(0.0, 0.8), (seconds, 1.4)], rate, frame=512)
    hiss = hiss * fx.env_swell(n, rate, 0.06, 1.0, seconds * 0.35)
    sizzle = ins.crackle(rng, n, rate, 0.02, seconds * 0.4, 120.0, 2500.0, 7000.0)
    x = 0.7 * stamp + 0.55 * _norm(hiss) + 0.25 * _norm(sizzle)
    return fx.finish(x, rate, floor_db=-50.0)


def climb(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    env = fx.env_points([(0.0, 0.2), (0.2, 1.0), (0.5, 0.4), (0.75, 1.0), (1.0, 0.5), (seconds, 0.0)], n, rate)
    leaf = ins.leaves(rng, n, rate, env, 1100.0)
    cr = ins.creak(rng, seconds, [(0.0, 25.0), (seconds, 40.0)], rate, grip_points=[(0.0, 0.6), (seconds, 0.6)])
    grabs = np.zeros(n)
    for at in (0.12, 0.62, 1.1):
        if at < seconds - 0.2:
            m = fx.frames(0.2, rate)
            core.mix_into(grabs, fx.frames(at, rate), ins.burst(rng, m, rate, 200.0, 1500.0, 0.004, 0.05, "pink"), 1.0)
    x = 0.55 * _norm(leaf) + 0.3 * _norm(cr) + 0.4 * _norm(grabs)
    return fx.finish(x, rate, floor_db=-50.0)


def fell(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    split = ins.burst(rng, n, rate, 300.0, 5000.0, 0.002, 0.08, "white")
    groan = ins.creak(rng, seconds, [(0.0, 14.0), (seconds, 6.0)], rate, body=(110.0, 210.0, 360.0, 560.0, 880.0),
                      grip_points=[(0.0, 0.9), (seconds, 0.7)])
    env = fx.env_points([(0.0, 0.0), (seconds * 0.5, 0.2), (seconds * 0.8, 1.0), (seconds, 0.6)], n, rate)
    leaf = ins.leaves(rng, n, rate, env, 1400.0)
    boom = np.zeros(n)
    core.mix_into(boom, fx.frames(seconds * 0.78, rate), ins.thump(fx.frames(0.4, rate), rate, 70.0, 38.0, 0.12, 0.18, 0.01, 0.2), 1.0)
    x = 0.4 * _norm(split) + 0.55 * _norm(groan) + 0.4 * _norm(leaf) + 0.6 * boom
    return fx.finish(x, rate, floor_db=-46.0)


_SPEC = [
    ("grow", grow, 1.9, 1, -3.0),
    ("beans", beans, 0.7, 1, -3.0),
    ("scoop", scoop, 0.9, 1, -4.0),
    ("pour", pour, 1.6, 1, -4.0),
    ("honk", honk, 0.6, 2, -4.0),
    ("coals", coals, 0.8, 1, -5.0),
    ("harp", harp, 1.9, 1, -5.0),
    ("fire", fire, 1.6, 1, -6.0),
    ("steam", steam, 1.3, 1, -4.0),
    ("climb", climb, 1.5, 1, -4.0),
    ("fell", fell, 1.95, 1, -3.0),
]

CUES = []
for _k, (_name, _func, _sec, _count, _peak) in enumerate(_SPEC):
    for _v in range(_count):
        CUES.append({"name": "%s_%d" % (_name, _v + 1), "path": "%s%s_%d.wav" % (_P, _name, _v + 1),
                     "seed": 301001 + _k * 8 + _v, "func": _func,
                     "params": {"rate": RATE, "variant": _v, "seconds": _sec},
                     "kind": "sfx", "scope": "world", "rate": RATE, "norm": {"peak_db": _peak}})
