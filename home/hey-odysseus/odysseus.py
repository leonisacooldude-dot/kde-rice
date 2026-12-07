#!/usr/bin/env python3
"""Hey Odysseus: say "hey Odysseus, <command>" and it runs the matching line in commands.toml.

Everything stays on this PC. A small voice detector (Silero) watches the mic; only when someone
is talking does Whisper turn that bit of speech into text. Anything that doesn't start with
"hey Odysseus" is thrown away straight away (never written anywhere).

  odysseus.py                    listen on the default mic (what the systemd service runs)
  odysseus.py --file a.wav ...   feed wav files through the same path instead (testing)
  odysseus.py --dry-run          show what would run, run nothing
  odysseus.py --say "next wallpaper"   skip the audio, just match a command

Muting: the file ~/.local/state/hey-odysseus/muted. While it exists the mic is closed.
"""
import argparse
import os
import re
import shlex
import subprocess
import sys
import time
import tomllib
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
COMMANDS = HERE / "commands.toml"
SOUNDS = HERE / "sounds"
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "hey-odysseus"
MUTED = STATE / "muted"

RATE = 16000
FRAME = 512                      # 32 ms, what Silero wants at 16 kHz
SPEECH_ON = 0.5                  # voice detector probability to start a phrase
SPEECH_OFF = 0.35
END_SILENCE = 0.7                # seconds of quiet that end a phrase
MAX_PHRASE = 12.0                # seconds
PREROLL = 0.3                    # seconds kept from before the voice detector fired
FOLLOW_UP = 6.0                  # after a bare "hey Odysseus", how long to wait for the command

WAKE = "odysseus"
FILLERS = {"hey", "hi", "hello", "ok", "okay", "yo", "oi", "so", "um", "uh"}
POLITE = re.compile(r"^(?:(?:please|can you|could you|would you|will you|go and|and|just|now)\s+)+")
POLITE_END = re.compile(r"(?:\s+(?:please|thanks|thank you|now))+$")


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


