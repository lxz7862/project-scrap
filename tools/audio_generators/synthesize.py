"""Render PROJECT SCRAP's original score and Foley as deterministic 22.05 kHz PCM."""
from array import array
from dataclasses import dataclass
from functools import lru_cache
from math import exp, pi, sin, sqrt, tanh, tau
from pathlib import Path
from random import Random
import struct
import sys
import wave

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
RATE = 22050
SOUNDS = {
    "step": (.13, 124, 48, .47, .28), "land": (.23, 91, 36, .72, .47),
    "metal": (.24, 555, 171, .65, .31), "boost": (.32, 54, 198, .28, .52),
    "pulse": (.15, 742, 140, .55, .18), "blade": (.22, 363, 1079, .39, .32),
    "cannon": (.33, 204, 46, .71, .48), "explode": (.52, 117, 29, .55, .65),
    "swap": (.25, 376, 680, .47, .24), "hurt": (.25, 230, 43, .58, .41),
    "ui": (.09, 536, 780, .32, .017), "tell": (.23, 250, 460, .28, .045),
    "salvage": (.30, 349, 988, .36, .035),
}


def wav(name, channels, samples, loop=False):
    pcm = array("h", (int(max(-1, min(1, p)) * 32767) for p in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as output:
        output.setparams((channels, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(pcm.tobytes())
    if loop:
        # RIFF sampler chunk: one forward loop, with an inclusive end frame.
        last_frame = len(pcm) // channels - 1
        smpl = struct.pack("<15I", 0, 0, round(1e9 / RATE), 60, 0, 0, 0, 1, 0,
                           0, 0, 0, last_frame, 0, 0)
        with path.open("r+b") as output:
            output.seek(0, 2)
            output.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
            riff_size = output.tell() - 8
            output.seek(4)
            output.write(struct.pack("<I", riff_size))


def sound(name, duration, start, end, tonal, grain, seed):
    random = Random(seed)
    phase = low = 0.
    samples = []
    for i in range(int(RATE * duration)):
        t = i / RATE
        p = t / duration
        hz = start + (end - start) * p ** .53
        phase += tau * hz / RATE
        noise = random.uniform(-1, 1)
        low = .84 * low + .16 * noise
        transient = exp(-p * 9) * (noise - low)
        body = (sin(phase) + .29 * sin(phase * 2.17) + .18 * sin(phase * 4.3)) * tonal
        shape = min(1, t * 550) * (1 - p) ** 2.6
        if name == "swap":
            shape *= .43 + .57 * (sin(3.5 * pi * p) ** 2)
        samples.append(shape * (body + grain * (low * 2.3 + transient)))
    wav(name, 1, samples)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def bell(name, pitches):
    span = .89
    data = []
    frequencies = [hz(p) for p in pitches]
    for i in range(int(span * RATE)):
        t = i / RATE
        sample = 0.
        for step, f in enumerate(frequencies):
            u = t - step * .12
            if u >= 0:
                phase = tau * f * u
                sample += .24 * sin(phase + .79 * sin(phase * 2)) * min(1, u * 200) * exp(-u * 7)
        data.append(sample * min(1, (span - t) * 26))
    wav(name, 1, data)


@dataclass(frozen=True)
class Score:
    bpm: int
    tonic: int                 # MIDI pitch in the bass register
    scale: tuple               # Intervals above the tonic
    chords: tuple              # Zero-based scale degrees
    bass: str                  # Sixteenth-note grid: digits are chord-relative degrees
    arp: str                   # As above, up two octaves
    motif: tuple               # (beat, length in beats, scale degree)
    bass_voice: str
    lead_voice: str
    pad_voice: str
    kick: str
    snare: str
    hats: str
    accent: str
    level: float


MINOR = (0, 2, 3, 5, 7, 8, 10)
DORIAN = (0, 2, 3, 5, 7, 9, 10)
PHRYGIAN = (0, 1, 3, 5, 7, 8, 10)
TRACKS = {
    "hangar": Score(92, 38, DORIAN, (0, 0, 3, 3, 0, 5, 3, 4),
        "0.......4...5...", "..2.......4...5.", ((.5, 1.4, 4), (2.5, .9, 5)),
        "sub", "tine", "pad", "X.........x.....", "........x.......", "..x...x...x...x.", "rim", .63),
    "sortie": Score(132, 40, PHRYGIAN, (0, 1, 0, 6, 0, 1, 5, 1),
        "0..00.4.0.1.0.6.", "..0...1...4.1...", ((0, .65, 0), (1.5, .32, 1), (2, 1.1, 4)),
        "grit", "reed", "pad", "X..x....X.x...x.", "....X.......X..x", "..x...X.x.x...X.", "anvil", 1.0),
    "sec02_viaduct": Score(140, 33, MINOR, (0, 5, 2, 6, 0, 3, 5, 6),
        "0.4.7.4.0.2.4.6.", "0247420402474240", ((0, 1.35, 7), (1.75, .5, 6), (2.5, .9, 4)),
        "pluck", "neon", "pad", "X.....x..X.x....", "....X..x....X.x.", "x.X.x.XXx.X.x.X.", "rim", .91),
    "sec03_cryo": Score(124, 36, (0, 2, 3, 6, 7, 9, 10), (0, 0, 6, 3, 0, 2, 3, 6),
        "0.......0..4....", "0..3....6..4..2.", ((.75, 1.8, 3), (3, .85, 6)),
        "sub", "glass", "hollow", "X.......x..x....", "........X......x", "..x...x.......X.", "glass", .77),
    "sec04_convoy": Score(146, 30, MINOR, (0, 0, 5, 4, 0, 3, 5, 6),
        "0004000700040046", "0...2.4.0...4.2.", ((0, .67, 4), (.75, .4, 4), (1.5, 1.25, 7), (3.25, .55, 6)),
        "chug", "brass", "reed", "X...x...X..x..x.", "....X.......X...", "x.X.x.X.x.X.x.XX", "anvil", 1.0),
    "sec05_orbital": Score(138, 32, MINOR, (0, 3, 5, 6, 0, 2, 3, 4),
        "0...4...7...6.4.", "0.247.420.467.42", ((0, 1.7, 7), (2, .7, 9), (3, .9, 11)),
        "pluck", "strings", "strings", "X.......X.....x.", "....x.......X...", "..X.x.X...X.x.X.", "chime", .89),
    "boss": Score(152, 31, PHRYGIAN, (0, 1, 0, 3, 0, 6, 1, 0),
        "00.1..0.00.4.6.1", "0..1..4.0.1..7..", ((0, .55, 0), (.75, .5, 1), (2.25, .85, 3)),
        "grit", "brass", "hollow", "X.xx..x.X..X..x.", "....X.......X.xx", "x.X.x.X.x.X.xXXX", "anvil", 1.04),
    "boss_apex": Score(162, 34, (0, 2, 3, 5, 7, 8, 11), (0, 5, 3, 4, 0, 3, 4, 4),
        "0.040.470.040467", "0247402602476420", ((0, .7, 7), (1, .42, 6), (1.5, .42, 4), (2, 1.6, 9)),
        "chug", "brass", "strings", "X..X..x.X.X..xx.", "....X..x....X.xx", "X.x.X.xxX.x.XXXX", "tom", 1.06),
}


def tone(voice, phase, t):
    if voice == "sub":
        return sin(phase) + .17 * sin(phase * 2)
    if voice in ("grit", "chug"):
        return tanh(1.4 * sin(phase) + .62 * sin(phase * 2) + .43 * sin(phase * 3)
                    + .28 * exp(-t * 35) * sin(phase * 7))
    if voice == "glass":
        return .75 * sin(phase + 2.5 * exp(-t * 8) * sin(phase * 2.72)) + .2 * sin(phase * 3.98)
    if voice == "tine":
        return sin(phase + 1.4 * exp(-t * 11) * sin(2 * phase)) + .12 * sin(phase * 4)
    if voice == "pluck":
        return .83 * sin(phase) + .27 * exp(-t * 9) * (sin(phase * 3) + .4 * sin(phase * 5))
    if voice == "brass":
        return tanh(1.4 * (sin(phase) + .5 * sin(phase * 2) + .38 * sin(phase * 3)
                           + .19 * sin(phase * 4.006)))
    if voice == "strings":
        return (.47 * sin(phase) + .32 * sin(phase * 1.004) + .21 * sin(phase * 2.003)
                + .14 * sin(phase * 3.006) + .09 * sin(phase * 4))
    if voice == "reed":
        return .74 * sin(phase) + .34 * sin(phase * 3) + .20 * sin(phase * 5)
    if voice == "neon":
        return .67 * sin(phase) + .33 * sin(phase * 2.01) + .22 * sin(phase * 3)
    if voice == "hollow":
        return .72 * sin(phase) + .24 * sin(phase * 2.99) + .15 * sin(phase * 4)
    return .71 * sin(phase) + .28 * sin(phase * 1.006) + .10 * sin(phase * 2)


@lru_cache(maxsize=192)
def note(voice, midi, length, sustained=False):
    count = max(1, round(length * RATE))
    omega = tau * hz(midi)
    attack = min(length * .23, .14 if sustained else .007)
    release = min(length * .36, .21 if sustained else .05)
    samples = array("f")
    for i in range(count):
        t = i / RATE
        envelope = min(1, t / attack) * min(1, (length - t) / release)
        decay = .84 if sustained else exp(-t / length * 1.8)
        samples.append(tone(voice, omega * t, t) * envelope * decay)
    return samples


@lru_cache(maxsize=120)
def strike(voice, variant):
    duration = {"kick": .23, "snare": .19, "hat": .065, "open_hat": .15, "tom": .27,
                "anvil": .31, "rim": .10, "glass": .32, "chime": .37}[voice]
    rng = Random(512 + 19 * variant)
    samples = array("f")
    previous = 0.
    for i in range(round(duration * RATE)):
        t = i / RATE
        n = rng.uniform(-1, 1)
        high = (n - previous) * .66
        previous = n
        if voice == "kick":
            value = sin(tau * (47 * t + 3.7 * (1 - exp(-45 * t)))) * exp(-19 * t) + high * exp(-240 * t) * .4
        elif voice == "snare":
            value = (.66 * high + .24 * n) * exp(-24 * t) + .47 * sin(tau * (176 * t + .9 * (1 - exp(-35 * t)))) * exp(-30 * t)
        elif voice in ("hat", "open_hat"):
            value = (.78 * high + .16 * sin(tau * 4021 * t) * sin(tau * 5197 * t)) * exp(-t * (65 if voice == "hat" else 23))
        elif voice == "tom":
            value = sin(tau * (76 * t + 3 * (1 - exp(-34 * t)))) * exp(-14 * t)
        else:
            f = {"rim": 790, "anvil": 424, "glass": 1100, "chime": 1640}[voice]
            p = tau * f * (1 + .015 * variant) * t
            value = (.59 * sin(p) + .31 * sin(p * 2.61) + .18 * sin(p * 4.15)) * exp(-4 * t / duration)
            value += high * exp(-135 * t) * .26
        samples.append(value * min(1, i / 10) * min(1, (duration - t) * 180))
    return samples


def music(name, score):
    beat = 60 / score.bpm
    bars = 16
    length = round(4 * bars * beat * RATE)
    left, right = [0.] * length, [0.] * length

    def mix(at_beat, samples, level, pan=0.):
        first = round(at_beat * beat * RATE) % length
        gain_l, gain_r = level * sqrt(1 - pan), level * sqrt(1 + pan)
        for i, sample in enumerate(samples, first):
            # Let reverb, notes and release tails ring into the next cycle.
            pos = i if i < length else i - length
            left[pos] += sample * gain_l
            right[pos] += sample * gain_r

    def pitch(degree, octave):
        register, step = divmod(degree, len(score.scale))
        return score.tonic + 12 * (octave + register) + score.scale[step]

    for bar in range(bars):
        base = 4 * bar
        chord = score.chords[bar % 8]
        answer = bar >= 8
        for voice, degree in enumerate((0, 2, 4)):
            pad = note(score.pad_voice, pitch(chord + degree, 1), beat * 4.3, True)
            mix(base + .05 * voice, pad, .049, (-.75, .37, .68)[voice])
        for tick in range(16):
            at = base + tick / 4
            bass = score.bass[tick]
            if bass.isdigit():
                duration = beat * (.20 if score.bass_voice == "chug" else .61)
                if score.bass_voice == "sub":
                    duration = beat * 1.52
                sample = note(score.bass_voice, pitch(chord + int(bass), 0), duration)
                mix(at, sample, (.20 if tick % 4 == 0 else .14) * score.level)
            arp = score.arp[tick]
            if arp.isdigit():
                arp_voice = score.lead_voice if score.lead_voice in ("glass", "tine", "neon") else "pluck"
                degree = chord + int(arp) + (7 if answer and bar % 4 == 3 and tick >= 12 else 0)
                sample = note(arp_voice, pitch(degree, 2), beat * (.73 if arp_voice == "glass" else .42))
                side = -.58 if (tick // 2 + bar) % 2 else .58
                mix(at, sample, .073, side)
                mix(at + .75, sample, .026, -side)
            for voice, pattern, level, pan in (("kick", score.kick, .46, 0),
                                               ("snare", score.snare, .30, -.12),
                                               ("hat", score.hats, .13, .47)):
                hit = pattern[tick]
                if hit != ".":
                    instrument = "open_hat" if voice == "hat" and hit == "X" else voice
                    mix(at, strike(instrument, (bar + tick) % 3),
                        level * score.level * (1 if hit == "X" else .67), pan)
        # The answer arrives in a higher register or a different chord tone.
        if bar % 2 or answer:
            for onset, duration, degree in score.motif:
                melody = note(score.lead_voice, pitch(chord + degree + (2 if answer and bar % 4 == 2 else 0), 2),
                              beat * duration, score.lead_voice in ("strings", "brass"))
                mix(base + onset, melody, .105, -.21)
                mix(base + onset + .75, melody, .034, .72)
        mix(base + (1.75 if bar % 2 else 2.5), strike(score.accent, bar % 4), .19 * score.level, -.47)
        if bar % 4 == 3:
            for fill, level in ((3.25, .09), (3.5, .13), (3.75, .18)):
                mix(base + fill, strike(score.accent, int(fill * 4) % 3), level * score.level, .31)
    # Maintain consistent headroom for combat Foley without lifting the quiet bay.
    peak = max(max(map(abs, left)), max(map(abs, right)))
    gain = (.52 if name == "hangar" else .70) / max(.60, peak)
    wav(name, 2, (s * gain for pair in zip(left, right) for s in pair), loop=True)
    note.cache_clear()


def foley(name, strokes, seed):
    """Mix independently timed resonances, swept oscillators and band-shaped noise.

    Each stroke specifies (start, duration, material, start Hz, end Hz, level).
    """
    length = round(RATE * max(at + duration for at, duration, *_ in strokes))
    result = [0.] * length
    rng = Random(seed)
    for at, duration, material, f0, f1, level in strokes:
        first = round(RATE * at)
        phase = low = prev = 0.
        for i in range(min(round(duration * RATE), length - first)):
            t = i / RATE
            p = t / duration
            phase += tau * (f0 * (f1 / f0) ** p) / RATE
            noise = rng.uniform(-1, 1)
            low += .14 * (noise - low)
            if material == "ring":
                value = sin(phase) + .41 * sin(phase * 2.62) + .19 * sin(phase * 4.11)
            elif material == "glass":
                value = sin(phase + 2.4 * exp(-5 * p) * sin(phase * 2.7))
            elif material == "hiss":
                value = (noise - prev) * .54 + .25 * sin(phase + low * 5)
            elif material == "blast":
                value = low * 3.4 + noise * exp(-12 * p) * .6
            elif material == "buzz":
                value = tanh(2.4 * sin(phase + .8 * sin(phase * 3))) * (.63 + .37 * sin(tau * t * 78))
            elif material == "chime":
                value = sin(phase + .85 * exp(-6 * p) * sin(phase * 2))
            else:
                value = sin(phase) + .25 * sin(phase * 2)
            prev = noise
            swell = material in ("hiss", "buzz")
            attack = min(1, t / (.025 if swell else .0015))
            envelope = attack * (1 - p) ** (1.3 if swell else 2.4)
            result[first + i] += level * envelope * value
    peak = max(map(abs, result))
    wav(name, 1, (v * (.84 / peak) for v in result))


FOLEY = {
    "parry": [(0,.13,"blast",200,70,.32), (0,.29,"ring",722,710,.65),
              (.052,.26,"chime",1046,1046,.39), (.125,.32,"chime",1568,1568,.33)],
    "rail": [(0,.065,"hiss",3800,710,.95), (0,.24,"sine",129,41,.89),
             (.008,.18,"buzz",632,92,.33), (.037,.24,"ring",411,280,.22)],
    "missile": [(0,.07,"blast",290,95,.8), (.012,.21,"hiss",610,1630,.78),
                (.045,.24,"sine",290,89,.28), (.11,.19,"hiss",1420,360,.53)],
    "cryo": [(0,.12,"hiss",5100,1720,.44), (0,.29,"glass",1460,740,.64),
             (.036,.27,"ring",1220,1050,.37), (.086,.23,"glass",2030,1510,.31)],
    "arc": [(0,.055,"hiss",2110,690,.77), (.003,.19,"buzz",276,92,.78),
            (.042,.08,"blast",520,150,.49), (.114,.13,"buzz",820,330,.41)],
    "warp": [(0,.26,"chime",220,920,.56), (.036,.32,"glass",1240,302,.35),
             (.13,.28,"sine",590,1180,.34), (.2,.26,"chime",1480,1830,.22)],
    "jumppad": [(0,.13,"blast",120,42,.73), (.018,.33,"buzz",80,465,.42),
                (.054,.35,"hiss",300,1840,.58), (.09,.27,"sine",174,660,.29)],
    "laser": [(0,.10,"glass",1634,933,.36), (.016,.40,"buzz",226,182,.54),
              (.022,.34,"hiss",3040,1200,.27), (.04,.40,"sine",662,553,.29)],
    "core_break": [(0,.19,"ring",445,120,.49), (.018,.72,"blast",160,38,.92),
                   (.028,.62,"sine",121,35,.77), (.095,.40,"glass",1100,345,.27),
                   (.19,.39,"ring",690,245,.21)],
    "smuggle": [(0,.06,"blast",400,110,.22), (.012,.21,"chime",659,659,.55),
                (.13,.22,"chime",880,880,.60), (.245,.35,"chime",1318,1318,.54),
                (.25,.27,"sine",660,660,.20)],
}


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    for i, (label, spec) in enumerate(SOUNDS.items()):
        sound(label, *spec, i + 148)
    bell("success", [60, 67, 72, 76])
    bell("failure", [63, 58, 48])
    for i, (label, strokes) in enumerate(FOLEY.items()):
        foley(label, strokes, 813 + i)
    for label, score in TRACKS.items():
        music(label, score)
