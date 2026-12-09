"""Sounds of the settlements, the farms and the wild, modelled on their sources (SOUND1).

Every sound here is built from the physics or the anatomy of what makes it, not from a generic
oscillator: the earlier spots rang flat, evenly spaced partials (the anvil sounded like a
xylophone), droned in one sustained vowel (the dog, the murmur) or buzzed in FM sidebands (the
lark). numpy, float64, single-threaded; every random draw from the cue's own generator.

* the smithy: an anvil is a heavy steel block whose bending modes are strongly inharmonic and
  ring for seconds when the hammer bounces on the bare face; on hot iron the soft metal between
  hammer and anvil smears the contact (a few milliseconds instead of a fraction of one), so the
  blow is a dull thud with the ring held down - a smith alternates blows on the iron with light
  rebound taps on the bare face, in a rhythm that slows and rings brighter as the iron cools.
  Leather bellows breathe air through the coals (a rush and the fire's answering roar), the hot
  iron quenched in the tub hisses and boils away, the treadle wheel rasps.
* a market: many talkers in overlapping phrases of syllables (a consonant burst or hiss, then a
  voiced vowel on a falling pitch contour), near and far, never a word.
* the farm: a cow's low (a closed-mouth "m" opening to "oo-aa" on a rising then falling pitch,
  a big tract), a sheep's quavering bleat, hens' clucks and a cackle, a pig's nasal grunts, a farm
  dog's barks (an abrupt rise of pitch, a fast decay, an open-jawed short tract).
* birds: whistles are near-pure tones whose frequency is integrated from a contour (sweeps,
  trills, slurs) - a skylark's warble, a blackbird's fluted phrase, a chaffinch's falling trill
  and flourish.
* rooms: a smithy is an open-fronted timber shed (dense reflections within 30 ms, a short dark
  tail); outdoors there is the ground's reflection a few milliseconds late and a few far, dull
  ones off buildings and slopes, and the air takes the top off with distance.
"""

from __future__ import annotations

import math

import numpy as np

from synth import core, fx, instruments as ins, voices as vo

RATE = core.DEFAULT_RATE
TWO_PI = 2.0 * math.pi


def _norm(x: np.ndarray) -> np.ndarray:
    return x / max(core.peak(x), 1e-9)


# --------------------------------------------------------------------------- rooms


def smithy_room(x: np.ndarray, rng: np.random.Generator, rate: int = RATE, size: float = 1.0,
                wet: float = 0.35) -> np.ndarray:
    """An open-fronted smithy: the direct sound, a cluster of early reflections off the walls, the
    roof and the floor within 3-30 ms (each a little duller), and a short diffuse tail (RT60 about
    0.5 s x size) darkening as it dies. The output is longer than the input by the tail."""
    tail_s = 0.6 * size
    n_ir = fx.frames(tail_s, rate)
    ir = np.zeros(n_ir)
    ir[0] = 1.0
    for _k in range(int(rng.integers(9, 14))):
        d = int(rng.uniform(0.003, 0.03 * size) * rate)
        ir[d] += rng.uniform(0.15, 0.45) * (1 if rng.random() < 0.6 else -1)
    t = fx.t_axis(n_ir, rate)
    rt60 = 0.5 * size
    diffuse = rng.standard_normal(n_ir) * np.exp(-6.9 * t / rt60) * np.clip((t - 0.012) / 0.02, 0.0, 1.0)
    diffuse = fx.lowpass(diffuse, 3500.0, 1.0, rate)
    ir += wet * diffuse / max(core.rms(diffuse[:fx.frames(0.1, rate)]), 1e-9) * 0.12
    y = core.fft_convolve(np.asarray(x, dtype=np.float64), ir)
    return y


def outdoors(x: np.ndarray, rng: np.random.Generator, rate: int = RATE, distance_m: float = 15.0,
             walls: float = 0.0) -> np.ndarray:
    """A sound heard outdoors from distance_m: the ground's reflection 1-6 ms late (it combs the
    top a little, as it does in the open), a few late, dull reflections (with walls > 0, off the
    buildings of a village: 20-90 ms, stronger), and the air's absorption (a gentle low-pass that
    falls from about 9 kHz at 10 m to 4 kHz at 60 m). The output is longer by the reflections."""
    a = np.asarray(x, dtype=np.float64)
    n_ir = fx.frames(0.25, rate)
    ir = np.zeros(n_ir)
    ir[0] = 1.0
    ir[int(rng.uniform(0.001, 0.006) * rate)] += rng.uniform(0.35, 0.6)
    for _k in range(int(rng.integers(2, 5)) + int(4 * walls)):
        lo, hi = (0.02, 0.09) if rng.random() < walls else (0.05, 0.22)
        ir[int(rng.uniform(lo, hi) * rate)] += rng.uniform(0.05, 0.12 + 0.18 * walls) * (1 if rng.random() < 0.5 else -1)
    late = ir.copy()
    late[:fx.frames(0.012, rate)] = 0.0
    early = ir - late
    y = core.fft_convolve(a, early) + fx.lowpass(core.fft_convolve(a, late), 2200.0, 1.0, rate)
    cutoff = float(np.clip(9500.0 * (10.0 / max(distance_m, 10.0)) ** 0.45, 3500.0, 9800.0))
    return fx.lowpass(y, cutoff, 1.0, rate)


# --------------------------------------------------------------------------- the smithy


