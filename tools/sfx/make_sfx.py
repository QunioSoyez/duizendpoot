r"""Makes Duizendpoot's retro sound effects (design §9 Round 8 P8) as .wav files in audio\.

Standard library only. Run from the repo root:
    python tools\sfx\make_sfx.py              makes only sounds missing from audio\
    python tools\sfx\make_sfx.py pop chirp    remakes just these (overwrites them)
    python tools\sfx\make_sfx.py --all        remakes every sound (overwrites your own files too)
Every file is replaceable: drop your own .wav (same name) into audio\ instead; a plain
run never touches a file that's already there.
Godot needs one --import afterwards to pick up new or changed files.
Same output every run (fixed noise seed), so re-running doesn't churn git.

Sounds (where they play: callers of main\sound.gd):
  munch    one bite while eating
  chirp    happy: rub hearts, ball brought back, meal / clean finished, Sound turned on
  bubble   a soap bubble while scrubbing
  bounce   the ball hitting a wall or hopping
  pop      growing a segment
  sad      back after a long time away (sad shrink / de-evolve)
  whoosh   evolution screen: the white flash
  jingle   evolution screen: the new form revealed
"""

import math
import os
import random
import struct
import wave

RATE = 22050  # plenty for chiptune bleeps, half the file size of 44.1 kHz
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio")

_rng = random.Random(1000)  # "duizend": fixed seed = same files every run


# ---------------------------------------------------------------- building blocks

def silence(seconds):
    return [0.0] * int(seconds * RATE)


def tone(f0, f1, seconds, wave_kind="square", duty=0.5, vol=0.5,
         attack=0.005, release=0.03, vibrato=0.0, vib_rate=6.0):
    """One note sliding from f0 to f1 Hz (exponential slide sounds natural)."""
    n = int(seconds * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        k = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** k
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * vib_rate * t)
        phase = (phase + f / RATE) % 1.0
        if wave_kind == "square":
            s = 1.0 if phase < duty else -1.0
        elif wave_kind == "triangle":
            s = 4.0 * abs(phase - 0.5) - 1.0
        else:  # sine
            s = math.sin(2 * math.pi * phase)
        out.append(s * vol * _env(t, seconds, attack, release))
    return out


