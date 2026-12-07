"""W1's sounds (docs/systems/W1.md): what a giant's size does to the world - the ground rumbling under a big
giant's step, the water he wades, the trees he walks over and the people he picks up and throws. bank_world_w1.json
names them. Every sound is original and synthesized here (no recordings); WAV samples on the SFX bus (the
project's rule: imported compressed, QOA), mono, at 22.05 kHz.

* rumble: the ground under a stage-5-and-up footfall - a low rolling sub swell (brown noise under 90 Hz with a slow
  wobble) and a crumble of soil and pebbles settling, layered under the stage's own step.
* water: shallow (a foot slapping into ankle-deep water and the drops falling back), slosh (knee-deep: the water
  thrown aside by the leg, a low plunge and a broad wash) and surge (thigh-deep: a heavy mass of water heaving
  round the legs, a deep swell, a hiss of spray and the patter of what was thrown up).
* trees: creak (the trunk's fibres groaning as it leans: stick-slip pulses through wood modes, sparse fibre
  ticks), snap (the trunk giving: a sharp crack and a cloud of splinters), crash (the tree hitting the ground: a
  heavy thud, branches breaking under it, a long rush of leaves and needles, earth thrown up) and rustle (leaves
  and needles shaken as it starts to go); a tree he shoulders over also strains (a deep slow groan, its roots
  tearing out of the ground) and splits (two hard cracks, a long rip, a cloud of splinters, a low boom).
* people: grab (the giant's hand sweeping in: a short low whoosh), shout (the person's startled cry as the hand
  closes - calls, never words: a man's and a woman's, two each), throw (a heavier, longer whoosh) and land (a
  body hitting the ground: a dull flesh thud, earth and a scuff).
Seeds 291001-291105.
"""

from __future__ import annotations

import numpy as np

from synth import core, fx
from synth import instruments as ins
from synth import voices as vo

FAMILY = "w1"
RATE = 22050
_P = "res://assets/audio/sfx/world/w1/"


def _norm(x):
    return np.asarray(x) / max(core.peak(x), 1e-9)


def _drops(rng, n, rate, start_s, span_s, count, lo=700.0, hi=2400.0):
    """Water drops falling back: short upward-chirping sine blips (a bubble's ring) scattered over the span."""
    out = np.zeros(n)
    for _k in range(count):
        m = fx.frames(rng.uniform(0.008, 0.025), rate)
        f0 = rng.uniform(lo, hi)
        d = core.sine(np.linspace(f0, f0 * rng.uniform(1.4, 2.0), m), m, rate) * np.hanning(m)
        at = start_s + span_s * rng.uniform(0.0, 1.0) ** 1.3
        core.mix_into(out, min(fx.frames(at, rate), n - m - 1), d, rng.uniform(0.1, 0.5))
    return out


def _wash(rng, n, rate, seconds, lo, hi, peak_at, fall):
    """A broad wash of moving water: pink noise through a band that opens and closes, under a swell."""
    src = fx.noise(n, rng, 0.0, 0.0, rate, "pink")
    y = fx.swept_band(src, [(0.0, lo), (seconds * peak_at, hi), (seconds, lo * 0.8)],
                      [(0.0, 0.9), (seconds, 1.1)], rate, frame=512)
    return y * fx.env_swell(n, rate, seconds * peak_at, 1.6, fall)


# --------------------------------------------------------------------------- the ground