def anvil_modes(rng: np.random.Generator, size: float = 1.0) -> tuple:
    """(freqs, base amplitudes) of one anvil: the horn's bending modes (a free-free bar's ratios
    1, 2.76, 5.40, 8.93, 13.34, 19.9, each a little off) and the body's stiffer block modes in
    between, from about 700 Hz (a big anvil) to the top of the band."""
    f1 = rng.uniform(820.0, 1050.0) / size
    bar = np.array([1.0, 2.756, 5.404, 8.933, 13.34, 18.64]) * f1 * rng.uniform(0.985, 1.015, 6)
    block = np.geomspace(1.45 * f1, 10.5 * f1, 10) * rng.uniform(0.93, 1.07, 10)
    freqs = np.concatenate([bar, block])
    amps = np.concatenate([np.array([1.0, 0.85, 0.7, 0.5, 0.35, 0.25]), rng.uniform(0.15, 0.5, 10)])
    keep = freqs < RATE * 0.47
    return freqs[keep], amps[keep]


def anvil_strike(rng: np.random.Generator, modes: tuple, hot: float, force: float = 1.0, rate: int = RATE,
                 seconds: float = 1.6) -> np.ndarray:
    """One hammer blow. hot = 0: the hammer rebounds off the bare face (a contact of 0.3 ms excites
    every mode; they ring for seconds, the high ones shorter: a bright "ting"); hot = 1: on hot
    iron (a 3 ms contact, a soft low-pass on the excitation, the ring damped tenfold: a dull
    "thunk"). The strike's place changes each mode's level by a few dB. Adds the hammer head's own
    short ring, the thud of the anvil on its stump and, on hot iron, a squash of scale."""
    n = fx.frames(seconds, rate)
    freqs, amps = modes
    pos = rng.uniform(0.5, 1.0, freqs.shape[0])
    contact_s = 0.0003 + 0.0028 * hot
    # the contact filters the modes: a half-sine force pulse of length T passes modes under ~1/T
    roll = 1.0 / (1.0 + (freqs * contact_s * 1.6) ** 2)
    ring_tau = (1.0 - 0.92 * hot) * (freqs[0] / freqs) ** 0.65 * rng.uniform(0.85, 1.15, freqs.shape[0])
    a = amps * pos * roll * force * (1.0 - 0.6 * hot)
    out = fx.modal_ir(freqs, ring_tau, a, n, rate, rng.uniform(0.0, TWO_PI, freqs.shape[0]))
    # the attack: a click whose brightness is the contact's
    m = fx.frames(0.012, rate)
    click = fx.noise(m, rng, 600.0, 0.0, rate) * fx.env_ad(m, rate, 0.0001, 0.0012 + 0.004 * hot)
    click = fx.lowpass(click, 9000.0 - 6500.0 * hot, 1.5, rate)
    core.mix_into(out, 0, click, (2.2 - 0.9 * hot) * force * max(float(np.max(np.abs(a))), 0.3))
    # the hammer head rings briefly (smaller, higher)
    head = fx.modal_ir(rng.uniform(2600.0, 3400.0) * np.array([1.0, 2.62, 4.9]), [0.03, 0.018, 0.01],
                       [0.4, 0.25, 0.12], fx.frames(0.12, rate), rate)
    core.mix_into(out, 0, head, (0.5 - 0.3 * hot) * force)
    # the block on its stump, and the hot iron squashing
    thud = ins.thump(fx.frames(0.2, rate), rate, rng.uniform(150.0, 190.0), 95.0, 0.01, 0.025 + 0.02 * hot)
    core.mix_into(out, 0, thud, (0.25 + 0.6 * hot) * force)
    if hot > 0.0:
        sq = fx.noise(fx.frames(0.05, rate), rng, 150.0, 1800.0, rate) * fx.env_ad(fx.frames(0.05, rate), rate, 0.0005, 0.008)
        core.mix_into(out, 0, sq, 0.5 * hot * force)
    return out


def smith_bout(rng: np.random.Generator, seconds: float = 4.0, rate: int = RATE, size: float = 1.0) -> np.ndarray:
    """A smith drawing out a bar: heavy blows on the hot iron, each followed by one or two light
    rebound taps on the bare face (the "ting-ting" of a working forge), at a human, uneven tempo;
    as the iron cools the blows ring brighter, then the smith stops (a last tap, sometimes the
    hammer set down on the face). In the smithy's room."""
    modes = anvil_modes(rng, size)
    n = fx.frames(seconds + 2.0, rate)
    out = np.zeros(n)
    beat = rng.uniform(0.34, 0.46) * size ** 0.3
    taps = int(rng.integers(1, 3))
    t = rng.uniform(0.02, 0.1)
    if rng.random() < 0.5:   # counting in: a couple of light taps on the face
        for _k in range(int(rng.integers(1, 3))):
            core.mix_into(out, fx.frames(t, rate), anvil_strike(rng, modes, 0.0, rng.uniform(0.2, 0.3), rate), 1.0)
            t += beat * 0.5 * rng.uniform(0.9, 1.1)
    end = seconds - 1.0
    blows = 0
    while t < end:
        cool = min(1.0, (t / max(end, 0.1)) ** 1.5)
        hot = float(np.clip(0.95 - 0.55 * cool + rng.uniform(-0.05, 0.05), 0.2, 1.0))
        core.mix_into(out, fx.frames(t, rate), anvil_strike(rng, modes, hot, rng.uniform(0.85, 1.0), rate), 1.0)
        blows += 1
        tt = t
        for k in range(taps):
            tt += beat * rng.uniform(0.38, 0.5)
            core.mix_into(out, fx.frames(tt, rate), anvil_strike(rng, modes, 0.0, rng.uniform(0.18, 0.32) * (0.8 ** k), rate), 1.0)
        t += beat * (1 + taps * 0.45) * rng.uniform(0.9, 1.12)
        if rng.random() < 0.08:   # turns the bar over
            t += beat * rng.uniform(0.5, 1.0)
    if rng.random() < 0.5:        # the hammer laid on the face
        core.mix_into(out, fx.frames(t + 0.1, rate), anvil_strike(rng, modes, 0.6, 0.25, rate), 1.0)
    y = smithy_room(out, rng, rate, size)
    return outdoors(y, rng, rate, 15.0, walls=0.4)


