#!/usr/bin/env python3
"""Makes the game's recorded voices (assets/voices) with Kokoro, a free and
open voice model (Apache 2.0) that runs on an ordinary computer, offline.

Every line gets its own clip in the voice of whoever says it, so people in
the game sound like people instead of the phone's reading voice:

  * the story's lines and replies, read straight from story/*.json;
  * the coaching in the skills lab and theatre, and the patients' answers,
    listed by tools/voice_lines.gd (which runs the game) in
    tools/voice_lines.json, plus every answer in story/cases.json;
  * everything a made-up casualty patient can say, in each of the ten
    patient voices that could say it, listed by tools/patient_lines.gd in
    tools/patient_lines.json (the game joins a hello, an opening line and
    an answer from these clips);
  * every line the skills lab's stations can say, listed by
    tools/task_lines.gd in tools/task_lines.json.

Every line is acted the same way (sentence by sentence, with pauses and a
softer sound), so the coaching sounds like the story, not like a reader.

Each character has their own voice, made by blending Kokoro's voices (so
nobody else's game sounds like this). A line's mood sets its pace, calls
come through a phone, children sound like children. The player's own
doctor is never voiced, so their lines and replies get no clips.

The player's name in a line ({called}) is said as "Doctor" in the line's
own clip. Each such line is also kept in two pieces, the words before the
name and the words after it, and every name in tools/name_bank.txt is
recorded as "Doctor Verma." in the voice of everyone who uses the player's
name (all of one name's recordings in one file, assets/voices/names), so
the game can say a player's own name between the pieces. A line with
numbers in it (a pulse, a swab count) is recorded whole, numbers and all,
as the game said it; for numbers it never said, the words around them and
each number on its own are kept too, and the game joins them up
(VoiceBank). Clips are named by what they say, so a second run only makes
the clips that changed and removes the ones no longer used.

Needs Python 3.10+, ffmpeg, and:  pip install kokoro-onnx scipy
and Kokoro's two model files (kokoro-v1.0.onnx and voices-v1.0.bin) from
https://github.com/thewh1teagle/kokoro-onnx/releases (model-files-v1.0).

  python3 tools/make_voices.py --model DIR [--jobs 4] [--only iyer,grace]
  python3 tools/make_voices.py --model DIR --sample iyer "A line to try."

Then open the project in Godot (or run godot --headless --import) so the new
clips are imported.
"""

import argparse
import hashlib
import json
import multiprocessing
import os
import re
import subprocess
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "voices")
RATE = 24000
# Which voice makes the clips: "turbo" (tools/act_voice.py, which acts) or
# "kokoro" (the voice the cast's recordings in tools/voice_refs come from).
ENGINE = "turbo"
# What the checker (tools/check_voices.py) needs to know about each clip, and
# where each word really ends in it, kept between runs. Not part of the game.
JOBS_FILE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "voice_jobs.json")
TIMINGS_FILE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "voice_timings.json")
# Every clip a run makes, noted the moment it's made, so a run that stops
# halfway carries on from where it stopped instead of starting again.
# Lines recorded with ElevenLabs (tools/voice_eleven/<who>/<first 12 of the
# sha1 of the line as written>.ogg): played instead of the acting voice's.
ELEVEN = os.path.join(ROOT, "tools", "voice_eleven")
# Lines a character says back to back, performed as one take and cut into
# its lines (tools/scene_takes.py; tools/voice_scenes/<who>/<first 12 of the
# sha1 of the line as written>.ogg): played instead of the line's own take,
# so the run sounds like one breath, not two people taking turns.
SCENES = os.path.join(ROOT, "tools", "voice_scenes")
MADE_FILE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "voice_made.jsonl")