def rumble(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    low = ins.rumble(rng, n, rate, 85.0, 0.03, seconds * 0.35, 5.0 + variant, 0.4)
    sub = ins.thump(n, rate, 55.0, 32.0, 0.25, seconds * 0.3, 0.02, 0.1)
    crumble = ins.debris(rng, n, rate, 0.08, seconds * 0.7, 40, "dirt", 1.4)
    grit = ins.debris(rng, n, rate, 0.12, seconds * 0.6, 18, "stone", 0.8)
    x = 0.9 * _norm(low) + 0.6 * sub + 0.2 * _norm(crumble) + 0.06 * _norm(grit)
    return fx.finish(fx.lowpass(x, 1300.0, 2.0, rate), rate, floor_db=-48.0)


# --------------------------------------------------------------------------- water


def shallow(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    slap = ins.burst(rng, n, rate, 500.0, 5000.0, 0.001, 0.02)
    plop = ins.thump(n, rate, 210.0, 120.0, 0.02, 0.04, 0.003, 0.2, 0.3)
    spray = ins.crunch(rng, n, rate, 0.005, seconds * 0.35, 1400.0, 1500.0, 7500.0, (0.002, 0.008))
    drops = _drops(rng, n, rate, 0.08, seconds * 0.7, 14)
    x = 0.7 * slap + 0.5 * plop + 0.6 * _norm(spray) + 0.35 * _norm(drops)
    return fx.finish(fx.soft_clip(x, 1.4), rate, floor_db=-50.0)


def slosh(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    plunge = ins.thump(n, rate, 120.0, 55.0, 0.05, 0.12, 0.006, 0.2, 0.3)
    wash = _wash(rng, n, rate, seconds, 250.0, 1400.0, 0.22, seconds * 0.22)
    hiss = ins.crunch(rng, n, rate, 0.02, seconds * 0.5, 1800.0, 1800.0, 8000.0, (0.002, 0.01))
    drops = _drops(rng, n, rate, 0.2, seconds * 0.75, 22, 500.0, 1800.0)
    x = 0.6 * plunge + 0.9 * _norm(wash) + 0.45 * _norm(hiss) + 0.35 * _norm(drops)
    return fx.finish(fx.soft_clip(x, 1.3), rate, floor_db=-50.0)


def surge(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    heave = _wash(rng, n, rate, seconds, 120.0, 700.0, 0.35, seconds * 0.3)
    swell = ins.rumble(rng, n, rate, 140.0, seconds * 0.2, seconds * 0.4, 2.5, 0.3)
    spray = ins.crunch(rng, n, rate, 0.15, seconds * 0.5, 2600.0, 2000.0, 8000.0, (0.002, 0.01))
    drops = _drops(rng, n, rate, 0.4, seconds * 0.55, 40, 400.0, 1500.0)
    x = 1.0 * _norm(heave) + 0.6 * _norm(swell) + 0.35 * _norm(spray) + 0.3 * _norm(drops)
    return fx.finish(fx.soft_clip(x, 1.2), rate, floor_db=-50.0)


# --------------------------------------------------------------------------- trees


def creak(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    groan = ins.creak(rng, seconds, [(0.0, 14.0), (seconds * 0.5, 26.0), (seconds, 48.0)],
                      rate, sweep_points=[(0.0, 260.0), (seconds, 520.0)], sweep_q=7.0, noise_level=0.25,
                      grip_points=[(0.0, 0.5), (seconds * 0.6, 0.85), (seconds, 0.95)])
    groan = fx.lowpass(groan, 2600.0, 2.0, rate)
    fibres = ins.splinter(rng, n, rate, seconds * 0.35, seconds * 0.6, 30.0, 1.8)
    swell = fx.env_points([(0.0, 0.0), (0.15, 0.6), (seconds * 0.8, 1.0), (seconds, 0.7)], n, rate)
    x = _norm(fx.fit(groan, n)) * swell + 0.25 * _norm(fibres)
    return fx.finish(x, rate, floor_db=-48.0)


def snap(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    crack = ins.impact_wood(rng, seconds, 1.0, rate, rng.uniform(95.0, 130.0))
    tear = ins.burst(rng, n, rate, 900.0, 7000.0, 0.0004, 0.05)
    cloud = ins.splinter(rng, n, rate, 0.005, seconds * 0.6, 900.0, 1.6)
    boom = ins.thump(n, rate, 90.0, 50.0, 0.05, 0.12, 0.002, 0.2, 0.4)
    x = 0.8 * _norm(crack) + 0.5 * tear + 0.6 * _norm(cloud) + 0.5 * boom
    return fx.finish(fx.soft_clip(x, 1.6), rate, floor_db=-48.0)


def crash(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    thud = ins.thump(n, rate, 75.0, 34.0, 0.08, 0.3, 0.004, 0.25, 0.5)
    earth = ins.rumble(rng, n, rate, 180.0, 0.01, 0.45, 6.0, 0.3)
    branches = ins.splinter(rng, n, rate, 0.0, 0.9, 700.0, 1.2)
    limbs = ins.debris(rng, n, rate, 0.02, 1.0, 36, "wood", 1.6)
    env = fx.env_points([(0.0, 0.0), (0.03, 1.0), (0.5, 0.6), (seconds, 0.0)], n, rate)
    rustle = ins.leaves(rng, n, rate, env, 1400.0)
    dirt = ins.debris(rng, n, rate, 0.05, seconds * 0.6, 30, "dirt", 1.2)
    x = 0.9 * thud + 0.55 * _norm(earth) + 0.5 * _norm(branches) + 0.35 * _norm(limbs) + 0.45 * _norm(rustle) \
        + 0.25 * _norm(dirt)
    return fx.finish(fx.soft_clip(x, 1.5), rate, floor_db=-50.0)


def strain(rng, rate, variant, seconds):
    """A big tree shouldered over: the trunk groaning deep and slow under the load, its fibres popping faster as it
    gives, and its roots tearing out of the ground - earth crumbling and root threads ripping - under it all."""
    n = fx.frames(seconds, rate)
    groan = ins.creak(rng, seconds, [(0.0, 7.0), (seconds * 0.55, 13.0), (seconds, 24.0)],
                      rate, sweep_points=[(0.0, 150.0), (seconds, 330.0)], sweep_q=6.0, noise_level=0.3,
                      grip_points=[(0.0, 0.6), (seconds * 0.5, 0.85), (seconds, 0.97)])
    groan = fx.lowpass(groan, 1800.0, 2.0, rate)
    fibres = ins.splinter(rng, n, rate, seconds * 0.3, seconds * 0.65, 45.0, 1.6)
    earth = ins.rumble(rng, n, rate, 110.0, seconds * 0.15, seconds * 0.5, 4.0 + variant, 0.35)
    roots = ins.debris(rng, n, rate, seconds * 0.25, seconds * 0.7, 46, "dirt", 1.3)
    tear = ins.crunch(rng, n, rate, seconds * 0.35, seconds * 0.6, 500.0, 250.0, 2800.0, (0.004, 0.02))
    swell = fx.env_points([(0.0, 0.0), (0.2, 0.55), (seconds * 0.75, 1.0), (seconds, 0.6)], n, rate)
    x = (_norm(fx.fit(groan, n)) * swell + 0.3 * _norm(fibres) + 0.45 * _norm(earth) + 0.3 * _norm(roots)
         + 0.25 * _norm(tear))
    return fx.finish(fx.soft_clip(x, 1.3), rate, floor_db=-48.0)


def split(rng, rate, variant, seconds):
    """A thick trunk splitting through: two hard cracks close together, a long rip of tearing fibres and a cloud of
    splinters over a low boom."""
    n = fx.frames(seconds, rate)
    crack = ins.impact_wood(rng, seconds, 1.0, rate, rng.uniform(80.0, 100.0))
    crack2 = ins.impact_wood(rng, seconds, 0.8, rate, rng.uniform(110.0, 140.0))
    x = 0.8 * _norm(fx.fit(crack, n))
    core.mix_into(x, fx.frames(0.085, rate), 0.6 * _norm(fx.fit(crack2, n))[: n - fx.frames(0.085, rate)])
    rip = ins.crunch(rng, n, rate, 0.02, seconds * 0.55, 900.0, 600.0, 6500.0, (0.002, 0.012))
    cloud = ins.splinter(rng, n, rate, 0.01, seconds * 0.75, 1300.0, 1.5)
    boom = ins.thump(n, rate, 70.0, 38.0, 0.06, 0.2, 0.002, 0.25, 0.5)
    x = x + 0.55 * _norm(rip) + 0.5 * _norm(cloud) + 0.65 * boom
    return fx.finish(fx.soft_clip(x, 1.6), rate, floor_db=-48.0)


def rustle(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    env = fx.env_points([(0.0, 0.0), (0.2, 0.9), (0.6, 1.0), (seconds, 0.0)], n, rate)
    x = ins.leaves(rng, n, rate, env, 1100.0)
    swish = ins.whoosh(rng, seconds, 400.0, 2200.0, 0.5, 0.9, 1.6)
    return fx.finish(0.8 * _norm(x) + 0.35 * _norm(fx.fit(swish, n)), rate, floor_db=-50.0)


# --------------------------------------------------------------------------- people


def grab(rng, rate, variant, seconds):
    x = ins.whoosh(rng, seconds, 160.0, 900.0, 0.6, 1.0, 2.0)
    n = x.shape[0]
    grip = ins.impact_flesh(rng, seconds, 0.3, rate)
    core.mix_into(x, fx.frames(seconds * 0.62, rate), 0.25 * _norm(grip)[: n - fx.frames(seconds * 0.62, rate)])
    return fx.finish(x, rate, floor_db=-50.0)


def throw(rng, rate, variant, seconds):
    x = ins.whoosh(rng, seconds, 140.0, 1100.0, 0.45, 0.9, 1.8, end_ratio=0.6)
    return fx.finish(x, rate, floor_db=-50.0)


SHOUTS = [  # (f0 path, vowel path, tract): a startled cry rising and breaking off
    ([(0.0, 170.0), (0.06, 290.0), (0.22, 310.0), (0.45, 210.0)], [(0.0, "a"), (0.2, "a"), (0.42, "o")], 1.0),
    ([(0.0, 160.0), (0.05, 260.0), (0.18, 300.0), (0.45, 190.0)], [(0.0, "ae"), (0.16, "e"), (0.4, "uh")], 1.03),
    ([(0.0, 300.0), (0.05, 470.0), (0.2, 520.0), (0.45, 360.0)], [(0.0, "a"), (0.2, "a"), (0.42, "o")], 0.84),
    ([(0.0, 280.0), (0.05, 440.0), (0.16, 500.0), (0.45, 330.0)], [(0.0, "e"), (0.14, "i"), (0.4, "e")], 0.86),
]


def shout(rng, rate, variant, seconds):
    f0, vowels, tract = SHOUTS[variant]
    x = vo.call(rng, seconds, f0, vowels, [(0.0, 0.0), (0.025, 1.0), (0.25, 0.85), (seconds, 0.0)], rate,
                tract * rng.uniform(0.98, 1.02), breath_points=[(0.0, 0.6), (0.04, 0.08), (0.3, 0.2), (seconds, 0.6)],
                jitter=0.02, shimmer=0.09, drive=1.3, tilt_db=1.5, vibrato_hz=7.0, vibrato=0.02)
    return fx.finish(x, rate, floor_db=-50.0)


def land(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    body = ins.impact_flesh(rng, seconds, 0.7, rate)
    thud = ins.thump(n, rate, 120.0, 60.0, 0.03, 0.08, 0.002, 0.2, 0.5)
    earth = ins.crunch(rng, n, rate, 0.005, seconds * 0.4, 900.0, 300.0, 3500.0, (0.003, 0.012))
    x = 0.8 * _norm(fx.fit(body, n)) + 0.7 * thud + 0.4 * _norm(earth)
    return fx.finish(fx.soft_clip(x, 1.4), rate, floor_db=-50.0)


# --------------------------------------------------------------------------- the cues

_SPEC = (  # name, func, seconds, variants, peak dB
    ("rumble", rumble, 1.6, 2, -3.0),
    ("water_shallow", shallow, 0.7, 2, -3.0),
    ("water_slosh", slosh, 1.2, 2, -3.0),
    ("water_surge", surge, 1.8, 2, -3.0),
    ("tree_creak", creak, 1.4, 2, -4.0),
    ("tree_snap", snap, 0.8, 1, -3.0),
    ("tree_crash", crash, 2.0, 2, -3.0),
    ("tree_rustle", rustle, 1.2, 1, -6.0),
    ("grab_whoosh", grab, 0.45, 1, -5.0),
    ("throw_whoosh", throw, 0.7, 2, -4.0),
    ("shout_startled", shout, 0.5, 4, -4.0),
    ("body_land", land, 0.6, 2, -3.0),
    # the follow-up: a tree he shoulders over strains (its roots tearing) and its trunk splits
    ("tree_strain", strain, 1.6, 2, -3.0),
    ("tree_split", split, 1.1, 1, -3.0),
)

CUES = []
for _k, (_name, _func, _sec, _count, _peak) in enumerate(_SPEC):
    for _v in range(_count):
        CUES.append({"name": "%s_%d" % (_name, _v + 1), "path": "%s%s_%d.wav" % (_P, _name, _v + 1),
                     "seed": 291001 + _k * 8 + _v, "func": _func,
                     "params": {"rate": RATE, "variant": _v, "seconds": _sec},
                     "kind": "sfx", "scope": "world", "rate": RATE, "norm": {"peak_db": _peak}})