def noise(seconds, vol=0.5, attack=0.002, release=0.04, smooth=0.0):
    """White noise; smooth 0..1 = simple low-pass (higher = duller, crunchier)."""
    n = int(seconds * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        s = _rng.uniform(-1.0, 1.0)
        last = last * smooth + s * (1.0 - smooth)
        out.append(last * vol * _env(t, seconds, attack, release))
    return out


def noise_sweep(seconds, smooth0, smooth1, vol=0.5, attack=0.1, release=0.3):
    """Noise whose low-pass opens or closes over time (whoosh)."""
    n = int(seconds * RATE)
    out = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        k = i / max(1, n - 1)
        sm = smooth0 + (smooth1 - smooth0) * k
        last = last * sm + _rng.uniform(-1.0, 1.0) * (1.0 - sm)
        out.append(last * vol * _env(t, seconds, attack, release))
    return out


def _env(t, length, attack, release):
    a = min(1.0, t / attack) if attack > 0 else 1.0
    r = min(1.0, (length - t) / release) if release > 0 else 1.0
    return max(0.0, min(a, r))


def mix(*tracks):
    n = max(len(tr) for tr in tracks)
    out = [0.0] * n
    for tr in tracks:
        for i, s in enumerate(tr):
            out[i] += s
    return out


def at(seconds, track):
    """Delays a track (for mixing several notes)."""
    return silence(seconds) + track


def cat(*tracks):
    out = []
    for tr in tracks:
        out += tr
    return out


def save(name, samples, peak=0.8):
    top = max(1e-9, max(abs(s) for s in samples))
    gain = peak / top  # every file peaks at the same level; tuning [sound] volume_db sets loudness
    path = os.path.join(OUT_DIR, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print("  %-8s %.2f s" % (name, len(samples) / RATE))


def note(name):
    """'C5' -> Hz."""
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    semis = names[name[0]]
    rest = name[1:]
    if rest.startswith("#"):
        semis += 1
        rest = rest[1:]
    elif rest.startswith("b"):
        semis -= 1
        rest = rest[1:]
    midi = 12 * (int(rest) + 1) + semis
    return 440.0 * 2 ** ((midi - 69) / 12)


# ---------------------------------------------------------------- the sounds

def munch():
    # A crunchy bite: dull noise + a quick low square drop.
    return mix(noise(0.07, 0.6, release=0.04, smooth=0.75),
               tone(220, 110, 0.06, "square", 0.3, 0.25, release=0.03))


def chirp():
    # Two quick rising peeps.
    return cat(tone(1200, 1700, 0.06, "square", 0.25, 0.4, release=0.02),
               silence(0.025),
               tone(1500, 2300, 0.08, "square", 0.25, 0.4, release=0.04))


def bubble():
    # A soft "bloop": sine sliding up.
    return tone(380, 1100, 0.07, "sine", vol=0.6, attack=0.004, release=0.03)


def bounce():
    # A boing: triangle dropping in pitch.
    return tone(320, 140, 0.09, "triangle", vol=0.7, release=0.05)


def pop():
    # Grow pop: a fast square sweep up with a puff of noise.
    return mix(tone(300, 1000, 0.1, "square", 0.5, 0.35, release=0.04),
               noise(0.04, 0.25, release=0.03, smooth=0.3))


def sad():
    # Two falling notes, slow vibrato: "aww".
    return cat(tone(note("G4"), note("G4") * 0.98, 0.3, "triangle", vol=0.6,
                    attack=0.02, release=0.08, vibrato=0.01, vib_rate=5),
               tone(note("Eb4"), note("Eb4") * 0.94, 0.55, "triangle", vol=0.6,
                    attack=0.02, release=0.3, vibrato=0.015, vib_rate=5))


def whoosh():
    # Air rushing out at the flash: noise opening up, then closing.
    up = noise_sweep(0.35, 0.97, 0.6, vol=0.6, attack=0.25, release=0.02)
    down = noise_sweep(0.45, 0.6, 0.97, vol=0.6, attack=0.02, release=0.4)
    return cat(up, down)


def jingle():
    # Ta-da: quick rising arpeggio, then a held chord with a little sparkle on top.
    step = 0.09
    notes = ["C5", "E5", "G5", "C6"]
    run = mix(*[at(i * step, tone(note(n), note(n), step * 1.1, "square", 0.25, 0.35,
                                  release=0.02)) for i, n in enumerate(notes)])
    start = len(notes) * step + 0.03
    chord = mix(*[at(start, tone(note(n), note(n), 0.8, wave_kind, 0.25, vol,
                                 attack=0.01, release=0.5, vibrato=0.006))
                  for n, wave_kind, vol in [("C5", "square", 0.22), ("E5", "square", 0.2),
                                            ("G5", "triangle", 0.35), ("C4", "triangle", 0.35)]])
    sparkle = mix(*[at(start + 0.1 + i * 0.07, tone(note(n), note(n), 0.05, "square", 0.125,
                                                     0.15, release=0.03))
                    for i, n in enumerate(["G6", "C7", "E7"])])
    return mix(run, chord, sparkle)


SOUNDS = [("munch", munch), ("chirp", chirp), ("bubble", bubble), ("bounce", bounce),
          ("pop", pop), ("sad", sad), ("whoosh", whoosh), ("jingle", jingle)]


if __name__ == "__main__":
    import sys
    args = sys.argv[1:]
    known = [name for name, _ in SOUNDS]
    asked = [a for a in args if a != "--all"]
    bad = [a for a in asked if a not in known]
    if bad:
        sys.exit("Unknown sound(s): %s. Names: %s (or --all)." % (", ".join(bad), ", ".join(known)))
    os.makedirs(OUT_DIR, exist_ok=True)
    print("Making sounds in", os.path.normpath(OUT_DIR))
    made = 0
    for name, make in SOUNDS:
        exists = os.path.exists(os.path.join(OUT_DIR, name + ".wav"))
        if "--all" in args or name in asked or (not asked and not exists):
            save(name, make())
            made += 1
        elif not asked:
            print("  %-8s kept (already there; name it or use --all to remake)" % name)
    if made:
        print("Done: %d sound(s) made. Run Godot --import once so the app sees them." % made)
    else:
        print("Nothing to make: every sound is already there.")