def bellows(rng: np.random.Generator, seconds: float = 3.5, rate: int = RATE) -> np.ndarray:
    """The smith at the bellows: two or three pumps, each a leather-and-board creak, the flap
    valve's knock, the air's rush through the tuyere and the coals answering with a roar and a
    flurry of crackles."""
    n = fx.frames(seconds + 0.6, rate)
    out = np.zeros(n)
    t = 0.05
    pumps = int(rng.integers(2, 4))
    stroke = rng.uniform(0.9, 1.2)
    roar_env = np.zeros(n)
    for _p in range(pumps):
        m = fx.frames(stroke, rate)
        tt = fx.t_axis(m, rate)
        swell = np.sin(np.pi * np.clip(tt / stroke, 0.0, 1.0)) ** 1.5
        air = fx.noise(m, rng, 180.0, 2400.0, rate, "pink") * swell
        air = fx.swept_band(air, [(0.0, 500.0), (stroke * 0.5, 900.0), (stroke, 600.0)], [(0.0, 0.8), (stroke, 0.8)], rate)
        core.mix_into(out, fx.frames(t, rate), _norm(air), 0.6)
        knock = ins.impact_wood(rng, 0.12, 0.2, rate)
        core.mix_into(out, fx.frames(t + stroke * 0.95, rate), _norm(knock), 0.35)
        cr = ins.creak(rng, 0.35, [(0.0, 18.0), (0.35, 26.0)], rate)[:fx.frames(0.35, rate)]
        core.mix_into(out, fx.frames(t + 0.02, rate), _norm(cr), 0.12)
        i0 = fx.frames(t + 0.1, rate)
        seg = np.exp(-fx.t_axis(n - i0, rate) / 0.9) * (1.0 - np.exp(-fx.t_axis(n - i0, rate) / 0.25))
        roar_env[i0:] += seg
        t += stroke * rng.uniform(1.15, 1.4)
    roar = fx.noise(n, rng, 40.0, 500.0, rate, "brown") * (0.35 + roar_env)
    out += 0.45 * _norm(roar)
    crack = ins.crackle(rng, n, rate, 0.1, seconds, 30.0, 1500.0, 6000.0)
    out += 0.3 * _norm(crack) * np.clip(0.3 + roar_env, 0.0, 1.5)
    return outdoors(smithy_room(out, rng, rate, 1.0, 0.25), rng, rate, 15.0, walls=0.4)


def quench(rng: np.random.Generator, seconds: float = 3.0, rate: int = RATE) -> np.ndarray:
    """Hot iron plunged into the slack tub: a short plunge, then a violent boiling hiss (film
    boiling: a dense rain of steam bubbles bursting, 1.5-8 kHz) that breaks into sputters and
    dies to a simmer of fewer, lower bubbles."""
    n = fx.frames(seconds, rate)
    t = fx.t_axis(n, rate)
    plunge = fx.noise(fx.frames(0.12, rate), rng, 120.0, 1500.0, rate) * fx.env_ad(fx.frames(0.12, rate), rate, 0.003, 0.03)
    life = np.exp(-t / rng.uniform(0.55, 0.8))
    hiss = fx.noise(n, rng, 1400.0, 0.0, rate) * life * (1.0 + 0.6 * fx.wander(n, rng, 25.0, rate))
    hiss = fx.lowpass(hiss, 8500.0, 1.0, rate)
    out = 0.5 * _norm(hiss) * np.clip(t / 0.03, 0.0, 1.0)
    core.mix_into(out, 0, _norm(plunge), 0.35)
    # bubbles: short pops of a resonant pitch (the bubble's size), thinning out
    k = 0.0
    while k < seconds - 0.05:
        dens = 220.0 * np.exp(-k / 0.5) + 6.0
        m = fx.frames(rng.uniform(0.004, 0.018), rate)
        f = rng.uniform(900.0, 4200.0) * (1.0 - 0.4 * k / seconds)
        pop = core.sine(f * (1.0 + 0.8 * fx.t_axis(m, rate) / (m / rate)), m, rate) * fx.env_ad(m, rate, 0.0005, m / rate * 0.3)
        core.mix_into(out, fx.frames(k, rate), pop, rng.uniform(0.05, 0.25) * (0.3 + 0.7 * math.exp(-k / 1.2)))
        k += rng.exponential(1.0 / dens)
    return outdoors(smithy_room(out, rng, rate, 1.0, 0.25), rng, rate, 15.0, walls=0.4)


def grind(rng: np.random.Generator, seconds: float = 3.2, rate: int = RATE) -> np.ndarray:
    """A blade on the treadle grindstone: the stone's turn (about 2 a second) lifting and easing the
    rasp of steel on sandstone (a bright granular hiss), the pressure coming and going with the
    smith's strokes, and the treadle's knock once a turn."""
    n = fx.frames(seconds, rate)
    t = fx.t_axis(n, rate)
    turn = rng.uniform(1.7, 2.4)
    strokes = np.clip(np.sin(np.pi * t / rng.uniform(0.7, 1.0)) ** 2, 0.0, 1.0)
    press = (0.55 + 0.45 * np.sin(TWO_PI * turn * t) ** 2) * (0.2 + 0.8 * strokes)
    press *= fx.env_points([(0.0, 0.0), (0.15, 1.0), (seconds - 0.25, 1.0), (seconds, 0.0)], n, rate)
    grains = rng.standard_normal(n) * (rng.random(n) < 0.08) * 6.0
    rasp = fx.bandpass(rng.standard_normal(n) + grains, 1800.0, 8500.0, 2.0, rate)
    rasp = fx.shape(rasp, fx.r_peak(rng.uniform(3200.0, 4200.0), 3.0, 6.0), rate)[:n]
    out = _norm(rasp * press) * 0.7
    for k in range(int(seconds * turn)):
        knock = ins.impact_wood(rng, 0.1, 0.1, rate)
        core.mix_into(out, fx.frames(k / turn + 0.05, rate), _norm(knock), 0.18)
    hum = fx.noise(n, rng, 60.0, 300.0, rate, "brown") * press
    out += 0.15 * _norm(hum)
    return outdoors(smithy_room(out, rng, rate, 1.0, 0.25), rng, rate, 15.0, walls=0.4)


