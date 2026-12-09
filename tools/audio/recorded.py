#!/usr/bin/env python3
"""The recorded sounds of Giantborn (SOUND2): field recordings dedicated to the public domain
(CC0 or public domain, each checked on its own source page), cut into short takes.

    python3 tools/audio/recorded.py --check
    python3 tools/audio/recorded.py --import=<take>[,<take>] --source=<source id>=<file> [...]

A recording is an input, not a generated output: nothing here can regenerate it from a seed. Its
facts live in tools/audio/recorded.json:

    sources  one entry per downloaded recording: title, page (the source page the licence was
             read on), url (the file fetched), author, licence ("CC0" or "Public domain"),
             fetched (the date), sha256 and bytes of the downloaded file
    takes    one entry per shipped file (res:// path): source, the cut (start_s, end_s, channel),
             the edits (highpass_hz, lowpass_hz, notch_hz, peaks, gate_db, fade_in_s, fade_out_s,
             norm, loop, crossfade_s), kind, scope, quality, est_kbps, and what the import wrote:
             frames, rate, channels, seconds, master_hash, file_hash, size

--import re-cuts takes from their downloaded sources (refused when a source's sha256 differs from
the registry) through the same chain as the generators (ffmpeg decodes to float at 22050 Hz, the
edits in float64, synth.core's normalisation and checks, encode.py's bit-exact libvorbis) and
records the hashes. build_audio.py lists every take in assets/audio/manifest.json (family
"recorded"), and --verify checks each by its hashes - the registry, the manifest and the shipped
file must agree - instead of regenerating it. --check does only that.

Edits a take may name (all optional; applied in this order):
    channel      "mix" (default), "left" or "right": which channel of a stereo source
    highpass_hz / lowpass_hz        second-order Butterworth (RBJ biquads, Q 0.707), run twice
    notch_hz     [hz, ...]          narrow notches (Q 8) for a hum or an insect's tone
    peaks        [[hz, q, gain_db]] peaking EQ
    gate_db      a soft downward expander: 30 ms frames under (frame peak - gate_db) are lowered
                 6 dB per 6 dB below, so the background between calls sinks
    fade_in_s / fade_out_s          linear fades (defaults 0.01 / 0.05)
    loop, crossfade_s               a seamless loop (synth.core.crossfade_loop)
    norm         {"peak_db": x}, {"lufs": x, "max_peak_db": y} or {"loud1s_lufs": x, "max_peak_db": y}
                 (the loudest second's loudness: how a cue's recorded takes are matched to its
                 generated ones); the default is a -3 dBFS peak
"""

from __future__ import annotations

import os
import sys

sys.dont_write_bytecode = True

for _var in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "NUMEXPR_NUM_THREADS"):
    os.environ.setdefault(_var, "1")

import hashlib
import json
import math
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
REGISTRY = HERE / "recorded.json"
sys.path.insert(0, str(HERE))

import numpy as np  # noqa: E402

import encode  # noqa: E402
from synth import core  # noqa: E402

FAMILY = "recorded"
RATE = 22050
LICENCES = ("CC0", "Public domain")
SOURCE_KEYS = ("title", "page", "url", "author", "licence", "fetched", "sha256", "bytes")
TAKE_KEYS = ("source", "start_s", "end_s", "kind", "scope", "frames", "rate", "channels", "seconds",
             "master_hash", "file_hash", "size")


class RecordedError(RuntimeError):
    pass


def load(path: Path = REGISTRY) -> dict:
    if not Path(path).exists():
        return {"sources": {}, "takes": {}}
    return json.loads(Path(path).read_text(encoding="utf-8"))


def save(doc: dict, path: Path = REGISTRY) -> None:
    Path(path).write_text(json.dumps(doc, sort_keys=True, indent=1, ensure_ascii=True) + "\n", encoding="utf-8")


def problems(doc: dict) -> list:
    """What is wrong with the registry itself: a missing fact, a licence other than CC0 or public
    domain, a take whose source is not listed, a take not under assets/audio/recorded/."""
    out = []
    for sid, s in sorted(doc.get("sources", {}).items()):
        for key in SOURCE_KEYS:
            if key not in s or s[key] in ("", None):
                out.append("source %s: no %s" % (sid, key))
        if s.get("licence") not in LICENCES:
            out.append("source %s: licence %r is not CC0 or public domain" % (sid, s.get("licence")))
    for path, t in sorted(doc.get("takes", {}).items()):
        for key in TAKE_KEYS:
            if key not in t:
                out.append("%s: no %s" % (path, key))
        if t.get("source") not in doc.get("sources", {}):
            out.append("%s: source %r is not listed" % (path, t.get("source")))
        if not path.startswith("res://assets/audio/recorded/") or not path.endswith(".ogg"):
            out.append("%s: takes ship as res://assets/audio/recorded/*.ogg" % path)
        if t.get("kind") not in ("loop", "oneshot"):
            out.append("%s: kind must be loop or oneshot" % path)
    return out


