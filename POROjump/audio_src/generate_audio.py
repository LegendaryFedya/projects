"""Generates PORO JUMP music and SFX as 16-bit mono WAVs.

Run from the project folder: python audio_src/generate_audio.py
"""

from pathlib import Path
import wave

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
RNG = np.random.default_rng(11)


def midi_hz(note: float) -> float:
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def envelope(n: int, attack: float, release: float, decay: float) -> np.ndarray:
    t = np.arange(n, dtype=float) / SR
    env = np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-decay * t)
    r = min(n, int(release * SR))
    if r > 1:
        env[-r:] *= np.linspace(1.0, 0.0, r)
    return env


def osc(freq: np.ndarray | float, dur: float, shape: str, vibrato: float = 0.0) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n, dtype=float) / SR
    phase = 2.0 * np.pi * np.asarray(freq) * t
    if vibrato:
        phase = phase + vibrato * np.sin(2.0 * np.pi * 5.0 * t)
    s = np.sin(phase)
    if shape == "triangle":
        s = 2.0 / np.pi * np.arcsin(np.clip(s, -1.0, 1.0))
    elif shape == "square":
        s = np.sign(s)
    return s


def note_sig(note: float, dur: float, shape: str = "triangle", amp: float = 0.2,
             decay: float = 3.0, attack: float = 0.005, release: float = 0.12,
             detune: float = 0.0, vibrato: float = 0.0) -> np.ndarray:
    sig = osc(midi_hz(note) * (1.0 + detune), dur, shape, vibrato)
    return sig * envelope(len(sig), attack, release, decay) * amp


def freq_sig(freq: float, dur: float, shape: str = "sine", amp: float = 0.3,
             decay: float = 6.0, attack: float = 0.004, release: float = 0.08,
             vibrato: float = 0.0) -> np.ndarray:
    sig = osc(freq, dur, shape, vibrato)
    return sig * envelope(len(sig), attack, release, decay) * amp


def sweep(f0: float, f1: float, dur: float, shape: str = "sine", amp: float = 0.3,
          decay: float = 2.0, attack: float = 0.004, release: float = 0.06) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n, dtype=float) / SR
    freq = f0 * (f1 / f0) ** (t / max(dur, 1e-4))
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    s = np.sin(phase)
    if shape == "square":
        s = np.sign(s)
    elif shape == "triangle":
        s = 2.0 / np.pi * np.arcsin(np.clip(s, -1.0, 1.0))
    return s * envelope(n, attack, release, decay) * amp