# --------------------------------------------------------------------------- voices of people


_SPEECH_VOWELS = ("a", "o", "e", "i", "u", "ae", "uh", "er", "schwa")


def phrase(rng: np.random.Generator, f0: float, tract: float, syllables: int, rate: int = RATE,
           rate_hz: float = 4.5, lively: float = 1.0) -> np.ndarray:
    """A spoken phrase with no words: syllables at about rate_hz, each a consonant (a plosive's
    burst, a fricative's hiss or a nasal) and a vowel, the pitch declining over the phrase with a
    lift on the stressed syllables, the vowels gliding from one to the next."""
    durs = rng.uniform(0.6, 1.4, syllables) / rate_hz
    seconds = float(durs.sum()) + 0.08
    starts = np.concatenate([[0.04], 0.04 + np.cumsum(durs)[:-1]])
    f0_pts = []
    vowel_pts = []
    amp_pts = [(0.0, 0.0)]
    breath_pts = [(0.0, 0.1)]
    stress = rng.random(syllables) < 0.3
    for i, (s, d) in enumerate(zip(starts, durs)):
        decl = 1.12 - 0.28 * i / max(syllables - 1, 1)
        lift = (1.0 + 0.12 * lively * rng.uniform(0.6, 1.0)) if stress[i] else 1.0
        f0_pts.append((s + 0.3 * d, f0 * decl * lift * rng.uniform(0.97, 1.03)))
        v = str(rng.choice(_SPEECH_VOWELS))
        vowel_pts.append((s + 0.45 * d, v))
        kind = rng.random()
        level = (1.0 if stress[i] else rng.uniform(0.55, 0.85))
        if kind < 0.45:      # plosive: closure then release
            amp_pts += [(s, 0.03), (s + 0.12 * d, level), (s + 0.8 * d, 0.8 * level)]
            breath_pts += [(s, 0.1), (s + 0.08 * d, 0.6), (s + 0.15 * d, 0.08)]
        elif kind < 0.75:    # fricative: hiss, then the vowel
            amp_pts += [(s, 0.25), (s + 0.3 * d, level), (s + 0.8 * d, 0.8 * level)]
            breath_pts += [(s, 0.9), (s + 0.28 * d, 0.85), (s + 0.36 * d, 0.06)]
        else:                # nasal or liquid: voiced, softer onset
            amp_pts += [(s, 0.3), (s + 0.25 * d, level), (s + 0.85 * d, 0.75 * level)]
            breath_pts += [(s, 0.05), (s + 0.5 * d, 0.05)]
    amp_pts += [(seconds - 0.03, 0.0), (seconds, 0.0)]
    breath_pts.append((seconds, 0.1))
    f0_pts = [(0.0, f0_pts[0][1])] + f0_pts + [(seconds, f0_pts[-1][1] * 0.92)]
    vowel_pts = [(0.0, vowel_pts[0][1])] + vowel_pts + [(seconds, vowel_pts[-1][1])]
    y = vo.call(rng, seconds, f0_pts, vowel_pts, amp_pts, rate, tract=tract, breath_points=breath_pts,
                jitter=0.015, shimmer=0.08)
    # sibilants: a little extra hiss above 3.5 kHz where the breath peaks (an "s", a "sh")
    n = y.shape[0]
    tt = fx.t_axis(n, rate)
    br = fx.track(breath_pts, tt)
    sib = fx.noise(n, rng, 3200.0, 7500.0, rate) * np.clip(br - 0.5, 0.0, 1.0) * 2.0
    return _norm(y) + 0.06 * sib


def talker(rng: np.random.Generator, seconds: float, kind: str, rate: int = RATE, talkativeness: float = 0.6) -> list:
    """[(time_s, signal)] phrases of one speaker over `seconds`: phrases of 3-12 syllables with
    pauses between (the other side of the conversation)."""
    p = vo.voice_params(rng, kind)
    out = []
    t = rng.uniform(0.0, 2.0)
    while t < seconds:
        sig = phrase(rng, p["f0"] * rng.uniform(0.95, 1.08), p["tract"], int(rng.integers(3, 13)), rate,
                     rng.uniform(3.8, 5.5), rng.uniform(0.6, 1.4))
        out.append((t, sig))
        t += sig.shape[0] / rate + rng.uniform(0.3, 2.5) / talkativeness
    return out


def laugh(rng: np.random.Generator, rate: int = RATE, f0: float = 160.0, tract: float = 1.0) -> np.ndarray:
    """A short laugh: four to six breathy "ha"s, each a little lower and softer."""
    out = []
    count = int(rng.integers(4, 7))
    for k in range(count):
        s = rng.uniform(0.09, 0.13)
        g = 1.0 - 0.1 * k
        v = vo.call(rng, s, [(0.0, f0 * (1.25 - 0.05 * k)), (s, f0 * (1.1 - 0.05 * k))], [(0.0, "a"), (s, "a")],
                    [(0.0, 0.0), (0.01, g), (s * 0.6, 0.6 * g), (s, 0.0)], rate, tract=tract, breath=0.45)
        out.append(v)
        out.append(np.zeros(fx.frames(rng.uniform(0.05, 0.09), rate)))
    return _norm(np.concatenate(out))


