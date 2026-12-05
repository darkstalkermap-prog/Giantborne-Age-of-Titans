"""N1's sounds (docs/systems/N1.md): the giant's natural abilities as he grows.

* ding: a level gained - one clear, warm bell stroke with a soft octave above it (a bright inharmonic bell, a short
  shimmer, about a second). Played on the UI bus beside the level-up stinger, so it is heard however low the music is.
* gulp: the giant eating a person he holds - a muffled, closed-mouth chomp and a big round cartoon swallow (a falling
  "glug" through a throat's resonances, then a smaller one). No wet, tearing or breaking sounds: it must not be gory.

Every sound is original and synthesized here (no recordings); WAV samples, mono, at 22.05 kHz. bank_n1.json names
them. Seeds 302001-302099.
"""

from __future__ import annotations

import numpy as np

from synth import core, fx
from synth import instruments as ins

FAMILY = "n1"
RATE = 22050
_P = "res://assets/audio/sfx/n1/"


def _norm(x):
    return np.asarray(x) / max(core.peak(x), 1e-9)


def ding(rng, rate, variant, seconds):
    """One bell stroke (A5's bell, its hum ratio lifted onto the note) and a quiet octave over it."""
    n = fx.frames(seconds, rate)
    f0 = core.midi_hz(81) * 1.78
    main = ins.bell(rng, n, rate, f0, 0.75, strike=0.12)
    octave = ins.bell(rng, n, rate, f0 * 2.0, 0.35, strike=0.05)
    x = _norm(main) + 0.22 * _norm(octave)
    x = fx.lowpass(x, 7000.0, 2.0, rate)
    return fx.finish(x, rate, fade_out_s=0.02, floor_db=-50.0)


def _glug(rng, rate, m, f_start, f_end, tau):
    """A falling, round swallow: a soft buzz gliding down through a throat's two resonances."""
    f = fx.glide(m, rate, f_start, f_end, tau)
    src = core.sine(f, m, rate) + 0.35 * core.sine(f * 2.0, m, rate) + 0.08 * fx.noise(m, rng, 0.0, 0.0, rate, "pink")
    y = fx.shape(src, fx.r_product(fx.r_resonance(420.0, 220.0), fx.r_resonance(950.0, 380.0)), rate)
    env = fx.env_points([(0.0, 0.0), (0.012, 1.0), (m / rate * 0.55, 0.7), (m / rate, 0.0)], m, rate)
    return _norm(y) * env


def gulp(rng, rate, variant, seconds):
    n = fx.frames(seconds, rate)
    out = np.zeros(n)
    # a closed-mouth chomp: a soft low knock and a short muffled crunch (low-passed: no crack, nothing wet)
    knock = ins.thump(fx.frames(0.12, rate), rate, 170.0, 105.0, 0.03, 0.04, 0.002, 0.15, 0.3)
    crunch = fx.lowpass(ins.crunch(rng, fx.frames(0.12, rate), rate, 0.0, 0.07, 500.0, 300.0, 2200.0), 1100.0, 2.0, rate)
    core.mix_into(out, 0, 0.7 * _norm(knock) + 0.25 * _norm(crunch))
    # the big swallow, then a smaller one
    core.mix_into(out, fx.frames(0.17, rate), _glug(rng, rate, fx.frames(0.16, rate), 330.0, 140.0, 0.06), 1.0)
    core.mix_into(out, fx.frames(0.36, rate), _glug(rng, rate, fx.frames(0.11, rate), 260.0, 120.0, 0.04), 0.45)
    return fx.finish(fx.lowpass(out, 3000.0, 2.0, rate), rate, floor_db=-48.0)


_SPEC = [
    ("ding", ding, 0.85, -7.0),
    ("gulp", gulp, 0.55, -5.0),
]

CUES = []
for _k, (_name, _func, _sec, _peak) in enumerate(_SPEC):
    CUES.append({"name": "%s_1" % _name, "path": "%s%s_1.wav" % (_P, _name),
                 "seed": 302001 + _k * 8, "func": _func,
                 "params": {"rate": RATE, "variant": 0, "seconds": _sec},
                 "kind": "sfx", "scope": "world", "rate": RATE, "norm": {"peak_db": _peak}})