def manifest_entries(doc: dict) -> dict:
    """The manifest entry of every take (family "recorded"): what the take is, where it came from
    and the hashes --verify compares instead of regenerating."""
    out = {}
    for path, t in sorted(doc.get("takes", {}).items()):
        s = doc["sources"][t["source"]]
        e = {"family": FAMILY, "generator": "recorded", "function": "import", "recorded": True,
             "source": t["source"], "source_url": s["url"], "source_page": s["page"],
             "source_hash": s["sha256"], "licence": s["licence"], "author": s["author"],
             "kind": t["kind"], "scope": t["scope"], "frames": int(t["frames"]), "rate": int(t["rate"]),
             "channels": int(t["channels"]), "seconds": float(t["seconds"]),
             "loop": bool(t.get("loop", t["kind"] == "loop")), "quality": float(t.get("quality", 0)),
             "master_hash": t["master_hash"], "file_hash": t["file_hash"], "size": int(t["size"])}
        if "est_kbps" in t:
            e["est_kbps"] = float(t["est_kbps"])
        out[path] = e
    return out


def shipped_problems(doc: dict, root: Path = ROOT) -> list:
    """Takes whose shipped file is missing or differs from the registry's hash and size."""
    out = []
    for path, t in sorted(doc.get("takes", {}).items()):
        f = Path(root) / path[len("res://"):]
        if not f.exists():
            out.append("%s: a recorded take is missing" % path)
            continue
        data = f.read_bytes()
        if core.sha256(data) != t.get("file_hash") or len(data) != int(t.get("size", -1)):
            out.append("%s: the shipped take differs from tools/audio/recorded.json" % path)
    return out


# --------------------------------------------------------------------------- import


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def decode(path: Path, channel: str) -> np.ndarray:
    """The source as float64 mono at 22050 Hz (ffmpeg's resampler; one channel or the mix)."""
    pan = {"mix": None, "left": "pan=mono|c0=c0", "right": "pan=mono|c0=c1"}[channel]
    cmd = [encode.ffmpeg_path(), "-nostdin", "-v", "error", "-i", str(path)]
    if pan:
        cmd += ["-af", pan]
    cmd += ["-f", "f64le", "-ac", "1", "-ar", str(RATE), "-"]
    raw = subprocess.run(cmd, check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype="<f8").astype(np.float64)