def babble_events(rng: np.random.Generator, seconds: float, near: int, far: int, rate: int = RATE) -> list:
    """(time_s, mono, pan, gain) events of a crowd: `near` talkers heard clearly (10-25 m) and
    `far` farther off (duller, quieter, more of the buildings' reflections), with a laugh now and
    then. Men, women and elders mixed."""
    events = []
    kinds = ("man", "man", "woman", "woman", "elder")
    for k in range(near + far):
        is_near = k < near
        kind = kinds[int(rng.integers(0, len(kinds)))]
        dist = rng.uniform(10.0, 25.0) if is_near else rng.uniform(30.0, 70.0)
        pan = rng.uniform(-0.8, 0.8)
        gain = (1.0 if is_near else 0.55) * rng.uniform(0.6, 1.0) * (12.0 / dist) ** 0.5
        for at, sig in talker(rng, seconds, kind, rate, rng.uniform(0.45, 0.9)):
            y = outdoors(sig, rng, rate, dist, walls=0.7)
            if not is_near:
                y = fx.lowpass(y, 1600.0, 1.5, rate)
            events.append((at, y, pan, gain))
        if rng.random() < 0.3:
            p = vo.voice_params(rng, kind)
            lg = outdoors(laugh(rng, rate, p["f0"], p["tract"]), rng, rate, dist, walls=0.7)
            events.append((rng.uniform(0.0, seconds), lg, pan, gain * 0.8))
    return events