def add(buf: np.ndarray, start_sec: float, sig: np.ndarray) -> None:
    i = int(start_sec * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[:j - i]


def kick(amp: float = 0.2) -> np.ndarray:
    n = int(0.12 * SR)
    t = np.arange(n, dtype=float) / SR
    freq = 110.0 * np.exp(-t * 30.0) + 45.0
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    return np.sin(phase) * np.exp(-t * 20.0) * amp


def hat(amp: float = 0.03) -> np.ndarray:
    n = int(0.04 * SR)
    t = np.arange(n, dtype=float) / SR
    return RNG.uniform(-1.0, 1.0, n) * np.exp(-t * 90.0) * amp


def menu_music() -> np.ndarray:
    bpm = 84.0
    beat = 60.0 / bpm
    beats = 32
    buf = np.zeros(int(beats * beat * SR))
    progression = [
        ([57, 60, 64], 45),
        ([53, 57, 60], 41),
        ([60, 64, 67], 48),
        ([55, 59, 62], 43),
    ] * 2

    for bar, (chord, root) in enumerate(progression):
        start = bar * 4 * beat
        for note in chord:
            add(buf, start, note_sig(note, 4 * beat, "sine", 0.055, 0.6, 0.25, 0.6, 0.003))
        add(buf, start, note_sig(root, 3.8 * beat, "sine", 0.16, 1.2, 0.02, 0.4))
        pattern = [0, 1, 2, 1, 0, 2, 1, 2]
        for i, idx in enumerate(pattern):
            add(buf, start + i * 0.5 * beat,
                note_sig(chord[idx] + 12, 0.45 * beat, "triangle", 0.05, 6.0, 0.005, 0.1))

    melody = [
        (0, 2, 76), (2, 2, 72),
        (4, 2, 69), (6, 2, 72),
        (8, 2, 79), (10, 2, 76),
        (12, 4, 74),
        (16, 2, 72), (18, 2, 76),
        (20, 2, 77), (22, 2, 72),
        (24, 2, 76), (26, 2, 79),
        (28, 4, 71),
    ]
    for start_b, dur_b, note in melody:
        add(buf, start_b * beat,
            note_sig(note, dur_b * beat, "triangle", 0.18, 2.0, 0.01, 0.25, 0.0, 0.02))
    return buf


def game_music() -> np.ndarray:
    bpm = 132.0
    beat = 60.0 / bpm
    beats = 32
    buf = np.zeros(int(beats * beat * SR))
    progression = [
        ([60, 64, 67], 48),
        ([55, 59, 62], 43),
        ([57, 60, 64], 45),
        ([53, 57, 60], 41),
    ] * 2

    for bar, (chord, root) in enumerate(progression):
        start = bar * 4 * beat
        for note in chord:
            add(buf, start, note_sig(note, 4 * beat, "sine", 0.028, 1.5, 0.05, 0.2, 0.002))
        for i in range(8):
            note = root if i % 4 in (0, 1) else root + 7
            add(buf, start + i * 0.5 * beat,
                note_sig(note, 0.4 * beat, "sine", 0.17, 5.0, 0.005, 0.06))
        for i in range(8):
            idx = [0, 1, 2, 1][i % 4]
            add(buf, start + i * 0.5 * beat,
                note_sig(chord[idx] + 12, 0.4 * beat, "triangle", 0.035, 7.0, 0.004, 0.08))

    melody = [
        (0, .5, 72), (.5, .5, 76), (1, .5, 79), (1.5, .5, 76),
        (2, .5, 72), (2.5, .5, 74), (3, .5, 76), (3.5, .5, 74),
        (4, .5, 71), (4.5, .5, 74), (5, .5, 79), (5.5, .5, 74),
        (6, .5, 71), (6.5, .5, 67), (7, .5, 71), (7.5, .5, 74),
        (8, .5, 72), (8.5, .5, 76), (9, .5, 81), (9.5, .5, 76),
        (10, .5, 72), (10.5, .5, 69), (11, .5, 72), (11.5, .5, 76),
        (12, .5, 69), (12.5, .5, 72), (13, .5, 77), (13.5, .5, 72),
        (14, .5, 69), (14.5, .5, 65), (15, .5, 69), (15.5, .5, 72),
    ] * 2

    for start_b, dur_b, note in melody:
        add(buf, start_b * beat,
            note_sig(note, dur_b * beat, "triangle", 0.12, 4.0, 0.006, 0.08, 0.0, 0.015))
    for i in range(beats):
        add(buf, i * beat, kick())
    for i in range(beats * 2):
        add(buf, (i + 0.5) * 0.5 * beat, hat())
    return buf


def click() -> np.ndarray:
    n = int(0.05 * SR)
    t = np.arange(n, dtype=float) / SR
    tone = np.sign(np.sin(2 * np.pi * 1500 * t)) * np.exp(-t * 90)
    noise = RNG.uniform(-1, 1, n) * np.exp(-t * 120) * 0.4
    return (tone + noise) * 0.22


def jump() -> np.ndarray:
    return sweep(320, 820, 0.18, "triangle", 0.5, 5.0)


def rocket() -> np.ndarray:
    n = int(0.55 * SR)
    t = np.arange(n, dtype=float) / SR
    noise = RNG.uniform(-1, 1, n) * np.exp(-t * 4.0) * 0.5
    whistle = sweep(300, 1400, 0.55, "sine", 0.35, 1.5)[:n]
    return noise + whistle


def coin() -> np.ndarray:
    a = freq_sig(1318.5, 0.07, "square", 0.22, 20.0)
    b = freq_sig(1975.5, 0.16, "square", 0.22, 10.0)
    out = np.zeros(int(0.24 * SR))
    add(out, 0.0, a)
    add(out, 0.07, b)
    return out


def powerup() -> np.ndarray:
    out = np.zeros(int(0.38 * SR))
    for i, note in enumerate([523, 659, 784, 1047]):
        add(out, i * 0.07, note_sig(note, 0.13, "triangle", 0.3, 8.0, 0.004, 0.05))
    return out


def stomp() -> np.ndarray:
    body = sweep(240, 80, 0.16, "square", 0.3, 9.0)
    n = int(0.1 * SR)
    t = np.arange(n, dtype=float) / SR
    noise = RNG.uniform(-1, 1, n) * np.exp(-t * 50) * 0.25
    out = np.zeros(int(0.2 * SR))
    add(out, 0.0, body)
    add(out, 0.0, noise)
    return out


def death() -> np.ndarray:
    out = np.zeros(int(0.65 * SR))
    swoop = sweep(900, 160, 0.6, "triangle", 0.4, 1.0)
    n = len(swoop)
    t = np.arange(n, dtype=float) / SR
    wobble = 1.0 + 0.06 * np.sin(2 * np.pi * 9.0 * t)
    out[:n] += swoop * wobble
    return out


def gameover() -> np.ndarray:
    out = np.zeros(int(1.3 * SR))
    for i, (note, dur) in enumerate([(69, 0.3), (65, 0.3), (62, 0.6)]):
        add(out, i * 0.3, note_sig(note, dur, "triangle", 0.28, 1.5, 0.01, 0.2))
        add(out, i * 0.3, note_sig(note - 12, dur, "sine", 0.12, 1.5, 0.01, 0.2))
    return out


def write_wav(path: Path, buf: np.ndarray, peak: float) -> None:
    top = float(np.max(np.abs(buf)))
    if top > 0:
        buf = buf / top * peak
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes((np.clip(buf, -1, 1) * 32767).astype("<i2").tobytes())


def main() -> None:
    write_wav(OUT / "music" / "menu.wav", menu_music(), 0.75)
    write_wav(OUT / "music" / "game.wav", game_music(), 0.75)
    for name, sig in {
        "click": click(),
        "jump": jump(),
        "rocket": rocket(),
        "coin": coin(),
        "powerup": powerup(),
        "stomp": stomp(),
        "death": death(),
        "gameover": gameover(),
    }.items():
        write_wav(OUT / "sfx" / f"{name}.wav", sig, 0.8)
    print("Audio written to", OUT)


if __name__ == "__main__":
    main()