# --- The cast's voices -------------------------------------------------------
# Kokoro voice blends: Indian voices (hf_*, hm_*) give the accent, the others
# give each person their own colour. speed is the person's own pace.
VOICES = {
    "iyer": {"mix": {"hf_alpha": 0.6, "bf_emma": 0.4}, "speed": 0.98},
    "grace": {"mix": {"hf_beta": 0.6, "bf_alice": 0.4}, "speed": 0.97},
    "priya": {"mix": {"hf_beta": 0.55, "af_nova": 0.45}, "speed": 1.04},
    "khan": {"mix": {"hf_alpha": 0.55, "bf_isabella": 0.45}, "speed": 0.98},
    "sunita": {"mix": {"hf_beta": 0.6, "af_sarah": 0.4}, "speed": 1.0},
    "lakshmi": {"mix": {"hf_alpha": 0.5, "bf_lily": 0.5}, "speed": 0.95},
    "leela": {"mix": {"hf_beta": 0.5, "af_kore": 0.5}, "speed": 1.0},
    "mum": {"mix": {"hf_alpha": 0.5, "af_heart": 0.5}, "speed": 1.0},
    "family": {"mix": {"hf_alpha": 0.5, "af_heart": 0.5}, "speed": 1.0},
    "maria": {"mix": {"hf_beta": 0.55, "af_jessica": 0.45}, "speed": 1.0},
    "banerjee": {"mix": {"hf_alpha": 0.6, "bf_lily": 0.4}, "speed": 0.88},
    "deepa": {"mix": {"hf_beta": 0.65, "af_river": 0.35}, "speed": 1.03},
    "farida": {"mix": {"hf_alpha": 0.55, "af_aoede": 0.45}, "speed": 1.0},
    "mehra": {"mix": {"hf_alpha": 0.5, "bf_isabella": 0.3, "bf_emma": 0.2}, "speed": 0.93},
    "anu": {"mix": {"hf_beta": 0.5, "af_sky": 0.5}, "speed": 1.05, "child": True},
    "pooja": {"mix": {"af_sky": 0.5, "hf_beta": 0.5}, "speed": 1.05, "child": True, "phone": True},
    "aarav": {"mix": {"af_sky": 0.6, "hf_beta": 0.4}, "speed": 1.05, "child": True},
    "rao": {"mix": {"hm_omega": 0.6, "bm_george": 0.4}, "speed": 0.95},
    "malhotra": {"mix": {"hm_psi": 0.5, "am_onyx": 0.5}, "speed": 1.0},
    "sethi": {"mix": {"hm_psi": 0.6, "am_liam": 0.4}, "speed": 1.02},
    "tom": {"mix": {"hm_omega": 0.5, "bm_daniel": 0.5}, "speed": 1.0},
    "rohit": {"mix": {"hm_psi": 0.5, "am_puck": 0.5}, "speed": 1.05},
    "nair": {"mix": {"hm_omega": 0.6, "bm_fable": 0.4}, "speed": 0.92},
    "dean": {"mix": {"hm_omega": 0.55, "bm_george": 0.45}, "speed": 0.93},
    "dad": {"mix": {"hm_psi": 0.55, "am_eric": 0.45}, "speed": 1.0},
    "arjun": {"mix": {"hm_psi": 0.55, "am_echo": 0.45}, "speed": 1.06, "phone": True},
    "kunal": {"mix": {"hm_psi": 0.5, "am_fenrir": 0.5}, "speed": 1.06},
    "rider": {"mix": {"hm_omega": 0.6, "am_adam": 0.4}, "speed": 0.9},
    "salim": {"mix": {"hm_omega": 0.5, "am_liam": 0.5}, "speed": 1.0},
    "joseph": {"mix": {"hm_omega": 0.5, "bm_fable": 0.5}, "speed": 0.88},
    "peter": {"mix": {"hm_psi": 0.5, "bm_daniel": 0.5}, "speed": 1.0},
    "bansal": {"mix": {"hm_omega": 0.6, "bm_lewis": 0.4}, "speed": 0.92},
    "raju": {"mix": {"hm_omega": 0.7, "am_echo": 0.3}, "speed": 1.0},
    # A year later: the Senior Resident's intern, patients and colleagues.
    "zoya": {"mix": {"hf_beta": 0.55, "af_bella": 0.45}, "speed": 1.06},
    "gomes": {"mix": {"hf_alpha": 0.5, "bf_lily": 0.3, "bf_emma": 0.2}, "speed": 0.9},
    "rubina": {"mix": {"hf_beta": 0.6, "af_alloy": 0.4}, "speed": 1.04},
    "bhatt": {"mix": {"hm_omega": 0.55, "am_michael": 0.45}, "speed": 1.0},
    "francis": {"mix": {"hm_psi": 0.55, "bm_lewis": 0.45}, "speed": 1.0},
    "nanda": {"mix": {"hm_omega": 0.55, "am_eric": 0.45}, "speed": 0.94},
    "imran": {"mix": {"hm_psi": 0.6, "am_adam": 0.4}, "speed": 0.95},
    # Three months later: the Surgeon's patient, team and board chair.
    "kurup": {"mix": {"hf_alpha": 0.55, "bf_emma": 0.25, "af_heart": 0.2}, "speed": 0.94},
    "venu": {"mix": {"hm_omega": 0.6, "bm_fable": 0.4}, "speed": 0.94},
    "neha": {"mix": {"hf_beta": 0.6, "af_nicole": 0.4}, "speed": 1.03},
    "bose": {"mix": {"hm_psi": 0.55, "bm_daniel": 0.45}, "speed": 1.04},
    "rajan": {"mix": {"hf_alpha": 0.6, "bf_isabella": 0.4}, "speed": 0.93},
    # Six months later: the day case, the rival, and a new intern.
    "kapoor": {"mix": {"hm_psi": 0.5, "am_liam": 0.5}, "speed": 1.05},
    "sinha": {"mix": {"hf_beta": 0.55, "bf_lily": 0.45}, "speed": 0.95},
    "saxena": {"mix": {"hf_beta": 0.55, "af_sky": 0.45}, "speed": 1.06},
    # The Chief's days: Mr. Malhotra's son, a CarePlus day case, and three
    # families at the complaints desk.
    "dev": {"mix": {"hm_psi": 0.45, "am_puck": 0.35, "af_sky": 0.2}, "speed": 1.06},
    "verghese": {"mix": {"hf_alpha": 0.55, "af_jessica": 0.45}, "speed": 1.02},
    "relative_a": {"mix": {"hm_omega": 0.55, "am_onyx": 0.45}, "speed": 1.04},
    "relative_b": {"mix": {"hf_alpha": 0.6, "af_kore": 0.4}, "speed": 1.03},
    "relative_c": {"mix": {"hf_beta": 0.55, "af_river": 0.45}, "speed": 1.05},
    # The walk-ins of the endless days.
    "arif": {"mix": {"hm_psi": 0.5, "am_echo": 0.5}, "speed": 1.06},
    "mohan": {"mix": {"hm_omega": 0.6, "am_michael": 0.4}, "speed": 1.03},
    "savitri": {"mix": {"hf_alpha": 0.65, "bf_alice": 0.35}, "speed": 1.0},
    "usha": {"mix": {"hf_beta": 0.6, "bf_isabella": 0.4}, "speed": 0.96},
    "rosy": {"mix": {"bf_emma": 0.5, "hf_alpha": 0.3, "bf_lily": 0.2}, "speed": 0.9},
    "gurdeep": {"mix": {"hm_omega": 0.6, "am_onyx": 0.4}, "speed": 0.98},
    "anwar": {"mix": {"hm_psi": 0.55, "bm_george": 0.45}, "speed": 0.9},
    "kavita": {"mix": {"hf_beta": 0.6, "af_nova": 0.4}, "speed": 1.05},
    # Day 5: the first name on the wall, a tired old heart, and her son.
    "saroja": {"mix": {"hf_alpha": 0.55, "bf_lily": 0.25, "af_heart": 0.2}, "speed": 0.85},
    "venkat": {"mix": {"hm_psi": 0.5, "bm_fable": 0.3, "am_eric": 0.2}, "speed": 0.95},
    # Stage 26: the hospital radio's RJ (through a radio's small speaker), the
    # canteen's Mani, and the children casualty makes up.
    "rj": {"mix": {"hm_psi": 0.45, "am_puck": 0.55}, "speed": 1.1, "phone": True},
    "mani": {"mix": {"hm_omega": 0.6, "am_michael": 0.4}, "speed": 1.04},
    "boy": {"mix": {"af_sky": 0.55, "hf_beta": 0.3, "hm_psi": 0.15}, "speed": 1.05, "child": True},
    "girl": {"mix": {"af_sky": 0.5, "hf_alpha": 0.5}, "speed": 1.06, "child": True},
    # Stage 27: Dr. Varun Khanna, the batchmate at CarePlus, in person at last.
    "varun": {"mix": {"hm_psi": 0.5, "am_echo": 0.3, "am_fenrir": 0.2}, "speed": 1.07},
    # After hours (story/after_hours.json): each person chosen for who they are.
    # Rhea: quick, sharp, warm under it. Aditya: dry, easy charm.
    "rhea": {"mix": {"af_kore": 0.4, "hf_alpha": 0.35, "af_nicole": 0.25}, "speed": 1.05},
    "aditya": {"mix": {"hm_psi": 0.45, "am_michael": 0.3, "bm_lewis": 0.25}, "speed": 1.03},
    # The night nurses: soft, a little nervous, wry when safe.
    "neil": {"mix": {"hm_omega": 0.45, "am_eric": 0.3, "am_puck": 0.25}, "speed": 1.0},
    "tanya": {"mix": {"hf_alpha": 0.5, "af_river": 0.3, "af_sky": 0.2}, "speed": 1.0},
    # Grover: smooth, older, very sure of himself.
    "grover": {"mix": {"hm_omega": 0.35, "bm_fable": 0.4, "am_onyx": 0.25}, "speed": 0.93},
    # Mr. Lobo: an old Goan stenographer, dry and gravelly.
    "lobo": {"mix": {"hm_omega": 0.45, "bm_lewis": 0.3, "am_santa": 0.25}, "speed": 0.92},
    # The spouses: calm, hurt, controlled.
    "karan": {"mix": {"hm_psi": 0.5, "am_liam": 0.25, "bm_george": 0.25}, "speed": 0.97},
    "ishita": {"mix": {"hf_alpha": 0.5, "bf_emma": 0.25, "af_sarah": 0.25}, "speed": 0.97},
    # The medical reps: bright sales voices that tire.
    "ritika": {"mix": {"hf_beta": 0.5, "af_jessica": 0.3, "af_nova": 0.2}, "speed": 1.07},
    "nikhil": {"mix": {"hm_omega": 0.45, "am_fenrir": 0.3, "am_liam": 0.25}, "speed": 1.07},
    # The junior residents: blunt, quick, tired.
    "anika": {"mix": {"hf_beta": 0.45, "af_aoede": 0.3, "af_sky": 0.25}, "speed": 1.06},
    "dhruv": {"mix": {"hm_psi": 0.45, "am_echo": 0.3, "am_adam": 0.25}, "speed": 1.05},
    # The radiologists: gentle, precise, careful with words.
    "vikas": {"mix": {"hm_omega": 0.5, "bm_daniel": 0.25, "am_michael": 0.25}, "speed": 0.96},
    "shalini": {"mix": {"bf_lily": 0.4, "hf_alpha": 0.4, "af_alloy": 0.2}, "speed": 0.96},
    # The long stories (story/thread_talks.json). "shape" makes a blend's
    # sample come from a bigger or smaller person: how long the throat is
    # (under 1 is longer) and the pitch it talks at. The ambulance crew: Tara,
    # low, quick and teasing; Veer, warm, slow to say the big thing.
    "tara": {"mix": {"hf_alpha": 0.4, "af_bella": 0.35, "af_kore": 0.25}, "speed": 1.0},
    "veer": {"mix": {"hm_psi": 0.45, "am_eric": 0.3, "am_adam": 0.25}, "speed": 0.99, "shape": (0.96, 120)},
    # Under the ground: Ganu of the morgue, gravel and patience; Tawde of the
    # records room, thin, dry and frightened of ink.
    "ganu": {"mix": {"hm_omega": 0.5, "bm_george": 0.25, "am_santa": 0.25}, "speed": 0.87, "shape": (0.93, 106)},
    "tawde": {"mix": {"hm_psi": 0.5, "bm_lewis": 0.3, "bm_george": 0.2}, "speed": 0.91, "shape": (1.04, 138)},
    # Mr. Pendse, a proofreader: gentle, exact, amused at himself. Mr. Soman
    # announced trains for thirty years. Mr. Sawant dug wells.
    "pendse": {"mix": {"bm_fable": 0.45, "hm_omega": 0.4, "bm_george": 0.15}, "speed": 0.91},
    "soman": {"mix": {"hm_psi": 0.4, "bm_daniel": 0.35, "am_onyx": 0.25}, "speed": 0.91, "shape": (0.95, 107)},
    "dattaram": {"mix": {"hm_omega": 0.7, "am_santa": 0.3}, "speed": 0.89, "shape": (0.97, 119)},
    # Mr. Ballal, purchase: everybody's uncle. Bhau Shirke, corporator: a man
    # who has never needed a microphone. Gopal, a father since last night.
    "ballal": {"mix": {"hm_omega": 0.5, "am_michael": 0.25, "bm_fable": 0.25}, "speed": 0.98},
    "bhau": {"mix": {"hm_omega": 0.5, "am_fenrir": 0.3, "am_onyx": 0.2}, "speed": 1.05, "shape": (0.95, 113)},
    "gopal": {"mix": {"hm_psi": 0.6, "am_liam": 0.4}, "speed": 0.95, "shape": (0.96, 124)},
    # Sonu welds railings and has never done gas. Baban has gone up and down
    # for thirty years. Yusuf Master makes blouses nobody collects.
    "sonu": {"mix": {"hm_psi": 0.5, "am_puck": 0.3, "am_liam": 0.2}, "speed": 1.04, "shape": (1.04, 150)},
    "baban": {"mix": {"hm_omega": 0.55, "am_eric": 0.25, "am_santa": 0.2}, "speed": 0.94, "shape": (0.99, 128)},
    "darzi": {"mix": {"hm_omega": 0.35, "bm_fable": 0.35, "bm_lewis": 0.3}, "speed": 0.92, "shape": (1.02, 134)},
    # Kaveri is sixteen; her mother brought the tiffin.
    "kaveri": {"mix": {"hf_beta": 0.6, "af_sky": 0.4}, "speed": 1.06, "shape": (1.06, 224)},
    "kaveri_mum": {"mix": {"hf_alpha": 0.6, "af_jessica": 0.2, "bf_emma": 0.2}, "speed": 1.02},
    # Meher tests computers: level, precise, very dry. Trupti counts
    # medicines: brisk. Arti says little, and means it.
    "meher": {"mix": {"hf_alpha": 0.5, "af_alloy": 0.3, "bf_emma": 0.2}, "speed": 0.98},
    "trupti": {"mix": {"hf_beta": 0.5, "bf_alice": 0.3, "af_kore": 0.2}, "speed": 1.04, "shape": (1.04, 212)},
    "arti": {"mix": {"hf_beta": 0.5, "af_heart": 0.3, "af_river": 0.2}, "speed": 0.95},
    # Sarla leads the union: a voice for a gate. Sulabha reads other
    # people's registers.
    "sarla": {"mix": {"hf_beta": 0.6, "bf_isabella": 0.2, "af_aoede": 0.2}, "speed": 0.99, "shape": (0.95, 170)},
    "sulabha": {"mix": {"hf_alpha": 0.5, "af_jessica": 0.3, "bf_lily": 0.2}, "speed": 1.03},
    # The gate (1.47.0): Rafiq Chacha has poured tea there for forty years,
    # Dagdu keeps a list. Hema has been on the night bench since evening.
    "rafiq": {"mix": {"hm_omega": 0.55, "am_santa": 0.25, "bm_fable": 0.2}, "speed": 0.93, "shape": (0.98, 122)},
    "dagdu": {"mix": {"hm_psi": 0.45, "am_onyx": 0.3, "bm_george": 0.25}, "speed": 0.99, "shape": (0.95, 114)},
    "hema": {"mix": {"hf_beta": 0.45, "af_heart": 0.35, "af_river": 0.2}, "speed": 0.93, "shape": (0.99, 196)},
    # The people casualty makes up (PatientVoices, story/patients.json): a
    # young, a middle-aged and an old voice for men and for women, a warmer
    # and a sharper one where there's room, so a temper sounds like itself.
    "pm_young": {"mix": {"hm_psi": 0.5, "am_puck": 0.3, "am_echo": 0.2}, "speed": 1.05},
    "pm_mid_warm": {"mix": {"hm_omega": 0.55, "am_michael": 0.25, "bm_daniel": 0.2}, "speed": 0.98},
    "pm_mid_sharp": {"mix": {"hm_psi": 0.55, "am_onyx": 0.25, "bm_lewis": 0.2}, "speed": 1.04},
    "pm_old_gruff": {"mix": {"hm_omega": 0.6, "bm_george": 0.25, "am_onyx": 0.15}, "speed": 0.9},
    "pm_old_soft": {"mix": {"hm_omega": 0.5, "bm_fable": 0.3, "am_santa": 0.2}, "speed": 0.87},
    "pf_young": {"mix": {"hf_beta": 0.5, "af_sky": 0.25, "af_nova": 0.25}, "speed": 1.06},
    "pf_mid_warm": {"mix": {"hf_alpha": 0.55, "af_heart": 0.25, "bf_lily": 0.2}, "speed": 0.98},
    "pf_mid_sharp": {"mix": {"hf_beta": 0.55, "af_kore": 0.25, "bf_isabella": 0.2}, "speed": 1.04},
    "pf_old_soft": {"mix": {"hf_alpha": 0.5, "bf_alice": 0.3, "af_aoede": 0.2}, "speed": 0.88},
    "pf_old_firm": {"mix": {"hf_alpha": 0.5, "bf_isabella": 0.25, "af_sarah": 0.25}, "speed": 0.93},
}
# The player's doctor: never voiced.
PLAYER = "you"