def hawker_cry(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A hawker crying wares across the market: a sung call of two or three held, stressed vowels on
    a chanted fall (the pitch held, then stepped down a third or a fourth), shouted (pressed,
    bright), with the square's reflections."""
    kind = "woman" if rng.random() < 0.4 else "man"
    p = vo.voice_params(rng, kind)
    f0 = p["f0"] * rng.uniform(1.25, 1.45)    # a raised, carrying voice
    notes = int(rng.integers(2, 4))
    pts_f = []
    pts_v = []
    pts_a = [(0.0, 0.0)]
    t = 0.0
    steps = [1.0, 1.0, 0.84, 0.75][:notes] if rng.random() < 0.5 else [1.0, 1.12, 0.89, 0.75][:notes]
    for k in range(notes):
        d = rng.uniform(0.18, 0.28) if k < notes - 1 else rng.uniform(0.45, 0.7)
        v = str(rng.choice(("a", "o", "e", "ae")))
        pts_f += [(t + 0.02, f0 * steps[k] * 1.03), (t + d * 0.8, f0 * steps[k])]
        pts_v += [(t + 0.04, v), (t + d * 0.8, v)]
        pts_a += [(t + 0.02, 1.0), (t + d - 0.03, 0.85), (t + d, 0.3 if k < notes - 1 else 0.0)]
        t += d
    y = vo.call(rng, t + 0.05, [(0.0, pts_f[0][1] * 0.9)] + pts_f + [(t + 0.05, pts_f[-1][1] * 0.85)],
                [(0.0, pts_v[0][1])] + pts_v, pts_a + [(t + 0.05, 0.0)], rate, tract=p["tract"], breath=0.06,
                drive=1.4, tilt_db=1.0)
    return outdoors(_norm(y), rng, rate, rng.uniform(12.0, 25.0), walls=0.8)


# --------------------------------------------------------------------------- carts and hooves


def hoof_on_dirt(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    m = fx.frames(0.12, rate)
    thud = ins.thump(m, rate, rng.uniform(160.0, 220.0), 90.0, 0.008, 0.02)
    grit = fx.noise(m, rng, 600.0, 4000.0, rate) * fx.env_ad(m, rate, 0.001, 0.012)
    return thud + 0.35 * grit


def cart_pass(rng: np.random.Generator, seconds: float = 4.0, rate: int = RATE) -> np.ndarray:
    """A horse and cart going by on a dirt track: the iron tyres crunching grit (a dense crackle
    under a low rumble, lifting at each stone), the bed's boards knocking on the bumps, the axle
    squealing now and then, the harness jingling, and the horse's walk (four hooves, two beats
    of a pair) - all swelling as it passes and dying away."""
    n = fx.frames(seconds, rate)
    t = fx.t_axis(n, rate)
    mid = seconds * rng.uniform(0.4, 0.55)
    pass_env = 1.0 / (1.0 + ((t - mid) / (seconds * 0.2)) ** 2)
    bumps = np.zeros(n)
    k = rng.uniform(0.0, 0.3)
    while k < seconds:
        i = fx.frames(k, rate)
        bumps[i:i + fx.frames(0.08, rate)] += rng.uniform(0.3, 1.0)
        k += rng.exponential(0.35)
    bumps = fx.lowpass(bumps, 25.0, 1.0, rate)
    rumble = fx.noise(n, rng, 40.0, 350.0, rate, "brown") * (0.6 + 0.8 * bumps)
    crunch = (rng.standard_normal(n) * (rng.random(n) < 0.006 * (1.0 + 3.0 * bumps)))
    crunch = fx.bandpass(crunch, 300.0, 2800.0, 2.0, rate)
    out = 0.7 * _norm(rumble) + 0.3 * _norm(crunch)
    k = 0.0
    while k < seconds:
        if rng.random() < 0.6:
            w = ins.impact_wood(rng, 0.15, rng.uniform(0.0, 0.4), rate)
            core.mix_into(out, fx.frames(k, rate), _norm(w), rng.uniform(0.15, 0.4))
        k += rng.uniform(0.15, 0.5)
    if rng.random() < 0.7:
        sq = ins.creak(rng, 0.4, [(0.0, 30.0), (0.4, 38.0)], rate)[:fx.frames(0.4, rate)]
        core.mix_into(out, fx.frames(mid + rng.uniform(-0.6, 0.4), rate), _norm(sq), 0.25)
    # the horse's walk: L-hind, L-fore, R-hind, R-fore, a stride of about 1.1 s
    stride = rng.uniform(1.0, 1.2)
    k = rng.uniform(0.0, stride)
    offs = (0.0, 0.27, 0.5, 0.77)
    while k < seconds:
        for o in offs:
            core.mix_into(out, fx.frames(k + o * stride + rng.uniform(-0.015, 0.015), rate), hoof_on_dirt(rng, rate),
                          rng.uniform(0.35, 0.5))
        k += stride
    # harness: small bright tings on the horse's step
    k = 0.1
    while k < seconds:
        m = fx.frames(0.15, rate)
        ting = ins.ring(rng, m, rate, ins.metal_partials(rng, 2500.0, 7000.0, 4), 0.02, 0.06)
        core.mix_into(out, fx.frames(k, rate), ting, 0.05)
        k += stride * 0.5 * rng.uniform(0.8, 1.2)
    out = out[:n] * pass_env
    return outdoors(out, rng, rate, 20.0, walls=0.3)


# --------------------------------------------------------------------------- the farm


def cow(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A cow lowing: "mm" through the nose with the mouth shut, opening to a long "oo-aa" and
    closing again; the pitch (about 90-150 Hz) climbs, holds and sags; a big tract (formants
    about 0.6 of a man's), rough at the loudest (a subharmonic), the breath at the end."""
    s = rng.uniform(1.5, 2.3)
    f0 = rng.uniform(85.0, 110.0)
    peak = f0 * rng.uniform(1.35, 1.6)
    y = vo.call(rng, s, [(0.0, f0), (s * 0.3, peak), (s * 0.7, peak * 0.95), (s, f0 * 0.85)],
                [(0.0, "m"), (s * 0.22, "m"), (s * 0.4, "u"), (s * 0.65, "o"), (s * 0.85, "a"), (s, "u")],
                [(0.0, 0.0), (0.12, 0.45), (s * 0.3, 1.0), (s * 0.75, 0.9), (s, 0.0)], rate, tract=0.6,
                breath=0.12, jitter=0.02, shimmer=0.1, sub=0.25, growl_hz=rng.uniform(20.0, 28.0), growl=0.2,
                drive=1.3)
    n = y.shape[0]
    exhale = fx.noise(fx.frames(0.4, rate), rng, 200.0, 2500.0, rate) * fx.env_points([(0.0, 0.0), (0.05, 1.0), (0.4, 0.0)],
                                                                                    fx.frames(0.4, rate), rate)
    out = np.zeros(n + exhale.shape[0])
    out[:n] = _norm(y)
    core.mix_into(out, n - fx.frames(0.05, rate), fx.lowpass(_norm(exhale), 1500.0, 1.5, rate), 0.08)
    return outdoors(out, rng, rate, rng.uniform(15.0, 30.0), walls=0.4)


def sheep(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A sheep's bleat, "baa-aa": a nasal, pressed voice (about 200-330 Hz, a lamb higher) shaking
    in a fast quaver (the voice's level and pitch beating at 8-12 Hz), sometimes in two parts."""
    lamb = rng.random() < 0.3
    f0 = rng.uniform(380.0, 480.0) if lamb else rng.uniform(200.0, 320.0)
    parts = 2 if rng.random() < 0.4 else 1
    out = []
    for k in range(parts):
        s = rng.uniform(0.55, 0.9) if k == parts - 1 else rng.uniform(0.25, 0.35)
        q = rng.uniform(8.0, 12.0)
        y = vo.call(rng, s, [(0.0, f0 * 0.92), (0.06, f0 * 1.05), (s, f0 * 0.9)],
                    [(0.0, "m"), (0.05, "ae"), (s * 0.7, "e"), (s, "ae")],
                    [(0.0, 0.0), (0.04, 1.0), (s * 0.7, 0.85), (s, 0.0)], rate, tract=1.0 if not lamb else 1.25,
                    breath=0.1, jitter=0.03, shimmer=0.15, vibrato_hz=q, vibrato=0.035, bw_scale=1.4, tilt_db=1.0)
        y = fx.tremolo(y, q, 0.55, rate)
        out.append(_norm(y))
        out.append(np.zeros(fx.frames(rng.uniform(0.04, 0.08), rate)))
    return outdoors(np.concatenate(out), rng, rate, rng.uniform(15.0, 30.0))


def cluck(rng: np.random.Generator, f0: float, rate: int = RATE) -> np.ndarray:
    """One hen's cluck, "buk": a very short, pinched, nasal call falling in pitch."""
    s = rng.uniform(0.05, 0.09)
    y = vo.call(rng, s, [(0.0, f0 * 1.2), (s, f0 * 0.85)], [(0.0, "u"), (s * 0.5, "uh"), (s, "u")],
                [(0.0, 0.0), (0.006, 1.0), (s, 0.0)], rate, tract=rng.uniform(1.8, 2.1), breath=0.15, jitter=0.04, shimmer=0.2,
                bw_scale=1.6)
    return _norm(y)


def hens(rng: np.random.Generator, seconds: float = 3.0, rate: int = RATE) -> np.ndarray:
    """Two or three hens about the yard: runs of clucks at their own pitch and pace, a contented
    low trill, sometimes the rising cackle of a hen that has laid ("buk buk buk ba-GAAK"), and a
    shake of wings."""
    n = fx.frames(seconds + 0.5, rate)
    out = np.zeros(n)
    for _h in range(int(rng.integers(2, 4))):
        f0 = rng.uniform(280.0, 420.0)
        g = rng.uniform(0.5, 1.0)
        t = rng.uniform(0.0, 0.8)
        while t < seconds - 0.3:
            for k in range(int(rng.integers(2, 6))):
                core.mix_into(out, fx.frames(t, rate), cluck(rng, f0 * rng.uniform(0.95, 1.06), rate), g * rng.uniform(0.6, 1.0))
                t += rng.uniform(0.13, 0.26)
            t += rng.uniform(0.4, 1.2)
    if rng.random() < 0.45:   # the cackle
        f0 = rng.uniform(330.0, 400.0)
        t = rng.uniform(0.2, max(0.3, seconds - 2.0))
        for _k in range(int(rng.integers(2, 4))):
            core.mix_into(out, fx.frames(t, rate), cluck(rng, f0, rate), 1.0)
            t += rng.uniform(0.15, 0.22)
        s = rng.uniform(0.35, 0.5)
        y = vo.call(rng, s, [(0.0, f0 * 1.2), (0.06, f0 * 2.1), (s, f0 * 1.7)], [(0.0, "a"), (s * 0.5, "ae"), (s, "a")],
                    [(0.0, 0.0), (0.02, 1.0), (s * 0.7, 0.8), (s, 0.0)], rate, tract=1.9, breath=0.2, jitter=0.05,
                    shimmer=0.25, drive=1.8)
        core.mix_into(out, fx.frames(t, rate), _norm(y), 1.0)
    if rng.random() < 0.4:    # a shake of wings
        m = fx.frames(0.4, rate)
        tt = fx.t_axis(m, rate)
        flaps = np.clip(np.sin(TWO_PI * rng.uniform(14.0, 18.0) * tt), 0.0, 1.0) ** 3 * np.exp(-tt / 0.15)
        core.mix_into(out, fx.frames(rng.uniform(0.0, seconds - 0.5), rate), fx.noise(m, rng, 500.0, 5000.0, rate) * flaps, 0.15)
    return outdoors(out, rng, rate, rng.uniform(12.0, 25.0), walls=0.4)


def pig(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A pig rooting: two to five grunts - short, low (60-110 Hz), very nasal and rough, half voice
    half snort - at a snuffling pace; sometimes a snort through the nose."""
    out = []
    f0 = rng.uniform(65.0, 105.0)
    for _k in range(int(rng.integers(2, 6))):
        s = rng.uniform(0.12, 0.26)
        y = vo.call(rng, s, [(0.0, f0 * 1.1), (s, f0 * 0.85)], [(0.0, "m"), (s * 0.4, "uh"), (s, "m")],
                    [(0.0, 0.0), (0.015, 1.0), (s * 0.6, 0.7), (s, 0.0)], rate, tract=0.8, breath=0.45, jitter=0.06,
                    shimmer=0.35, sub=0.5, growl_hz=rng.uniform(30.0, 45.0), growl=0.7, drive=1.8, bw_scale=1.8)
        out.append(_norm(y) * rng.uniform(0.6, 1.0))
        out.append(np.zeros(fx.frames(rng.uniform(0.08, 0.3), rate)))
    if rng.random() < 0.5:
        m = fx.frames(0.25, rate)
        snort = fx.noise(m, rng, 300.0, 3000.0, rate) * fx.env_ad(m, rate, 0.01, 0.06) \
            * (1.0 + 0.6 * np.sin(TWO_PI * 35.0 * fx.t_axis(m, rate)))
        out.append(0.6 * _norm(snort))
    return outdoors(np.concatenate(out), rng, rate, rng.uniform(10.0, 22.0), walls=0.4)


def bark(rng: np.random.Generator, f0: float, tract: float, rate: int = RATE, woof: bool = False) -> np.ndarray:
    """One bark: the voice bursts on at full force (5 ms), the pitch leaps up a fifth in 20 ms and
    falls back fast, the jaw open ("a") then closing ("uh"), breathy and rough, gone in 0.1-0.2 s.
    A "woof" is lower, rounder ("u-o") and a little longer."""
    s = rng.uniform(0.13, 0.2) if woof else rng.uniform(0.09, 0.15)
    top = f0 * (1.35 if woof else 1.55)
    vow = [(0.0, "u"), (0.03, "o"), (s, "uh")] if woof else [(0.0, "ae"), (0.025, "a"), (s, "uh")]
    y = vo.call(rng, s, [(0.0, f0), (0.02, top), (s * 0.6, f0 * 1.05), (s, f0 * 0.8)], vow,
                [(0.0, 0.0), (0.005, 1.0), (0.03, 0.9), (s, 0.0)], rate, tract=tract, breath=0.3, jitter=0.04,
                shimmer=0.2, sub=0.2, drive=2.2, tilt_db=1.0, bw_scale=1.5)
    # the amplitude falls exponentially after the burst (a bark has no sustain)
    y = y * np.exp(-fx.t_axis(y.shape[0], rate) / (0.06 if not woof else 0.08))
    return _norm(y)


def farm_dog(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A farm dog barking: two to five barks at an uneven pace, the pitch wandering a little from
    bark to bark, sometimes a low "woof" first, sometimes a short whine after."""
    f0 = rng.uniform(300.0, 440.0)
    tract = rng.uniform(1.2, 1.4)
    parts = []
    if rng.random() < 0.3:
        parts.append(bark(rng, f0 * 0.7, tract * 0.9, rate, woof=True))
        parts.append(np.zeros(fx.frames(rng.uniform(0.25, 0.45), rate)))
    for _k in range(int(rng.integers(2, 6))):
        parts.append(bark(rng, f0 * rng.uniform(0.92, 1.1), tract, rate) * rng.uniform(0.7, 1.0))
        parts.append(np.zeros(fx.frames(rng.uniform(0.18, 0.5), rate)))
    if rng.random() < 0.25:
        parts.append(fx.lowpass(vo.yelp(rng, 0.35, rate, f0 * 2.0, f0 * 1.6, tract, whine=True), 3500.0, 2.0, rate) * 0.2)
    return outdoors(np.concatenate(parts), rng, rate, rng.uniform(15.0, 35.0), walls=0.5)


# --------------------------------------------------------------------------- birds


def whistle(freq: np.ndarray, amp: np.ndarray, rate: int = RATE, second: float = 0.04) -> np.ndarray:
    """A bird's whistle: a near-pure tone whose phase integrates the frequency contour, with a
    trace of the second harmonic (a syrinx is no flute, but close)."""
    ph = TWO_PI * np.cumsum(freq) / rate
    return amp * (np.sin(ph) + second * np.sin(2.0 * ph))


def note(rng: np.random.Generator, f_pts, seconds: float, rate: int = RATE, shape: str = "bell",
         trill_hz: float = 0.0, trill_depth: float = 0.0) -> np.ndarray:
    """One bird note: a frequency path (fractions of its length, Hz) and an envelope ("bell": a
    rounded swell; "pluck": fast attack, falling), with an optional trill (frequency wobble)."""
    n = fx.frames(seconds, rate)
    t = fx.t_axis(n, rate)
    u = t / max(seconds, 1e-6)
    f = np.interp(u, [p[0] for p in f_pts], [p[1] for p in f_pts])
    if trill_hz > 0.0:
        f = f * (1.0 + trill_depth * np.sin(TWO_PI * trill_hz * t + rng.uniform(0, TWO_PI)))
    if shape == "pluck":
        env = np.clip(u / 0.08, 0.0, 1.0) * np.exp(-u * 3.0)
    else:
        env = np.sin(np.pi * np.clip(u, 0.0, 1.0)) ** 1.2
    return whistle(f, env, rate)


def skylark(rng: np.random.Generator, seconds: float = 1.45, rate: int = RATE) -> np.ndarray:
    """A skylark singing high over the fields: an unbroken, hurried stream of short notes (30-90 ms)
    of every shape - rising and falling slurs, quick trills, buzzy notes, repeated chips - between
    2.2 and 6 kHz, the pitch centre wandering."""
    n = fx.frames(seconds + 0.3, rate)
    out = np.zeros(n)
    t = 0.03
    centre = rng.uniform(3200.0, 4200.0)
    while t < seconds - 0.08:
        d = rng.uniform(0.03, 0.09)
        c = float(np.clip(centre * rng.uniform(0.75, 1.3), 2200.0, 6000.0))
        kind = rng.random()
        if kind < 0.35:
            sig = note(rng, [(0.0, c * 0.8), (1.0, c * 1.2)], d, rate)
        elif kind < 0.6:
            sig = note(rng, [(0.0, c * 1.25), (1.0, c * 0.85)], d, rate)
        elif kind < 0.8:
            sig = note(rng, [(0.0, c), (1.0, c * 1.05)], d * 1.4, rate, trill_hz=rng.uniform(70.0, 120.0), trill_depth=0.12)
        else:
            sig = note(rng, [(0.0, c * 1.1), (0.5, c * 0.9), (1.0, c * 1.1)], d, rate, "pluck")
        core.mix_into(out, fx.frames(t, rate), sig, rng.uniform(0.5, 1.0))
        t += d + rng.uniform(0.0, 0.025)
        centre = float(np.clip(centre * rng.uniform(0.94, 1.06), 2800.0, 4800.0))
    return outdoors(out, rng, rate, rng.uniform(25.0, 45.0))


def blackbird(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A blackbird's song phrase from a rooftop or a branch: three to six low, fluted notes (1.4-3
    kHz) slurring up or down, unhurried, then a quick, quiet, high twitter (4-7 kHz) to end it."""
    n = fx.frames(3.2, rate)
    out = np.zeros(n)
    t = 0.03
    base = rng.uniform(1500.0, 2100.0)
    for _k in range(int(rng.integers(3, 7))):
        d = rng.uniform(0.12, 0.3)
        a = base * rng.uniform(0.85, 1.5)
        b = a * rng.uniform(0.7, 1.35)
        mid = (a + b) * 0.5 * rng.uniform(0.95, 1.15)
        core.mix_into(out, fx.frames(t, rate), note(rng, [(0.0, a), (0.5, mid), (1.0, b)], d, rate), rng.uniform(0.7, 1.0))
        t += d + rng.uniform(0.03, 0.1)
    t += rng.uniform(0.02, 0.08)
    for _k in range(int(rng.integers(4, 10))):
        d = rng.uniform(0.025, 0.05)
        c = rng.uniform(4000.0, 6800.0)
        core.mix_into(out, fx.frames(t, rate), note(rng, [(0.0, c * 1.15), (1.0, c * 0.85)], d, rate, "pluck"),
                      rng.uniform(0.06, 0.16))
        t += d + rng.uniform(0.005, 0.02)
    return outdoors(out[:fx.frames(t + 0.1, rate)], rng, rate, rng.uniform(15.0, 35.0), walls=0.2)


def chaffinch(rng: np.random.Generator, rate: int = RATE) -> np.ndarray:
    """A chaffinch's song: a trill of falling notes that speeds up and drops in pitch over two or
    three sections, ending in a flourish ("chip-chip-chip-tell-tell-cherry-erry-tissi-chooEEo")."""
    n = fx.frames(3.0, rate)
    out = np.zeros(n)
    t = 0.03
    top = rng.uniform(5500.0, 6500.0)
    for sec in range(int(rng.integers(2, 4))):
        notes = int(rng.integers(4, 8))
        gap = rng.uniform(0.09, 0.12) * (0.82 ** sec)
        for k in range(notes):
            d = gap * 0.65
            f_hi = top * (0.92 ** sec) * (0.995 ** k)
            core.mix_into(out, fx.frames(t, rate), note(rng, [(0.0, f_hi), (1.0, f_hi * 0.6)], d, rate, "pluck"),
                          0.6 + 0.1 * sec)
            t += gap
    d = rng.uniform(0.2, 0.3)
    f = rng.uniform(2800.0, 3400.0)
    core.mix_into(out, fx.frames(t, rate), note(rng, [(0.0, f * 0.9), (0.3, f * 1.5), (0.7, f * 1.25), (1.0, f * 0.7)],
                                                d, rate), 1.0)
    t += d
    return outdoors(out[:fx.frames(t + 0.1, rate)], rng, rate, rng.uniform(15.0, 30.0), walls=0.2)