def _gate(x: np.ndarray, depth_db: float) -> np.ndarray:
    """A soft downward expander (ratio 2): 30 ms frames under the take's loudest frame minus
    depth_db are lowered as far again; the gain is smoothed over 20 ms."""
    hop = int(0.03 * RATE)
    n = x.shape[0]
    frames = max(1, (n + hop - 1) // hop)
    pk = np.array([np.max(np.abs(x[i * hop:(i + 1) * hop])) if i * hop < n else 0.0 for i in range(frames)])
    lvl = 20.0 * np.log10(np.maximum(pk, 1e-9))
    thr = float(np.max(lvl)) - float(depth_db)
    gdb = np.where(lvl < thr, (lvl - thr), 0.0)
    g = 10.0 ** (gdb / 20.0)
    gs = np.repeat(g, hop)[:n]
    k = max(1, int(0.02 * RATE))
    kern = np.ones(k) / k
    gs = np.convolve(np.concatenate([np.full(k, gs[0]), gs, np.full(k, gs[-1])]), kern, mode="same")[k:k + n]
    return x * gs


def loud1s(x: np.ndarray) -> float:
    """The loudness of the take's loudest second (K-weighted, LUFS; 1 s windows at a 0.25 s hop):
    a spot is heard by its body, not its silences, so recorded and generated takes of one cue are
    matched by it (SOUND1's bank volumes were set by the same measure)."""
    w = RATE
    n = x.shape[0]
    return max(core.loudness_lufs(x[i:i + w], RATE) for i in range(0, max(1, n - w + 1), w // 4))


def process(src: np.ndarray, t: dict) -> np.ndarray:
    a = int(round(float(t["start_s"]) * RATE))
    b = int(round(float(t["end_s"]) * RATE))
    if not 0 <= a < b <= src.shape[0]:
        raise RecordedError("cut %.3f-%.3f s is outside the source (%.3f s)" % (
            t["start_s"], t["end_s"], src.shape[0] / RATE))
    x = np.array(src[a:b], dtype=np.float64)
    x = x - float(np.mean(x))
    for _ in range(2):
        if t.get("highpass_hz"):
            x = core.biquad(x, core.biquad_coeffs("highpass", float(t["highpass_hz"]), 0.7071, RATE))
        if t.get("lowpass_hz"):
            x = core.biquad(x, core.biquad_coeffs("lowpass", float(t["lowpass_hz"]), 0.7071, RATE))
    for hz in t.get("notch_hz", []):
        x = core.biquad(x, core.biquad_coeffs("notch", float(hz), 8.0, RATE))
    for hz, q, gain in t.get("peaks", []):
        x = core.biquad(x, core.biquad_coeffs("peak", float(hz), float(q), RATE, float(gain)))
    if t.get("gate_db"):
        x = _gate(x, float(t["gate_db"]))
    if t.get("loop", t["kind"] == "loop"):
        x = core.crossfade_loop(x, int(float(t.get("crossfade_s", 1.0)) * RATE))
    else:
        x = core.fade(x, RATE, float(t.get("fade_in_s", 0.01)), float(t.get("fade_out_s", 0.05)))
    x = x - float(np.mean(x))
    norm = {"peak_db": -3.0}
    norm.update(t.get("norm", {}))
    if "loud1s_lufs" in norm:
        gain = core.db_to_gain(float(norm["loud1s_lufs"]) - loud1s(x))
        x = x * gain
        if core.peak(x) > core.db_to_gain(float(norm.get("max_peak_db", -3.0))):
            x = core.normalize_peak(x, float(norm.get("max_peak_db", -3.0)))
    elif "lufs" in norm:
        x = core.normalize_lufs(x, RATE, float(norm["lufs"]), float(norm.get("max_peak_db", -3.0)))
    else:
        x = core.normalize_peak(x, float(norm["peak_db"]))
    return x


def build_audio_header_kb() -> float:
    """build_audio.OGG_HEADER_BYTES in KB (3.7), read without importing build_audio (which imports this)."""
    return 3.7


def import_takes(doc: dict, names: list, sources: dict, root: Path = ROOT) -> list:
    """Re-cuts the named takes (paths or file stems) from `sources` ({source id: file}); returns
    the paths written. Refuses a source whose hash is not the registry's."""
    encode.check_encoder()
    takes = doc["takes"]
    chosen = [p for p in sorted(takes) if p in names or Path(p).stem in names or "all" in names]
    if not chosen:
        raise RecordedError("no take named %s" % ", ".join(names))
    cache = {}
    written = []
    with tempfile.TemporaryDirectory() as tmp:
        for path in chosen:
            t = takes[path]
            sid = t["source"]
            if sid not in sources:
                raise RecordedError("%s needs --source=%s=<file>" % (path, sid))
            src_file = Path(sources[sid])
            if sha256_file(src_file) != doc["sources"][sid]["sha256"]:
                raise RecordedError("%s is not the registered download of %s (sha256 differs)" % (src_file, sid))
            key = (sid, t.get("channel", "mix"))
            if key not in cache:
                cache[key] = decode(src_file, t.get("channel", "mix"))
            x = process(cache[key], t)
            loop = bool(t.get("loop", t["kind"] == "loop"))
            bad = core.check_signal(x, RATE, t["kind"], loop)
            if bad:
                raise RecordedError("%s: %s" % (path, "; ".join(bad)))
            master = core.wav_bytes_f32(x, RATE)
            m = Path(tmp) / (Path(path).stem + ".wav")
            m.write_bytes(master)
            dest = Path(root) / path[len("res://"):]
            encode.encode_ogg(m, dest, float(t.get("quality", 0)), RATE, 1)
            data = dest.read_bytes()
            seconds = x.shape[0] / RATE
            t.update({"frames": int(x.shape[0]), "rate": RATE, "channels": 1,
                      "seconds": round(seconds, 6), "master_hash": core.sha256(master),
                      "file_hash": core.sha256(data), "size": len(data),
                      # build_audio's pre-encoding estimate, exact for the shipped file (rounded up)
                      "est_kbps": math.ceil((len(data) / 1024.0 - build_audio_header_kb()) / seconds * 100.0) / 100.0})
            written.append(path)
    return written


def main(argv: list) -> int:
    names = []
    sources = {}
    check = False
    for arg in argv:
        if arg.startswith("--import="):
            names += [s for s in arg[len("--import="):].split(",") if s]
        elif arg.startswith("--source="):
            sid, _, f = arg[len("--source="):].partition("=")
            sources[sid] = f
        elif arg == "--check":
            check = True
        elif arg in ("-h", "--help"):
            print(__doc__)
            return 0
        else:
            print("recorded.py: unknown option %s" % arg, file=sys.stderr)
            return 2
    doc = load()
    try:
        if names:
            for p in import_takes(doc, names, sources):
                t = doc["takes"][p]
                print("%-52s %6.2f s %7d bytes" % (p, t["seconds"], t["size"]))
            save(doc)
        bad = problems(doc) + shipped_problems(doc)
        for line in bad:
            print("RECORDED: " + line)
        if check or not names:
            print("RECORDED %s: %d takes from %d sources" % ("FAILED" if bad else "OK", len(doc.get("takes", {})),
                                                            len(doc.get("sources", {}))))
        return 1 if bad else 0
    except (RecordedError, encode.EncoderError, subprocess.CalledProcessError) as err:
        print("recorded.py: %s" % err, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