# A line's mood changes its pace a little (lines outside the story).
MOOD_SPEED = {"calm": 0.97, "happy": 1.04, "focused": 1.02, "worried": 1.05, "angry": 1.06,
              "tired": 0.9, "shocked": 1.03}

# How a story line is played, by its mood. Kokoro reads every sentence the
# same way, so each sentence is made on its own and the line is put back
# together the way a person talks: a slightly different pace and pitch per
# sentence and small natural pauses between them. Moods stay gentle (soft,
# ordinary speech, never shouting): a touch quicker and brighter when happy
# or worried, slower and quieter when tired. pitch is in semitones (the
# voice's own character is kept), gain in dB, gap scales the pauses.
DIRECTION_VERSION = 4
MOODS = {
    "": {"speed": 1.0, "pitch": 0.0, "gain": 0.0, "gap": 1.0},
    "calm": {"speed": 0.97, "pitch": -0.2, "gain": -0.5, "gap": 1.05},
    "happy": {"speed": 1.04, "pitch": 0.5, "gain": 0.3, "gap": 0.9},
    "focused": {"speed": 1.02, "pitch": 0.0, "gain": 0.0, "gap": 0.9},
    "worried": {"speed": 1.04, "pitch": 0.4, "gain": 0.0, "gap": 0.85},
    "angry": {"speed": 1.05, "pitch": -0.3, "gain": 1.0, "gap": 0.85},
    "tired": {"speed": 0.93, "pitch": -0.5, "gain": -1.0, "gap": 1.15},
    "shocked": {"speed": 1.04, "pitch": 0.7, "gain": 0.8, "gap": 1.1},
}
# The pause after a sentence, in seconds, by how it ends.
PAUSES = {".": 0.18, "?": 0.2, "!": 0.15, "...": 0.34, "-": 0.12}
# Every acted line is a little softer: the hiss and edge of the top end off.
SOFT_ABOVE = 6500

# Names the voice says wrongly as written, spelt the way they are said.
RESPELL = {
    "Iyer": "Eye-yer", "Nambiar": "Nambiyaar", "Kulkarni": "Coolkarni", "Bhatia": "Bhaatiya",
    "Sethi": "Say-tee", "Yadav": "Yaadav", "Sunita": "Soo-neeta", "Kunal": "Koonal", "Priya": "Preeya",
    "Farida": "Fareeda", "Prakash": "Prakaash", "Ramesh": "Raamesh", "Kabir": "Kabeer", "Rawat": "Raawat",
    "Dubai": "Doo-bye", "Asha": "Aasha", "ji": "jee", "Arre": "Uh-ray", "arre": "uh-ray", "Arey": "Uh-ray", "arey": "uh-ray", "Achha": "Achcha",
    "achha": "achcha", "Bhaiya": "Bhai-yaa", "Menon": "Maynon", "Fernandes": "Fernandez", "D'Souza": "D Souza",
    "Qureshi": "Koo-ray-shee", "Gomes": "Gomez", "Philomena": "Fillo-meena", "Bhatt": "Bhutt", "Nanda": "Nunda",
    "Imran": "Imraan", "Rubina": "Roo-beena", "Margao": "Mar-gow", "Nagpur": "Naag-poor", "Pune": "Poona",
    "idli": "Itlee", "Harish": "Hareesh", "Vivek": "Vivayk", "Zoya": "Zoyaa",
    "co-amoxiclav": "co-amoxi-clav", "Co-amoxiclav": "Co-amoxi-clav", "eGFR": "e G F R",
    "Kurup": "Koo-roop", "Shanta": "Shaanta", "Venu": "Vay-noo", "Neha": "Nay-ha", "Arindam": "Ah-rin-dum",
    "Bose": "Bohs", "Nirmala": "Nir-mala", "Rajan": "Raajan", "Ernakulam": "Er-naa-ku-lum", "Rehan": "Ray-haan",
    "Joshi": "Joe-shee", "Anand": "Aanand",
    "Sinha": "Sin-haa", "Rekha": "Ray-kha", "Saxena": "Sak-saynaa", "Ira": "Eera", "Sameer": "Sa-meer",
    "Kapoor": "Ka-poor", "Lucknow": "Luck-now", "Coorg": "Koorg", "Ananya": "Ah-nun-ya", "Arora": "Ah-ro-raa",
    "Chawla": "Chaav-laa", "Iqbal": "Ik-baal", "Naidu": "Nai-doo", "Hegde": "Heg-day", "Kamath": "Kaa-mat",
    "Desai": "Day-sai", "Bedi": "Bay-dee", "Lobo": "Lo-bo", "Ghosh": "Gohsh", "Rodrigues": "Rod-ree-gues",
    "CarePlus": "Care Plus", "Ma'am": "Mam",
    "Verghese": "Ver-geese", "Anjali": "Un-ja-lee", "Gaikwad": "Guy-kwaad", "Lele": "Lay-lay",
    "Siddiqui": "Sid-dee-kee", "Bela": "Bay-la", "payesh": "pa-yaysh", "Bhosale": "Bho-sa-lay",
    "Rizvi": "Riz-vee", "Menezes": "Me-nay-zes", "Patil": "Paa-til", "Saini": "Sai-nee", "Bakshi": "Buck-shee",
    "Kurian": "Koo-ree-an", "D'Mello": "D Mello", "Pawar": "Pa-waar", "Rane": "Raa-nay", "Mitali": "Mee-taa-lee",
    "dupatta": "du-putta",
    "Kale": "Kaa-lay", "Savitri": "Saa-vit-ree", "Tiwari": "Tiwaaree", "poha": "po-haa", "Pereira": "Pe-ray-ra",
    "Sandhu": "Sundhu", "Bhave": "Bhaa-vay", "Mirza": "Meer-zaa", "Krishnan": "Krish-nun", "Hussain": "Hu-sain",
    "Usha": "Oo-shaa", "Kavita": "Kavitaa", "Shinde": "Shin-day", "Bhide": "Bhiday", "Sawant": "Saa-vant",
    "Kadam": "Ka-dum", "Dalvi": "Dul-vee", "Kher": "Kare", "Bhalla": "Bhul-laa", "Bajaj": "Ba-jaaj", "Vaz": "Vaaz",
    "Kohli": "Koh-lee", "Thakur": "Taa-kur", "Dutta": "Dut-taa", "Nashik": "Naa-shik", "beedis": "bee-dees",
    "Kunte": "Koon-tay", "Gurdeep": "Gur-deep",
    "Mani": "Maa-nee", "Vellore": "Vel-lore", "Manipal": "Mani-paal", "nikah": "nikaah", "Ammi": "Um-mee",
    "rishta": "rish-taa", "Rahu": "Raa-hoo", "thali": "taa-lee",
    # Hindi words: "beta" is a child, not the Greek letter; "th" and "dh"
    # are a breathy t and d, never the English "th".
    "beta": "baytaa", "Beta": "Baytaa", "beti": "bay-tee", "Papa": "Paapa", "papa": "paapa",
    "puri": "poo-ree", "Puri": "Poo-ree", "chole": "cho-lay", "gulab": "gu-laab", "sangeet": "sun-gheet",
    "dhol": "dhole", "paratha": "pa-raa-taa", "Paratha": "Pa-raa-taa", "Thepla": "Tay-pla", "sahab": "saa-hab",
    # Sounds, not letters: the voice spells out a word with no vowel in it.
    "Hm": "Hmm", "hm": "hmm", "Hmph": "Humph", "Shh": "Shush", "Mmh": "Uh",
}
TITLES = {"Dr.": "Doctor", "Mr.": "Mister", "Mrs.": "Missus", "Ms.": "Miz"}
ACRONYMS = ["ICU", "IV", "UPS", "VIP", "MBBS", "ECG", "CPR", "OPD", "MRI", "HIV", "IVF", "DNA", "CCTV", "ENT", "NICU", "HR", "INR", "CT", "MDT", "MLA", "FM"]
# Test players' names, which turn back into {called} in the catalogue. (Not
# "Rao" or "Joseph": the cast has a Dr. Rao and a Mr. Joseph.)
TEST_NAMES = ["Verma", "Asha", "Kiran", "Mei", "Lin", "Kofi", "Mensah", "Ravi", "Das", "Nila"]
# The names the game can say (one a line; see the file).
NAME_BANK = os.path.join(ROOT, "tools", "name_bank.txt")
# Each name, recorded once in each voice, waits here between runs, so a new
# voice or a new name doesn't remake all of them. Not part of the game.
NAME_CACHE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "names")
# In a name's file: silence between the voices, and how far into the silence
# before each one the game starts playing it (so a slightly early start
# loses nothing).
NAME_GAP = 0.3
NAME_LEAD = 0.05
# The pause after the words before a name ("Morning," then the name).
COMMA_PAUSE = 0.1
# Numbers get clips around the values heard in each kind of line (a pulse
# of 88 gives 52 to 126), never past this.
LARGEST_NUMBER = 250


def normalize(text):
    """As VoiceBank.normalize(): lower case, letters, digits, {names}."""
    return re.sub(r"[^a-z0-9{}]+", " ", text.lower()).strip()