# ── text ───────────────────────────────────────────────────────────────────────
WORD_NUMBERS = {"zero": 0, "ten": 10, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50,
                "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90, "hundred": 100}


def normalise(text):
    t = text.lower().replace("%", " percent").replace("&", " and ")
    t = re.sub(r"[^\w\s']", " ", t).replace("'", "")
    t = re.sub(r"\bg\s*p\s*u\b", "gpu", t)
    t = re.sub(r"\b(?:lines|lites|lice|likes|lightes|lights s)\b", "lights", t)   # how Whisper mishears "lights"
    t = re.sub(r"\b(?:line|lite)\b", "light", t)
    t = re.sub(r"\b(?:t\s+v|tee\s+vee|television|telly|tele)\b", "tv", t)    # "T.V." -> "t v" after the line above
    t = " ".join(str(WORD_NUMBERS.get(w, w)) for w in t.split())
    return t.strip()


def split_wake(text):
    """'Hey Odysseus, next wallpaper.' -> 'next wallpaper' ('' if only the wake word);
    None if it doesn't start with the wake word."""
    from rapidfuzz import fuzz
    words = normalise(text).split()
    for i, w in enumerate(words[:4]):
        if not all(x in FILLERS for x in words[:i]):
            break
        # One word ("odysseus", "odyseus") or two that Whisper split ("odyssey us"): take the closer.
        score, j = max((fuzz.ratio(w, WAKE), i + 1), (fuzz.ratio(w + "".join(words[i + 1:i + 2]), WAKE), i + 2))
        if score >= 75:
            return " ".join(words[j:])
    return None


# ── commands ───────────────────────────────────────────────────────────────────
class Command:
    def __init__(self, entry):
        self.say = [normalise(s) if "{" not in s else s.lower() for s in entry["say"]]
        self.run = entry.get("run", "")
        self.action = entry.get("action", "")       # built in: mute, cancel
        self.never = {normalise(x) for x in entry.get("never", [])}   # slot values that mean something else
        self.slots = []                             # (regex, pattern) for "{...}" phrases
        for s in self.say:
            if "{" in s:
                self.slots.append((self._regex(s), s))
        self.plain = [s for s in self.say if "{" not in s]

    @staticmethod
    def _regex(pattern):
        out = []
        for part in re.split(r"(\{[^}]+\})", pattern):
            if not part.startswith("{"):
                out.append(r"\s+".join(map(re.escape, normalise(part).split())))
                continue
            name, _, choices = part[1:-1].partition(":")
            if choices:
                out.append(f"(?P<{name}>{'|'.join(map(re.escape, choices.split('|')))})")
            elif name == "n":
                out.append(r"(?P<n>\d{1,3})")
            else:
                out.append(f"(?P<{name}>.+?)")
        return re.compile(r"^" + r"\s*".join(p for p in out if p) + r"(?:\s+percent)?$")


def load_commands():
    with open(COMMANDS, "rb") as f:
        return [Command(e) for e in tomllib.load(f)["command"]]


def match(commands, said):
    """Best command for what was said -> (command, slot values) or (None, {}).
    1. a plain phrase said (almost) exactly   2. a phrase with {slots}   3. all the words of a plain
    phrase somewhere in what was said ("turn the volume up a bit" still finds "volume up")."""
    from rapidfuzz import fuzz
    said = POLITE_END.sub("", POLITE.sub("", normalise(said)))
    if not said:
        return None, {}
    exact = max(((fuzz.ratio(said, p), c) for c in commands for p in c.plain), key=lambda x: x[0], default=(0, None))
    if exact[0] >= 100:
        return exact[1], {}
    slot = None
    for c in commands:
        for rx, pat in c.slots:
            m = rx.match(said)
            if m and not any(v.strip() in c.never for v in m.groupdict().values()):
                slot = slot or (c, m.groupdict(), pat)
    # A phrase whose slots only take listed words or a number ("turn the lights {c:red|purple}")
    # beats a near miss of a plain phrase ("turn the lights up"); free text ("play {query}") doesn't.
    if slot and not re.search(r"\{(?!n\})[^}:]+\}", slot[2]):
        return slot[0], slot[1]
    if exact[0] >= 90:
        return exact[1], {}
    if slot:
        return slot[0], slot[1]
    # Loose: every word of a phrase is in what was said (allowing small mishearings).
    # The phrase with the most words wins, so "turn off do not disturb" beats "do not disturb".
    words = said.split()
    best = (0, None)
    for c in commands:
        for p in c.plain:
            pw = p.split()
            if len(pw) > best[0] and all(any(fuzz.ratio(w, s) >= 80 for s in words) for w in pw):
                best = (len(pw), c)
    return best[1], {}


def fill(run, slots):
    out = run
    for k, v in slots.items():
        out = out.replace("{" + k + "}", shlex.quote(v.strip()))
    return out


# ── bar + sounds ───────────────────────────────────────────────────────────────
class Bar:
    def __init__(self, enabled, qs_path=None):
        self.enabled = enabled
        self.base = ["qs", "ipc"] + (["-p", qs_path] if qs_path else []) + ["call", "voice"]

    def show(self, state, text=""):
        if self.enabled:
            subprocess.Popen(self.base + ["status", state, text], stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL)

    def muted(self, on):
        if self.enabled:
            subprocess.Popen(self.base + ["setMuted", "true" if on else "false"],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def make_sounds():
    """Three soft tones, made once: wake (rising), ok, no (low)."""
    SOUNDS.mkdir(exist_ok=True)

    def tone(notes, path):
        if path.exists():
            return
        rate, parts = 44100, []
        for freq, dur in notes:
            t = np.arange(int(rate * dur)) / rate
            env = np.minimum(1, t / 0.01) * np.exp(-t * 7)
            parts.append((np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(4 * np.pi * freq * t)) * env)
        a = (np.concatenate(parts) * 0.22 * 32767).astype(np.int16)
        with wave.open(str(path), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(a.tobytes())

    tone([(880, 0.09), (1320, 0.22)], SOUNDS / "wake.wav")
    tone([(1175, 0.2)], SOUNDS / "ok.wav")
    tone([(330, 0.12), (262, 0.2)], SOUNDS / "no.wav")


def chime(name, enabled):
    if enabled:
        subprocess.Popen(["paplay", str(SOUNDS / f"{name}.wav")],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


# ── speech ─────────────────────────────────────────────────────────────────────
class Vad:
    """Silero voice detector (the copy bundled with faster-whisper), one 32 ms frame at a time."""

    def __init__(self):
        import onnxruntime
        import faster_whisper
        path = Path(faster_whisper.__file__).parent / "assets" / "silero_vad_v6.onnx"
        o = onnxruntime.SessionOptions()
        o.inter_op_num_threads = o.intra_op_num_threads = 1
        o.log_severity_level = 4
        self.s = onnxruntime.InferenceSession(str(path), providers=["CPUExecutionProvider"], sess_options=o)
        self.reset()

    def reset(self):
        self.h = np.zeros((1, 1, 128), np.float32)
        self.c = np.zeros((1, 1, 128), np.float32)
        self.ctx = np.zeros(64, np.float32)

    def __call__(self, frame):
        x = np.concatenate([self.ctx, frame])[None, :]
        self.ctx = frame[-64:]
        out, self.h, self.c = self.s.run(None, {"input": x, "h": self.h, "c": self.c})
        return float(out.ravel()[0])


class Ears:
    def __init__(self, commands, model):
        from faster_whisper import WhisperModel
        try:      # offline once downloaded (first run fetches it, ~150 MB for base.en)
            self.whisper = WhisperModel(model, device="cpu", compute_type="int8", cpu_threads=4, local_files_only=True)
        except Exception:
            self.whisper = WhisperModel(model, device="cpu", compute_type="int8", cpu_threads=4)
        # Hints so short commands and the wake word come out spelt right.
        # The first two phrases of each command (Whisper only reads ~200 words of hints).
        hints = []
        for c in commands:
            for p in (c.plain[:2] + [re.sub(r"\{(\w+)(:[^}]*)?\}", lambda m: (m[2] or ":").split("|")[0][1:] or "something", s)
                                     for s in c.say if "{" in s][:1]):
                if p and p not in hints:
                    hints.append(p)
        # Your Spotify playlist names (saved by spotify-play), so "play road trip" is heard right.
        try:
            import json
            names = [p["name"] for p in json.loads((STATE / "playlists.json").read_text())["items"]][:15]
        except (OSError, ValueError, KeyError):
            names = []
        self.prompt = ("Hey Odysseus, shuffle wallpaper. Hey Odysseus, lights to 50 percent. Hey Odysseus, "
                       "turn the lights red. Hey Odysseus, lights 70. Hey Odysseus, " + ", ".join(hints) + "."
                       + (" Playlists: " + ", ".join(names) + "." if names else ""))

    def hear(self, audio):
        segs, _ = self.whisper.transcribe(audio, language="en", beam_size=3, initial_prompt=self.prompt,
                                          condition_on_previous_text=False, vad_filter=False,
                                          without_timestamps=True)
        return " ".join(s.text for s in segs).strip()


def phrases(chunks, vad, is_muted=lambda: False):
    """Cut a stream of 512-sample float frames into spoken phrases."""
    pre = int(PREROLL * RATE / FRAME)
    end = int(END_SILENCE * RATE / FRAME)
    longest = int(MAX_PHRASE * RATE / FRAME)
    ring, cur, quiet = [], None, 0
    for f in chunks:
        if f is None:                       # muted / gap: drop anything half heard
            ring, cur, quiet = [], None, 0
            vad.reset()
            continue
        p = vad(f)
        if cur is None:
            ring = (ring + [f])[-pre:]
            if p >= SPEECH_ON:
                cur, quiet = list(ring), 0
            continue
        cur.append(f)
        quiet = quiet + 1 if p < SPEECH_OFF else 0
        if quiet >= end or len(cur) >= longest:
            if len(cur) - quiet > int(0.25 * RATE / FRAME):
                yield np.concatenate(cur)
            ring, cur, quiet = [], None, 0


def mic_frames(on_mute):
    """Frames from the default mic. While muted the recorder is stopped, so the mic is really off."""
    proc = None
    was_muted = None
    try:
        while True:
            muted = MUTED.exists()
            if muted != was_muted:
                on_mute(muted)
                was_muted = muted
            if muted:
                if proc:
                    proc.terminate(); proc.wait(); proc = None
                    yield None
                time.sleep(0.5)
                continue
            if proc is None:
                proc = subprocess.Popen(["parec", "--raw", "--format=s16le", f"--rate={RATE}", "--channels=1",
                                         "--latency-msec=40", "--client-name=Hey Odysseus",
                                         "--stream-name=wake word"], stdout=subprocess.PIPE)
            data = proc.stdout.read(FRAME * 2)
            if len(data) < FRAME * 2:
                log("mic stream ended, restarting in 2 s")
                proc.kill(); proc = None
                yield None
                time.sleep(2)
                continue
            yield np.frombuffer(data, np.int16).astype(np.float32) / 32768
    finally:
        if proc:
            proc.kill()


def file_frames(paths):
    for p in paths:
        with wave.open(p) as w:
            assert w.getframerate() == RATE and w.getnchannels() == 1 and w.getsampwidth() == 2, p
            a = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768
        a = np.concatenate([a, np.zeros(RATE, np.float32)])      # trailing quiet ends the phrase
        a = a[: len(a) // FRAME * FRAME]
        yield from a.reshape(-1, FRAME)


# ── doing things ───────────────────────────────────────────────────────────────
class Brain:
    def __init__(self, commands, bar, dry, sounds):
        self.commands, self.bar, self.dry, self.sounds = commands, bar, dry, sounds
        self.waiting_until = 0.0            # follow-up window after a bare "hey Odysseus"

    def heard(self, text, now=None):
        now = now if now is not None else time.monotonic()
        rest = split_wake(text)
        if rest is None:
            if now < self.waiting_until:    # the command after a bare "hey Odysseus"
                rest = normalise(text)
            else:
                return None                 # not for us: forget it
        if rest == "":
            self.waiting_until = now + FOLLOW_UP
            log("wake word, listening for the command")
            self.bar.show("listening")
            chime("wake", self.sounds)
            return "listening"
        self.waiting_until = 0.0
        return self.do(rest)

    def do(self, said):
        cmd, slots = match(self.commands, said)
        if cmd is None:
            log(f"no command for: {said!r}")
            self.bar.show("fail", said)
            chime("no", self.sounds)
            return "nomatch"
        if cmd.action == "cancel":
            log("cancelled")
            self.bar.show("idle")
            return "cancel"
        if cmd.action == "mute":
            log("muting (stop listening)")
            self.bar.show("ok", "stopped listening")
            chime("ok", self.sounds)
            if not self.dry:
                STATE.mkdir(parents=True, exist_ok=True)
                MUTED.touch()
            return "mute"
        run = fill(cmd.run, slots)
        log(f"{said!r} -> {run}" + ("   (dry run)" if self.dry else ""))
        self.bar.show("ok", said)
        chime("ok", self.sounds)
        if not self.dry:
            time.sleep(0.15 if "spectacle" not in run else 0.9)   # let the pill fade before a screenshot
            subprocess.Popen(["bash", "-c", run], cwd=HERE, start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return run


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--file", nargs="+", help="wav files (16 kHz mono) instead of the mic")
    ap.add_argument("--say", help="match this text as a command and stop")
    ap.add_argument("--dry-run", action="store_true", help="don't run commands")
    ap.add_argument("--model", default="base.en", help="Whisper model (base.en; small.en is more accurate)")
    ap.add_argument("--no-bar", action="store_true", help="don't talk to the Quickshell bar")
    ap.add_argument("--qs-path", help="Quickshell config path for the bar (testing)")
    ap.add_argument("--quiet", action="store_true", help="no chimes")
    ap.add_argument("--debug", action="store_true", help="print everything heard (stays in the terminal only)")
    a = ap.parse_args()

    commands = load_commands()
    bar = Bar(not a.no_bar, a.qs_path)
    make_sounds()
    brain = Brain(commands, bar, a.dry_run, not a.quiet)

    if a.say:
        brain.do(a.say)
        return

    vad = Vad()
    ears = Ears(commands, a.model)
    log(f"ready ({a.model}), say \"hey Odysseus\"")

    def on_mute(m):
        log("muted, mic closed" if m else "listening")
        bar.muted(m)

    frames = file_frames(a.file) if a.file else mic_frames(on_mute)
    for audio in phrases(frames, vad):
        t = time.monotonic()
        text = ears.hear(audio)
        took = time.monotonic() - t
        if a.debug:
            log(f"heard {text!r} ({len(audio) / RATE:.1f} s of speech, {took:.2f} s to transcribe)")
        brain.heard(text)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
