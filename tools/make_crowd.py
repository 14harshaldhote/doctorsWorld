#!/usr/bin/env python3
"""The crowd in the corridor (DoorCrowd): real voices, all at once.

    python3 tools/make_crowd.py

Takes recordings the game already has (the made-up patients' answers, in
their own voices), lays about a dozen people over each other and shuts a
door on them: what is left is a corridor full of upset people, with nobody's
words to be made out. Ten seconds that run round without a join, written to
assets/voices/crowd.ogg. No sound here is made by a computer.

Needs numpy, scipy, soundfile and ffmpeg.
"""

import json
import os
import random
import subprocess

import numpy
import soundfile
from scipy.signal import butter, sosfilt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICES = os.path.join(ROOT, "assets", "voices")
OUT = os.path.join(VOICES, "crowd.ogg")
RATE = 24000
LENGTH = 10.0
# How many people talk over each other, and what the door lets through (Hz).
PEOPLE = 14
DOOR = 900.0


def people():
    """The made-up patients' voices, and the clips long enough to be going on
    at somebody."""
    with open(os.path.join(ROOT, "story", "patients.json")) as file:
        names = json.load(file)["voices"]
    with open(os.path.join(VOICES, "manifest.json")) as file:
        lines = json.load(file)["lines"]
    found = {}
    for line in lines:
        if line["who"] in names and len(line["parts"]) == 1 and line["parts"][0].get("length", 0) > 2.5:
            found.setdefault(line["who"], []).append(line["parts"][0]["clip"])
    return found


def load(clip):
    samples, rate = soundfile.read(os.path.join(VOICES, clip), dtype="float32")
    if samples.ndim > 1:
        samples = samples.mean(axis=1)
    if rate != RATE:
        at = numpy.arange(int(len(samples) * RATE / rate)) * rate / RATE
        samples = numpy.interp(at, numpy.arange(len(samples)), samples)
    return samples / max(1e-4, float(numpy.sqrt(numpy.mean(samples ** 2))))


def main():
    pick = random.Random(7)
    crowd = people()
    names = sorted(crowd)
    count = int(RATE * LENGTH)
    mix = numpy.zeros(count)
    for person in range(PEOPLE):
        clips = pick.sample(sorted(crowd[names[person % len(names)]]), 6)
        at = pick.randrange(count)
        until = at + count
        level = pick.uniform(0.6, 1.0)
        for clip in clips:
            samples = load(clip) * level
            if at + len(samples) > until:
                break
            # Round the end and in again at the start: the join is never heard.
            numpy.add.at(mix, numpy.arange(at, at + len(samples)) % count, samples)
            at += len(samples) + int(RATE * pick.uniform(0.1, 0.5))
    # Twice round, so the filter is already running where the loop begins.
    door = butter(3, [110.0, DOOR], btype="bandpass", fs=RATE, output="sos")
    muffled = sosfilt(door, numpy.concatenate([mix, mix]))[count:]
    muffled *= 0.6 / numpy.abs(muffled).max()
    soundfile.write(OUT + ".wav", muffled, RATE)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", OUT + ".wav", "-c:a", "libvorbis", "-q:a", "2", OUT], check=True)
    os.remove(OUT + ".wav")
    print("wrote %s, %d voices" % (OUT, len(names)))


if __name__ == "__main__":
    main()