# --- What is said ------------------------------------------------------------

def story_lines():
    """(who, text, mood) for every story line and reply."""
    found = []

    def walk(item, phone_call):
        if isinstance(item, list):
            for step in item:
                walk(step, phone_call)
        elif isinstance(item, dict):
            if "say" in item and "text" in item:
                if item["say"] in ("patient", "relative"):
                    pass  # a made-up person: recorded in the patient voices (patient_lines)
                elif item["say"] == "kid":
                    # A made-up child (story/feelings.json): a boy's and a girl's voice.
                    for kid in ("boy", "girl"):
                        found.append((kid, str(item["text"]), str(item.get("mood", ""))))
                else:
                    found.append((str(item["say"]), str(item["text"]), str(item.get("mood", ""))))
            for key, value in item.items():
                if key == "choose" and isinstance(value, list):
                    for option in value:
                        if isinstance(option, dict) and "text" in option:
                            found.append(("you", str(option["text"]), ""))
                        walk(option, phone_call)
                elif isinstance(value, (list, dict)):
                    walk(value, phone_call)

    for name in sorted(os.listdir(os.path.join(ROOT, "story"))):
        if name.endswith(".json") and name not in ("cast.json", "cases.json", "patients.json", "mistakes.json",
                                                   "nights.json") + TWO_SIDED:
            with open(os.path.join(ROOT, "story", name)) as file:
                walk(json.load(file), False)
    # Written once with stand-ins, recorded for each side of the story with
    # its own people and words (game/story/after_hours.gd).
    for name in TWO_SIDED:
        for side in ("man", "woman"):
            walk(for_side(name, side), False)
    return found + antakshari_lines() + banter_lines() + file_lines()


# Who reads the Files app's mysteries aloud (CaseFiles.READER).
FILE_READER = "tawde"


def file_lines():
    """(who, text, mood) for the Files app: how each mystery ended, then the
    mystery and its question (story/files.json)."""
    with open(os.path.join(ROOT, "story", "files.json")) as file:
        files = json.load(file)["files"]
    return [(FILE_READER, str(entry[part]), "calm") for parts in (("truth",), ("text", "ask")) for entry in files for part in parts]


# Whose chatter in the lobby is recorded so far. The others only show their
# lines until they are: nobody is given a made-up voice meanwhile.
BANTER_SPEAKERS = ("tom", "priya")


def banter_lines():
    """(who, text, mood) for what is overheard in the lobby (story/banter.json)."""
    with open(os.path.join(ROOT, "story", "banter.json")) as file:
        chats = json.load(file).get("lobby", [])
    return [(who, str(text), "") for chat in chats for who, text, *_ in chat["lines"] if who in BANTER_SPEAKERS]


AFTER_HOURS_IDS = ("say", "about", "with", "who", "to", "from", "chat")
AFTER_HOURS_TEXT = ("text", "title", "sub", "page", "row", "reply", "card", "slide")


# Stories with stand-ins for whoever the player's doctor could fall for.
TWO_SIDED = ("after_hours.json", "thread_talks.json", "chase.json")


def for_side(name, side):
    """The talks in a story file for one side ("man" or "woman"), filled in
    the way AfterHours.resolve does it in the game."""
    with open(os.path.join(ROOT, "story", "nights.json")) as file:
        rules = json.load(file)
    with open(os.path.join(ROOT, "story", name)) as file:
        talks = json.load(file)
    aliases = {alias: by_side[side] for alias, by_side in rules["aliases"].items()}
    words = rules["tokens"][side]

    def fill(text):
        for token, word in words.items():
            text = text.replace("{" + token + "}", word)
        return text

    def resolve(value, key=""):
        if isinstance(value, dict):
            made = {}
            for name, item in value.items():
                if name == "trust" and isinstance(item, dict):
                    made[name] = {aliases.get(who, who): change for who, change in item.items()}
                else:
                    made[name] = resolve(item, name)
            return made
        if isinstance(value, list):
            made = []
            for item in value:
                # A step for one side of the story only (AfterHours.resolve).
                if isinstance(item, dict) and "side" in item:
                    if item["side"] != side:
                        continue
                    if "then" in item and len(item) == 2:
                        made.extend(resolve(item["then"], key))
                        continue
                    item = {name: inner for name, inner in item.items() if name != "side"}
                made.append(resolve(item, key))
            return made
        if isinstance(value, str):
            if key in AFTER_HOURS_IDS:
                return aliases.get(value, value)
            if key in AFTER_HOURS_TEXT and "{" in value:
                return fill(value)
        return value

    return resolve(talks)


## Who can sing for each side of Antakshari (AntakshariGame.singers).
ANTAKSHARI_SINGERS = {"doctors": ("khan", "zoya"), "nurses": ("grace", "priya")}


def antakshari_lines():
    """(who, text, mood) for Antakshari: every song in the voice of everyone
    who may sing it for its side, and everyone's jibes (story/life.json)."""
    with open(os.path.join(ROOT, "story", "life.json")) as file:
        data = json.load(file).get("antakshari", {})
    found = []
    for side, singers in ANTAKSHARI_SINGERS.items():
        for song in data.get(side, []):
            for who in singers:
                found.append((who, str(song["words"]), "happy"))
    for who, events in data.get("lines", {}).items():
        for pool in events.values():
            for text in pool:
                found.append((who, str(text), ""))
    return found


def name_bank():
    """[(keys, said)] for every name in tools/name_bank.txt: the ways it is
    looked up (VoiceBank.name_key) and how the voice is told to say it."""
    found = []
    with open(NAME_BANK) as file:
        for line in file:
            line = line.split("#")[0].strip()
            if not line:
                continue
            names, _, said = line.partition("|")
            spellings = [name.strip() for name in names.split("/") if name.strip()]
            # The acting voice says names better as they're written; the
            # respellings are for Kokoro.
            said = spellings[0] if ENGINE == "turbo" else (said.strip() or spellings[0])
            found.append(([normalize(name) for name in spellings], said))
    return found


def split_called(text):
    """A line with the player's name in it, cut at the name: (words before,
    how the name ends: "." "!" "?" or ",", the pause after it, words after).
    None when the name sits in the middle of a sentence ("for {called} by
    name"), where a name can't be dropped in."""
    match = re.search(r"\{called\}(\.\.\.|[.!?,:;])\s*", text)
    if match is None or text.count("{called}") != 1:
        return None
    before = text[:match.start()].rstrip()
    if before and before[-1] not in ",.?!:;":
        return None
    mark = match.group(1)
    ending = mark if mark in "!?," else "."
    return before, ending, mark, text[match.end():].strip()


def rota_reason(patient, with_):
    """As RotaTask._reason(): why a patient goes with someone, in a hint."""
    if patient.get("iv"):
        return "A drip needs someone who can give IV."
    if patient.get("confused"):
        return "Someone with a light load, to keep an eye on them."
    if patient.get("infectious"):
        return "Keep the infection away from the fragile ones."
    if patient.get("fragile"):
        return "Fragile: nobody infectious on the same nurse."
    if int(patient.get("load", 1)) > 2:
        return "Too heavy for a student."
    return "%s has the room." % with_.capitalize()


def case_lines(heard):
    """Every patient's answer and every finding in story/cases.json, by who
    says it (the patient's actor, or whoever introduces the case)."""
    with open(os.path.join(ROOT, "story", "cases.json")) as file:
        cases = json.load(file)
    said_by = {}
    for who, text in heard:
        said_by.setdefault(normalize(text), who)
    found = []
    for case in cases.values():
        actor = str(case.get("actor", ""))
        host = said_by.get(normalize(str(case.get("opening", ""))), actor or "iyer")
        if case.get("opens") == "patient":
            # Their own first words; the trainer still says what is found.
            host = "iyer"
        if case.get("questions"):
            for question in case["questions"]:
                found.append((actor or host, question["answer"]))
            found.append((actor or host, case.get("opening", "")))
            continue
        if case.get("kind") == "chart":
            # The intern who wrote the chart answers for it; Dr. Iyer gives hints.
            for text in list(case.get("brief", {}).values()) + list(case.get("signed", {}).values()):
                found.append((actor, text))
            found.append((actor, case.get("half", "")))
            found.append(("iyer", case.get("no_more", "")))
            for line in case.get("lines", []):
                found.append((actor, line.get("ok", {}).get("defend", "")))
                found.append((actor, line.get("wrong", {}).get("found", "")))
                found.append(("iyer", line.get("wrong", {}).get("hint", "")))
            continue
        if case.get("kind") == "triage":
            # The nurse running the line says everything: what each casualty
            # looks like, what a check finds, and each tag as it's given.
            for text in list(case.get("brief", {}).values()) + list(case.get("sent", {}).values()) \
                    + list(case.get("again", {}).values()):
                found.append((actor, text))
            for casualty in case.get("casualties", []):
                for key in ("looks", "walks", "stays"):
                    found.append((actor, casualty.get(key, "")))
                for text in case.get("tagged", {}).values():
                    found.append((actor, text.replace("{who}", casualty.get("short", "them"))))
            continue
        if case.get("kind") == "rota":
            # The head nurse says it all: the brief, each placing, a warning
            # for each rule on easy, each hint, and the signing.
            staff = case.get("staff", [])
            people = case.get("patients", [])
            texts = list(case.get("brief", {}).values()) + list(case.get("signed", {}).values())
            texts += list(case.get("again", {}).values())
            texts += ["Start again from the sickest. It can be done.", "Everyone has someone. Sign it."]
            for patient in people:
                who = patient.get("short", "Them")
                texts.append("Move %s. With them where they are, the rest can't work." % who)
                texts.append("%s: %s" % (who, patient.get("about", "")))
                for member in staff:
                    with_ = member.get("short", "")
                    texts.append(case.get("placed", {}).get("line", "{who} with {staff}.").replace("{who}", who).replace("{staff}", with_))
                    for text in case.get("warn", {}).values():
                        texts.append(text.replace("{who}", who).replace("{staff}", with_))
                    texts.append("%s with %s. %s" % (who, with_, rota_reason(patient, with_)))
            for text in texts:
                found.append((actor, text))
            continue
        found.append((actor if case.get("opens") == "patient" else host, case.get("opening", "")))
        for spot in case.get("spots", []):
            if spot.get("says"):
                found.append((actor or host, spot["says"]))
            if spot.get("finding"):
                found.append((host, spot["finding"]))
        lines = case.get("lines", {})
        for text in (lines.values() if isinstance(lines, dict) else lines):
            if isinstance(text, str):
                found.append((host, text))
    return [(who, text) for who, text in found if who and text]


TRAINERS = {"scrub": "grace", "monitor": "iyer", "history": "iyer", "instruments": "tom", "iv": "grace",
            "stitch": "iyer"}


def fact_lines():
    """The drill card's lines (story/facts.json): each trainer's opener, and
    the true stories of their stations, told in their voice."""
    with open(os.path.join(ROOT, "story", "facts.json")) as file:
        book = json.load(file)
    found = [(who, text) for who, told in book.get("openers", {}).items()
             for text in ([told] if isinstance(told, str) else told)]
    for station, facts in book.get("facts", {}).items():
        found += [(TRAINERS.get(station, "iyer"), text) for text in facts]
    return found


def patient_lines():
    """(who, text, mood) for every line a made-up casualty patient can say
    (tools/patient_lines.json, written by tools/patient_lines.gd)."""
    path = os.path.join(ROOT, "tools", "patient_lines.json")
    if not os.path.exists(path):
        return []
    with open(path) as file:
        return [(entry["who"], entry["text"], entry.get("mood", "")) for entry in json.load(file)]


def task_lines():
    """(who, text) for every line the skills lab's stations can say
    (tools/task_lines.json, written by tools/task_lines.gd)."""
    path = os.path.join(ROOT, "tools", "task_lines.json")
    if not os.path.exists(path):
        return []
    with open(path) as file:
        return [(entry["who"], entry["text"]) for entry in json.load(file)]


def catalogue_lines(story):
    """The lines the running game asked for (tools/voice_lines.json) that are
    not story lines, with the test players' names put back as {called}."""
    path = os.path.join(ROOT, "tools", "voice_lines.json")
    if not os.path.exists(path):
        return []
    with open(path) as file:
        heard = [(entry["who"], entry["text"]) for entry in json.load(file)]
    tests = ""
    for name in ("test_speech.gd", "test_recorded_voices.gd"):
        with open(os.path.join(ROOT, "tests", "unit", name)) as file:
            tests += file.read()
    exact = {(who, normalize(text)) for who, text, _mood in story}
    patterns = [(who, re.compile("^" + re.sub(r"\\\{[a-z]+\\\}", "(.+?)", re.escape(normalize(text))) + "$"))
                for who, text, _mood in story if "{" in text]
    names = re.compile(r"\bDr\. (?:%s)\b" % "|".join(TEST_NAMES))
    kept = {}
    for who, text in heard:
        if '"%s"' % text in tests:
            continue  # a line only the tests say
        plain = normalize(text)
        if (who, plain) in exact or any(w == who and p.match(plain) for w, p in patterns):
            continue
        text = names.sub("{called}", text)
        kept[(who, normalize(text))] = (who, text)
    # A line also heard with the cast's names as the player's ("Dr. Rao?").
    for (who, plain), (_, text) in list(kept.items()):
        for cast_name in ("Rao", "Joseph"):
            swapped = text.replace("Dr. %s" % cast_name, "{called}")
            if swapped != text and (who, normalize(swapped)) in kept:
                kept.pop((who, plain), None)
    return list(kept.values()) + case_lines(heard)


NUMBER_WORDS = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven",
                "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
UNITS = {"kg": "kilos", "mg": "milligrams", "ml": "millilitres", "cm": "centimetres", "mm": "millimetres",
         "km": "kilometres"}


def number_words(value):
    """0 to 99 in words: "ninety-eight"."""
    if value < 20:
        return NUMBER_WORDS[value] or "zero"
    return TENS[value // 10] + ("-" + NUMBER_WORDS[value % 10] if value % 10 else "")


def year_words(match):
    """A year as people say it: 1998 is "nineteen ninety-eight", the 1840s
    "the eighteen forties" (the voice says "one thousand eight hundred")."""
    year, decade = int(match.group(1)), match.group(2)
    high, low = divmod(year, 100)
    if decade:
        last = number_words(low) if low else "hundred"
        return number_words(high) + " " + (last[:-1] + "ies" if last.endswith("y") else last + "s")
    if low == 0:
        return number_words(high) + " hundred"
    return number_words(high) + (" oh " if low < 10 else " ") + number_words(low)


def spoken(text):
    """What the voice is given for a shown line."""
    text = text.replace("{called}", "Doctor")
    for title, said in TITLES.items():
        text = re.sub(r"\b" + re.escape(title), said, text)
    # A name's respelling holds for "Iyer's" too, not only "Iyer".
    for word, said in RESPELL.items():
        text = re.sub(r"(?<![\w'])" + re.escape(word) + r"(?![\w]|'(?!s\b))", said, text)
    text = re.sub(r"\b(1[1-9]\d\d)(s)?\b", year_words, text)
    text = re.sub(r"\b(\d+)'s\b", lambda match: match.group(1) + "s" if match.group(1) != "1" else "one's", text)
    text = re.sub(r"(\d) ?(%s)\b" % "|".join(UNITS), lambda match: match.group(1) + " " + UNITS[match.group(2)], text)
    for word in ACRONYMS:
        text = re.sub(r"\b%s\b" % word, " ".join(word), text)
    text = re.sub(r"[·—–]", ", ", text).replace("*", "").replace("_", " ").replace("~", "")
    return re.sub(r"\s+", " ", text).strip()


def number_parts(text):
    """For a line with numbers in it: the key with # for each number, and its
    parts: words to say, or {"number": index}. None when it can't be split."""
    if re.search(r"\d[A-Za-z]|[A-Za-z]\d|\d:\d", text):
        return None
    if any(int(value) > LARGEST_NUMBER for value in re.findall(r"\d+", text)):
        return None  # a year, a phone number: said as it is
    runs = list(re.finditer(r"\d+", text))
    plain = normalize(text)
    if len(runs) != sum(1 for token in plain.split(" ") if token.isdigit()):
        return None
    key = " ".join("#" if token.isdigit() else token for token in plain.split(" "))
    parts = []
    at = 0
    for index, run in enumerate(runs):
        between = text[at:run.start()]
        if index > 0:
            stripped = between.strip()
            if stripped == "/":
                between = " over "
            elif stripped == ".":
                between = " point "
            elif between.startswith("%"):
                between = " percent" + between[1:]
        if re.search(r"[A-Za-z]", between):
            parts.append(between.strip())
        parts.append({"number": index})
        at = run.end()
    tail = text[at:]
    if tail.startswith("%"):
        tail = " percent" + tail[1:]
    if re.search(r"[A-Za-z]", tail):
        parts.append(tail.strip())
    return key, parts


# --- Making a clip -------------------------------------------------------------

_kokoro = None
_styles = {}


def kokoro(model_dir):
    global _kokoro
    if _kokoro is None:
        import onnxruntime
        from kokoro_onnx import Kokoro
        # One thread each: --jobs workers side by side use the cores better.
        options = onnxruntime.SessionOptions()
        options.intra_op_num_threads = 1
        options.inter_op_num_threads = 1
        session = onnxruntime.InferenceSession(os.path.join(model_dir, "kokoro-v1.0.onnx"), options,
                                               providers=["CPUExecutionProvider"])
        _kokoro = Kokoro.from_session(session, os.path.join(model_dir, "voices-v1.0.bin"))
    return _kokoro


def style(model_dir, who):
    if who not in _styles:
        mix = VOICES[who]["mix"]
        total = sum(mix.values())
        _styles[who] = sum(kokoro(model_dir).get_voice_style(name) * (weight / total) for name, weight in mix.items())
    return _styles[who]


def band(samples, low, high):
    from scipy.signal import butter, sosfilt
    sos = butter(4, [low, high], btype="band", fs=RATE, output="sos")
    return sosfilt(sos, samples).astype(np.float32)


def trim(samples, keep=0.04):
    """Cuts the silence at both ends, leaving a little."""
    loud = np.abs(samples) > max(0.01, np.max(np.abs(samples)) * 0.03)
    if not loud.any():
        return samples
    first = max(0, int(np.argmax(loud)) - int(RATE * keep))
    last = min(len(samples), len(samples) - int(np.argmax(loud[::-1])) + int(RATE * keep))
    return samples[first:last]


def close_gaps(samples, longest=1.6, keep=0.8):
    """Dead air inside a line cut down: any stretch quieter than the voice by
    40 dB and longer than longest seconds keeps only keep seconds of it (the
    acting voice now and then stops for two seconds between sentences, which
    nobody does mid-conversation). Shorter pauses are acting and stay."""
    frame = int(RATE * 0.02)
    count = len(samples) // frame
    if count < 3:
        return samples
    rms = np.sqrt(np.mean(samples[:count * frame].reshape(count, frame) ** 2, axis=1))
    quiet = rms < max(1e-4, rms.max() * 0.01)
    pieces, at, index = [], 0, 0
    while index < count:
        if not quiet[index]:
            index += 1
            continue
        end = index
        while end < count and quiet[end]:
            end += 1
        if index > 0 and end < count and (end - index) * frame > longest * RATE:
            cut_from = index * frame + int(keep * RATE / 2)
            cut_to = end * frame - int(keep * RATE / 2)
            pieces.append(samples[at:cut_from])
            at = cut_to
        index = end
    if not pieces:
        return samples
    pieces.append(samples[at:])
    return np.concatenate(pieces).astype(np.float32)


def room(samples):
    """A small hard room: a short faint tail, so voices aren't bone dry."""
    from scipy.signal import fftconvolve
    rng = np.random.default_rng(7)
    size = int(RATE * 0.18)
    tail = rng.standard_normal(size).astype(np.float32) * np.exp(-np.linspace(0, 8, size)).astype(np.float32)
    tail = band(tail, 400, 5000)
    tail /= np.sqrt(np.sum(tail ** 2)) + 1e-9
    wet = fftconvolve(samples, tail)[:len(samples)]
    return (samples + 0.07 * wet).astype(np.float32)


def phone(samples):
    """Through a phone: a narrow band and a little crunch."""
    narrow = band(samples, 330, 3400)
    return (np.tanh(narrow * 2.4) / np.tanh(2.4)).astype(np.float32)


def child(samples):
    """Higher and a little quicker, like a child."""
    raise_by = 1.12
    positions = np.arange(0, len(samples) - 1, raise_by)
    return np.interp(positions, np.arange(len(samples)), samples).astype(np.float32)


def level(samples, target_db=-19.0, peak=0.89):
    """Even loudness across the cast (speech-weighted RMS), no clipping."""
    weighted = band(samples, 200, 5000)
    rms = np.sqrt(np.mean(weighted ** 2)) + 1e-9
    gain = 10 ** (target_db / 20) / rms
    out = samples * gain
    top = np.max(np.abs(out)) + 1e-9
    if top > peak:
        out *= peak / top
    return out.astype(np.float32)


def word_times(text, length, lead_max=0.08):
    """When each word ends (seconds): spread over the clip by letters, with
    a pause's worth after commas and full stops."""
    words = text.split()
    if not words:
        return []
    weights = []
    for word in words:
        weight = max(1, len(re.sub(r"[^\w]", "", word)))
        if word[-1] in ",;:":
            weight += 3
        elif word[-1] in ".?!":
            weight += 5
        weights.append(weight)
    total = float(sum(weights))
    lead = min(lead_max, length * 0.1)
    span = max(0.01, length - lead * 2)
    times = []
    done = 0.0
    for weight in weights:
        done += weight
        times.append(round(lead + span * done / total, 3))
    return times


def render(model_dir, who, text, speed, ending="."):
    """The clip for one piece of speech: float samples."""
    voice = VOICES[who]
    said = spoken(text)
    if said and said[-1] not in ".?!,;:":
        said += ending
    samples = trim(say(model_dir, who, said, speed * voice["speed"]))
    if voice.get("child"):
        samples = child(samples)
    samples = phone(samples) if voice.get("phone") else room(samples)
    return level(samples)


def say(model_dir, who, said, speed):
    samples, rate = kokoro(model_dir).create(said, voice=style(model_dir, who), speed=speed, lang="en-gb")
    assert rate == RATE
    return np.asarray(samples, dtype=np.float32)


def sentences(said):
    """A spoken line in its sentences: [(text, how it ends)]. Trailing
    off (...) and breaking off (a dash) count as ends too."""
    pieces = []
    for match in re.finditer(r"(.+?)(\.\.\.|…|[.?!]+|\s-\s|$)(?=\s|$)", said):
        text, end = match.group(1).strip(), match.group(2).strip()
        if not text:
            continue
        mark = "..." if end in ("...", "…") else ("-" if end == "-" else (end[-1:] if end else "."))
        pieces.append((text + ("," if mark == "-" else end), mark))
    # A word or two on its own ("What?" "Good.") is said in one breath with
    # what follows, the way people do, instead of being drawn out alone.
    grouped = []
    for text, mark in pieces:
        if grouped and len(grouped[-1][0].split()) < 3 and grouped[-1][1] != "...":
            grouped[-1] = (grouped[-1][0] + " " + text, mark)
        else:
            grouped.append((text, mark))
    if len(grouped) > 1 and len(grouped[-1][0].split()) < 3 and grouped[-2][1] != "...":
        grouped[-2:] = [(grouped[-2][0] + " " + grouped[-1][0], grouped[-1][1])]
    return grouped or [(said, ".")]


def wobble(*key):
    """A steady random number in [-1, 1] for a key: the same line always
    comes out the same, but no two sentences are read alike."""
    digest = hashlib.sha1(json.dumps(key).encode()).digest()
    return int.from_bytes(digest[:4], "big") / 0x7FFFFFFF - 1.0


def shift_pitch(samples, semitones):
    """Raises or lowers the voice without changing its speed or character."""
    if abs(semitones) < 0.05:
        return samples
    ratio = 2 ** (semitones / 12.0)
    out = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                          "-af", "rubberband=pitch=%.5f:formant=preserved:pitchq=quality" % ratio,
                          "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-"],
                         input=samples.astype("<f4").tobytes(), capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype="<f4").astype(np.float32)


def performed(model_dir, who, text, mood):
    """A story line as it's acted: float samples and when each word ends."""
    voice = VOICES[who]
    act = MOODS.get(mood, MOODS[""])
    said = spoken(text)
    if said and said[-1] not in ".?!,;:":
        said += "."
    parts = sentences(said)
    out = []
    times = []
    at = 0.0
    for index, (piece, mark) in enumerate(parts):
        words = len(piece.split())
        pace = act["speed"] * (1.0 + 0.03 * wobble(who, text, index, "pace"))
        if mark == "!":
            pace *= 1.02
        if words <= 2:
            pace *= 0.96  # "Good." "Twice?" is never rushed
        if mood == "tired":
            pace *= 1.0 - 0.015 * index  # running out of steam
        samples = trim(say(model_dir, who, piece, pace * voice["speed"]), keep=0.03)
        pitch = act["pitch"] + 0.25 * wobble(who, text, index, "pitch")
        if mark == "?":
            pitch += 0.2
        elif mark == "!":
            pitch += 0.15
        samples = shift_pitch(samples, pitch)
        if mark == "!":
            samples = samples * 1.06
        length = len(samples) / RATE
        times += [round(at + t, 3) for t in word_times(piece, length, lead_max=0.03)]
        out.append(samples)
        at += length
        if index < len(parts) - 1:
            gap = PAUSES[mark] * act["gap"] * (1.0 + 0.2 * wobble(who, text, index, "gap"))
            if words <= 2:
                gap *= 1.1
            out.append(np.zeros(int(RATE * gap), dtype=np.float32))
            at += gap
    samples = np.concatenate(out)
    from scipy.signal import butter, sosfilt
    samples = sosfilt(butter(1, SOFT_ABOVE, btype="low", fs=RATE, output="sos"), samples).astype(np.float32)
    if voice.get("child"):
        samples = child(samples)
        times = [round(t / 1.12, 3) for t in times]
    samples = phone(samples) if voice.get("phone") else room(samples)
    return level(samples, -19.0 + act["gain"]), times


def encode(samples, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    pcm = (np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "1", path + ".tmp.ogg"], input=pcm, check=True)
    os.replace(path + ".tmp.ogg", path)


_eleven_digests = {}


def eleven_take(who, text, mood, lead=0.0, tail=0.0):
    """The ElevenLabs recording of a whole story line, or None. Pieces of a
    line (numbers, the words around a name) stay with the acting voice."""
    if mood is None or lead or tail:
        return None
    path = os.path.join(ELEVEN, who, hashlib.sha1(text.encode()).hexdigest()[:12] + ".ogg")
    return path if os.path.exists(path) else None


def scene_take(who, text, mood, lead=0.0, tail=0.0):
    """The piece of a back-to-back run recorded as one take, or None. Only a
    whole story line, never a piece of one or a name."""
    if mood is None or lead or tail:
        return None
    path = os.path.join(SCENES, who, hashlib.sha1(text.encode()).hexdigest()[:12] + ".ogg")
    return path if os.path.exists(path) else None


def eleven_digest(path):
    if path not in _eleven_digests:
        with open(path, "rb") as file:
            _eleven_digests[path] = hashlib.sha1(file.read()).hexdigest()
    return _eleven_digests[path]


def decode_take(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").copy()


def turbo_plan(who, text, mood):
    """How the acting voice plays a clip: (style, performance, take). Lines
    are directed (tools/voice_direction.json) or played by their mood; a
    piece said on its own (a number, the words around one) is said plainly."""
    import act_voice
    if mood is None:
        return "plain", text, int(act_voice.takes().get("%s\t%s" % (who, text), 0))
    return act_voice.plan_line(who, text, mood)


def by_full_model(who, say, mood, lead=0.0, tail=0.0, whole=True):
    """Whether the full Chatterbox model (act_voice.FULL) acts a clip: only
    its characters' whole story lines of a few words or more, never a piece
    or a name. say: the line as performed."""
    import act_voice
    return (whole and who in act_voice.FULL and mood is not None and not lead and not tail
            and len(act_voice.words_of(say).split()) >= act_voice.FULL_MIN_WORDS)


def turbo_clip(who, text, mood, ending, whole=True):
    """One clip from the acting voice: float samples and when each word ends
    (spread by letters; tools/check_voices.py puts in where they really end).
    whole: a line said on its own, not a piece of one or a name."""
    import act_voice
    recorded = eleven_take(who, text, mood) or scene_take(who, text, mood)
    if recorded:
        samples = trim(decode_take(recorded), keep=0.04)
        if "..." not in text:
            samples = close_gaps(samples)
        samples = phone(samples) if VOICES[who].get("phone") else room(samples)
        samples = level(samples)
        return samples, word_times(act_voice.words_of(text), round(len(samples) / RATE, 3))
    style, say, take = turbo_plan(who, text, mood)
    perform = say.strip()
    if perform and perform[-1] not in ".?!,;:]":
        perform += ending
    acting = act_voice.act_full if by_full_model(who, say, mood, whole=whole) else act_voice.act
    samples = trim(acting(who, perform, style, take), keep=0.04)
    if "..." not in say:
        samples = close_gaps(samples)
    samples = phone(samples) if VOICES[who].get("phone") else room(samples)
    samples = level(samples)
    shown = act_voice.words_of(say).replace("{called}", "Doctor")
    return samples, word_times(shown, round(len(samples) / RATE, 3))


def clip_name(who, text, speed, ending, mood=None, lead=0.0, tail=0.0, whole=True):
    if ENGINE == "turbo":
        import act_voice
        recorded = eleven_take(who, text, mood, lead, tail)
        kind = "eleven"
        if not recorded:
            recorded, kind = scene_take(who, text, mood, lead, tail), "scene"
        if recorded:
            said = [kind, who, eleven_digest(recorded), VOICES[who].get("phone", False), ending]
            digest = hashlib.sha1(json.dumps(said).encode()).hexdigest()
            return "%s/%s.ogg" % (who.replace(".", "_"), digest[:12])
        style, say, take = turbo_plan(who, text, mood)
        said = ["turbo", act_voice.VERSION, who, act_voice.ref_digest(who), VOICES[who].get("phone", False),
                style, act_voice.said_text(say), take, ending]
        if by_full_model(who, say, mood, lead, tail, whole):
            said = ["full", act_voice.FULL_VERSION, act_voice.DIAL[style]] + said[2:]
        if lead or tail:
            said += ["around a name", round(lead, 3), round(tail, 3)]
        digest = hashlib.sha1(json.dumps(said).encode()).hexdigest()
        return "%s/%s.ogg" % (who.replace(".", "_"), digest[:12])
    said = [VOICES[who], spoken(text), round(speed, 3), ending]
    if mood is not None:
        # An acted story line: remade whenever its direction changes.
        said += [DIRECTION_VERSION, mood, MOODS.get(mood, MOODS[""]), PAUSES, SOFT_ABOVE]
    if lead or tail:
        # A piece of a line said around a name, with the pause before or
        # after the name kept in the clip.
        said += ["around a name", round(lead, 3), round(tail, 3)]
    digest = hashlib.sha1(json.dumps(said).encode()).hexdigest()
    return "%s/%s.ogg" % (who.replace(".", "_"), digest[:12])


def make_clip(job):
    """Makes one clip. Returns its name and manifest part."""
    model_dir, who, text, speed, ending = job[:5]
    mood = job[5] if len(job) > 5 else None
    lead, tail = (job[6], job[7]) if len(job) > 7 else (0.0, 0.0)
    name = clip_name(*job[1:])
    if ENGINE == "turbo":
        samples, words = turbo_clip(who, text, mood, ending, whole=not (lead or tail))
    elif mood is None:
        samples = render(model_dir, who, text, speed, ending)
        words = word_times(spoken(text), round(len(samples) / RATE, 3))
    else:
        samples, words = performed(model_dir, who, text, mood)
    if lead or tail:
        samples = np.concatenate([np.zeros(int(RATE * lead), dtype=np.float32), samples,
                                  np.zeros(int(RATE * tail), dtype=np.float32)])
        words = [round(time + lead, 3) for time in words]
    length = round(len(samples) / RATE, 3)
    encode(samples, os.path.join(OUT, name))
    return name, {"clip": name, "length": length, "words": words}


def made_before():
    """The clips the last run made that are still on disk, by name."""
    path = os.path.join(OUT, "manifest.json")
    old = {}
    if os.path.exists(path):
        with open(path) as file:
            old = json.load(file)
    parts = [part for line in old.get("lines", []) for part in line["parts"] + line.get("named", [])
             if "clip" in part]
    parts += [said for numbers_of in old.get("numbers", {}).values() for said in numbers_of.values()]
    found = {part["clip"]: part for part in parts}
    if os.path.exists(MADE_FILE):
        with open(MADE_FILE) as file:
            for row in file:
                try:
                    part = json.loads(row)
                except ValueError:
                    continue  # the last line of a run that stopped mid-write
                found[part["clip"]] = part
    return {name: part for name, part in found.items() if os.path.exists(os.path.join(OUT, name))}


def name_said(said, ending):
    """What the voice says for a name: "Doctor Verma." """
    return "Doctor %s%s" % (said, ending)


def name_cache_path(who, said, ending):
    return os.path.join(NAME_CACHE, clip_name(who, name_said(said, ending), 1.0, ending, "", whole=False).replace("/", "_")
                        + ".npz")


def make_name(job):
    """Records one name in one voice, into the cache. Returns its path."""
    model_dir, who, said, ending = job
    path = name_cache_path(who, said, ending)
    if ENGINE == "turbo":
        samples, words = turbo_clip(who, name_said(said, ending), "", ending, whole=False)
    else:
        samples, words = performed(model_dir, who, name_said(said, ending), "")
    os.makedirs(NAME_CACHE, exist_ok=True)
    np.savez(path + ".tmp.npz", samples=samples, words=np.asarray(words, dtype=np.float32))
    os.replace(path + ".tmp.npz", path)
    return path


def pack_name(said, voices):
    """One name's file: everyone's recording of it one after the other, with
    silence between. Returns its clip and {who: {ending: [from, length,
    word ends]}}."""
    paths = [name_cache_path(who, said, ending) for who, ending in voices]
    digest = hashlib.sha1(json.dumps([os.path.basename(path) for path in paths] + [NAME_GAP]).encode()).hexdigest()
    clip = "names/%s.ogg" % digest[:12]
    pieces = [np.zeros(int(RATE * NAME_GAP), dtype=np.float32)]
    at = NAME_GAP
    found = {}
    for (who, ending), path in zip(voices, paths):
        with np.load(path) as data:
            samples, words = data["samples"], data["words"]
        length = len(samples) / RATE
        found.setdefault(who, {})[ending] = [round(at - NAME_LEAD, 3), round(length + NAME_LEAD + 0.03, 3),
                                             [round(float(time) + NAME_LEAD, 3) for time in words]]
        pieces += [samples, np.zeros(int(RATE * NAME_GAP), dtype=np.float32)]
        at += length + NAME_GAP
    if not os.path.exists(os.path.join(OUT, clip)):
        encode(np.concatenate(pieces), os.path.join(OUT, clip))
    return clip, found


# --- The whole cast ------------------------------------------------------------

def plan(model_dir, only):
    """Every clip to make, and the manifest lines that use them."""
    story = story_lines()
    lines = []      # (who, key, [part spec], named) where a part spec is a job or {"number": i}
    numbered = {}   # who -> numbers they need clips for
    naming = {}     # who -> how their lines end the player's name (".", "!")
    skipped = []

    def around_name(spec):
        """A text part with {called} in it, as the parts that go around a
        recorded name; None when the name can't be dropped in."""
        cut = split_called(spec[2])
        if cut is None:
            return None
        before, ending, mark, after = cut
        mood = spec[5] if len(spec) > 5 else None
        gap = MOODS.get(mood or "", MOODS[""])["gap"]
        parts = []
        if before:
            pause = PAUSES.get(before[-1], COMMA_PAUSE) * gap if before[-1] in ".?!" else COMMA_PAUSE
            parts.append(spec[:2] + (before,) + spec[3:6] + (0.0, round(pause, 3)))
        parts.append({"name": ending})
        if after:
            parts.append(spec[:2] + (after,) + spec[3:6] + (round(PAUSES.get(mark, COMMA_PAUSE) * gap, 3), 0.0))
        naming.setdefault(spec[1], set()).add(ending)
        return parts

    def named_of(specs):
        if not any(isinstance(spec, tuple) and "{called}" in spec[2] for spec in specs):
            return None
        named = []
        for spec in specs:
            if isinstance(spec, tuple) and "{called}" in spec[2]:
                around = around_name(spec)
                if around is None:
                    return None
                named += around
            else:
                named.append(spec)
        return named

    def add(who, text, mood, templated, acted=False):
        if who == PLAYER or (only and who not in only):
            return
        if who not in VOICES:
            skipped.append((who, text))
            return
        if re.search(r"\{(?!called\})[a-z]+\}", text) or not text.strip():
            skipped.append((who, text))
            return
        speed = MOOD_SPEED.get(mood, 1.0)
        split = number_parts(text) if templated and re.search(r"\d", text) else None
        if acted:
            # The whole line as it was said, numbers and all; a line with
            # numbers keeps its pieces too (below), for numbers not heard.
            specs = [(model_dir, who, text, 1.0, ".", mood)]
            lines.append((who, normalize(text), specs, named_of(specs)))
            if split is None:
                return
        if split is None:
            specs = [(model_dir, who, text, speed, ".")]
            lines.append((who, normalize(text), specs, named_of(specs)))
            return
        key, parts = split
        specs = []
        for index, part in enumerate(parts):
            if isinstance(part, dict):
                specs.append(part)
            else:
                last = index == len(parts) - 1
                specs.append((model_dir, who, part, speed, "." if last else ","))
        lines.append((who, key, specs, named_of(specs)))
        needed = numbered.setdefault(who, set())
        for value in re.findall(r"\d+", text):
            low = max(0, int(int(value) * 0.6) - 2)
            high = min(LARGEST_NUMBER, int(int(value) * 1.4) + 3)
            needed.update(range(low, high + 1))

    for who, text, mood in story:
        add(who, text, mood, False, acted=True)
    for who, text in task_lines():
        add(who, text, "", False, acted=True)
    for who, text in catalogue_lines(story):
        add(who, text, "", True, acted=True)
    for who, text in fact_lines():
        add(who, text, "", False, acted=True)
    for who, text, mood in patient_lines():
        add(who, text, mood, False, acted=True)
    unique = {}
    for line in lines:
        unique.setdefault(line[:2], line)
    lines = list(unique.values())
    numbers = {who: [(model_dir, who, str(value), 1.0, ",") for value in sorted(numbered[who])]
               for who in sorted(numbered)}
    voices = sorted((who, ending) for who, endings in naming.items() for ending in endings)
    return lines, numbers, voices, skipped


def write_jobs(jobs, keep_others=False):
    """What the checker needs for each clip of the acting voice: who says
    it, what is shown, what was performed and how. A run of only some
    characters keeps everyone else's."""
    import act_voice
    found = {}
    if keep_others and os.path.exists(JOBS_FILE):
        with open(JOBS_FILE) as file:
            found = json.load(file)
    for name, job in jobs.items():
        who, text, _speed, ending = job[1:5]
        mood = job[5] if len(job) > 5 else None
        if eleven_take(who, text, mood, *(job[6:8] if len(job) > 7 else ())):
            style, say, take = "eleven", text, 0
        else:
            style, say, take = turbo_plan(who, text, mood)
        found[name] = {"who": who, "text": text, "say": say, "style": style, "take": take,
                       "mood": mood, "piece": mood is None or len(job) > 7}
        if style != "eleven" and scene_take(who, text, mood, *(job[6:8] if len(job) > 7 else ())):
            # Checked like the acting voice's own take (it is that voice),
            # but a failing piece is dropped, not given another take.
            found[name]["scene"] = os.path.relpath(scene_take(who, text, mood), ROOT)
        elif style != "eleven" and by_full_model(who, say, mood, *(job[6:8] if len(job) > 7 else ())):
            found[name]["model"] = "full"
    os.makedirs(os.path.dirname(JOBS_FILE), exist_ok=True)
    with open(JOBS_FILE + ".tmp", "w") as file:
        json.dump(found, file)
    os.replace(JOBS_FILE + ".tmp", JOBS_FILE)


def reshaped(samples, throat, pitch):
    """The same words from a bigger or smaller person (VOICES, "shape")."""
    import parselmouth
    sound = parselmouth.Sound(np.asarray(samples, dtype=np.float64), sampling_frequency=RATE)
    made = parselmouth.praat.call(sound, "Change gender", 70, 420, throat, pitch, 1.0, 1.0)
    return np.asarray(made.values[0], dtype=np.float32)


def build_refs(model_dir, only):
    """Each character's voice sample for the acting voice to copy
    (tools/voice_refs/<who>.ogg): about twelve seconds of their own calm
    lines in their Kokoro voice, plain, with no room, phone or acting."""
    lines, _numbers, _voices, _skipped = plan(model_dir, only)
    by_who = {}
    for who, _key, specs, _named in lines:
        spec = specs[0]
        if isinstance(spec, tuple) and len(spec) == 6:
            by_who.setdefault(who, []).append((spec[2], spec[5] or ""))
    folder = os.path.join(ROOT, "tools", "voice_refs")
    os.makedirs(folder, exist_ok=True)
    for who in sorted(VOICES):
        if who == PLAYER or (only and who not in only) or who not in by_who:
            continue
        said_lines = [(text, mood) for text, mood in by_who[who] if "{" not in text and not re.search(r"\d", text)]
        said_lines = said_lines or [(text, mood) for text, mood in by_who[who] if "{" not in text]
        def rank(item):
            text, mood = item
            calm = {"": 0, "calm": 0, "focused": 1, "happy": 2}.get(mood, 3)
            return (calm, 0 if 30 <= len(text) <= 160 else 1, -len(text), text)
        said_lines.sort(key=rank)
        pieces, total = [], 0.0
        while total < 11.0 and said_lines:
            for text, _mood in said_lines:
                said = spoken(text)
                if said and said[-1] not in ".?!":
                    said += "."
                samples = trim(say(model_dir, who, said, VOICES[who]["speed"]), keep=0.03)
                if VOICES[who].get("child"):
                    samples = child(samples)
                if "shape" in VOICES[who]:
                    samples = reshaped(samples, *VOICES[who]["shape"])
                pieces += [samples, np.zeros(int(RATE * 0.3), dtype=np.float32)]
                total += len(samples) / RATE + 0.3
                if total >= 11.0:
                    break
        samples = level(np.concatenate(pieces))
        pcm = (np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes()
        path = os.path.join(folder, "%s.ogg" % who)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "6", path + ".tmp.ogg"], input=pcm, check=True)
        os.replace(path + ".tmp.ogg", path)
        print("voice sample: %s, %.1f s" % (who, total), flush=True)


def main():
    global ENGINE
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--engine", choices=("turbo", "kokoro"), default="turbo",
                        help="turbo: the acting voice (tools/act_voice.py); kokoro: the old voice")
    parser.add_argument("--model", default="", help="kokoro only: folder with kokoro-v1.0.onnx and voices-v1.0.bin")
    parser.add_argument("--jobs", type=int, default=0, help="workers side by side (turbo: 2, kokoro: every core)")
    parser.add_argument("--only", default="", help="comma list of cast ids to remake")
    parser.add_argument("--sample", nargs=2, metavar=("WHO", "TEXT"), help="write one line to sample.ogg")
    parser.add_argument("--mood", default=None, help="with --sample: act the line in this mood")
    parser.add_argument("--refs", action="store_true",
                        help="kokoro only: record each character's voice sample into tools/voice_refs")
    args = parser.parse_args()
    ENGINE = args.engine
    if ENGINE == "kokoro" and not args.model:
        parser.error("--engine kokoro needs --model")
    if args.refs and ENGINE != "kokoro":
        parser.error("--refs records the Kokoro voices: add --engine kokoro --model DIR")
    args.jobs = args.jobs or (2 if ENGINE == "turbo" else os.cpu_count() or 2)
    if args.refs:
        build_refs(args.model, set(filter(None, args.only.split(","))))
        return
    if args.sample and ENGINE == "turbo":
        who, text = args.sample
        encode(turbo_clip(who, text, args.mood or "", ".")[0], os.path.join(os.getcwd(), "sample.ogg"))
        print("wrote sample.ogg")
        return
    if args.sample:
        who, text = args.sample
        if args.mood is None:
            samples = render(args.model, who, text, 1.0)
        else:
            samples = performed(args.model, who, text, args.mood)[0]
        encode(samples, os.path.join(os.getcwd(), "sample.ogg"))
        print("wrote sample.ogg")
        return
    only = set(filter(None, args.only.split(",")))
    lines, numbers, voices, skipped = plan(args.model, only)
    jobs = {}
    for _who, _key, specs, named in lines:
        for spec in specs + (named or []):
            if isinstance(spec, tuple):
                jobs[clip_name(*spec[1:])] = spec
    for specs in numbers.values():
        for spec in specs:
            jobs[clip_name(*spec[1:])] = spec
    print("%d lines, %d clips (%d numbers), %d lines with no voice to say them" % (
        len(lines), len(jobs), sum(len(v) for v in numbers.values()), len(skipped)))
    made = {name: part for name, part in made_before().items() if name in jobs}
    # One character after another, so the voice keeps what it copies.
    # The story's people first, the hundred and fifty files after them.
    late = {text: place for place, (_who, text, _mood) in enumerate(file_lines(), 1)}
    todo = sorted((job for name, job in jobs.items() if name not in made), key=lambda job: (late.get(job[2], 0), job[1]))
    if ENGINE == "turbo":
        write_jobs(jobs, keep_others=bool(only))
    print("%d clips already made, %d to make" % (len(made), len(todo)), flush=True)
    bank = [] if only else name_bank()
    # A name already packed with every voice in it (the last manifest) is
    # kept as it is: its separate recordings live only in a cache that a new
    # computer doesn't have, and the packed file is what the game plays.
    old_names = {}
    if os.path.exists(os.path.join(OUT, "manifest.json")):
        with open(os.path.join(OUT, "manifest.json")) as file:
            old_names = json.load(file).get("names", {})

    def kept_name(keys):
        entry = old_names.get(keys[0]) if keys else None
        if not entry or not os.path.exists(os.path.join(OUT, entry["clip"])):
            return None
        if any(old_names.get(key, {}).get("clip") != entry["clip"] for key in keys):
            return None
        if any(ending not in entry["said"].get(who, {}) for who, ending in voices):
            return None
        return entry

    kept = {said: kept_name(keys) for keys, said in bank}
    names_todo = [(args.model, who, said, ending) for _keys, said in bank if not kept[said] for who, ending in voices
                  if not os.path.exists(name_cache_path(who, said, ending))]
    print("%d names kept as packed before" % sum(1 for entry in kept.values() if entry), flush=True)
    print("%d names in %d voices, %d recordings to make" % (len(bank), len(voices), len(names_todo)), flush=True)
    os.makedirs(os.path.dirname(MADE_FILE), exist_ok=True)
    # Each worker is replaced after a while: the voice model's memory creeps
    # up as it goes, and two of them share an ordinary computer's memory.
    with multiprocessing.Pool(args.jobs, maxtasksperchild=50 if ENGINE == "turbo" else None) as pool, \
            open(MADE_FILE, "a") as journal:
        for count, (name, info) in enumerate(pool.imap_unordered(make_clip, todo, chunksize=4), 1):
            made[name] = info
            journal.write(json.dumps(info) + "\n")
            journal.flush()
            if count % 100 == 0:
                print("  %d / %d" % (count, len(todo)), flush=True)
        for count, _path in enumerate(pool.imap_unordered(make_name, names_todo, chunksize=8), 1):
            if count % 500 == 0:
                print("  names %d / %d" % (count, len(names_todo)), flush=True)
    if ENGINE == "turbo" and os.path.exists(TIMINGS_FILE):
        # Where each word really ends, as the checker heard it.
        with open(TIMINGS_FILE) as file:
            timings = json.load(file)
        for name, info in made.items():
            if name in timings and len(timings[name]) == len(info["words"]):
                info["words"] = timings[name]
    manifest = {"format": 1, "lines": [], "numbers": {}, "names": {}}
    for who, key, specs, named in lines:
        parts = [spec if isinstance(spec, dict) else made[clip_name(*spec[1:])] for spec in specs]
        entry = {"who": who, "key": key, "parts": parts}
        if named:
            entry["named"] = [spec if isinstance(spec, dict) else made[clip_name(*spec[1:])] for spec in named]
        manifest["lines"].append(entry)
    for keys, said in bank:
        if kept[said]:
            for key in keys:
                manifest["names"][key] = kept[said]
            continue
        clip, found = pack_name(said, voices)
        for key in keys:
            manifest["names"][key] = {"clip": clip, "said": found}
    for who, specs in numbers.items():
        manifest["numbers"][who] = {spec[2]: made[clip_name(*spec[1:])] for spec in specs}
    if only and os.path.exists(os.path.join(OUT, "manifest.json")):
        # Keep everyone else's lines from the last full run.
        with open(os.path.join(OUT, "manifest.json")) as file:
            old = json.load(file)
        remade = {line["who"] for line in manifest["lines"]}
        manifest["lines"] = [line for line in old["lines"] if line["who"] not in remade] + manifest["lines"]
        for who, said in old.get("numbers", {}).items():
            manifest["numbers"].setdefault(who, said)
        manifest["names"] = old.get("names", {})
    manifest["lines"].sort(key=lambda line: (line["who"], line["key"]))
    with open(os.path.join(OUT, "manifest.json"), "w") as file:
        json.dump(manifest, file, separators=(",", ":"), sort_keys=True)
    # Clips no line uses any more go.
    used = {part["clip"] for line in manifest["lines"] for part in line["parts"] if "clip" in part}
    used |= {said["clip"] for numbers_of in manifest["numbers"].values() for said in numbers_of.values()}
    used |= {part["clip"] for line in manifest["lines"] for part in line.get("named", []) if "clip" in part}
    used |= {entry["clip"] for entry in manifest["names"].values()}
    removed = 0
    for folder in os.listdir(OUT):
        full = os.path.join(OUT, folder)
        if not os.path.isdir(full):
            continue
        for name in os.listdir(full):
            if name.endswith(".ogg") and "%s/%s" % (folder, name) not in used:
                for extra in ("", ".import"):
                    if os.path.exists(os.path.join(full, name + extra)):
                        os.remove(os.path.join(full, name + extra))
                removed += 1
        if not os.listdir(full):
            os.rmdir(full)
    print("manifest: %d lines; removed %d unused clips" % (len(manifest["lines"]), removed))
    for who, text in skipped[:20]:
        print("  left to the phone's voice: %s: %s" % (who, text[:80]))


if __name__ == "__main__":
    sys.exit(main())
