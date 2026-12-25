#!/usr/bin/env python3
"""Records a character's back-to-back lines as one take.

When someone says two or three lines in a row in a scene ("{called}. You're
late." then "Hm. That's fine. It means you're nervous."), a person says
them in one breath: the same pitch, the same energy, one mood carried from
the first line into the next. Made one line at a time, the acting voice
starts every line fresh, so the second line can come out higher, flatter or
in another mood, and the speaker sounds like two people taking turns
(measured: back-to-back lines differed as much as two lines picked at
random from the whole game).

So each such run of lines is performed as one passage, the way an actor
reads it, then cut back into its lines where the voice pauses between them
(the transcriber says where each line's last word ends and the next line's
first word starts; the cut is the quietest moment between). Every piece is
then put through the same checks as any clip (tools/check_voices.py): all
its words heard, nothing from the line before or after, no long silence,
the character's own voice. A run whose pieces don't all pass is performed
again with a new take, a few times; if it never passes, its lines keep
their separate takes.

The pieces are kept in tools/voice_scenes/<who>/<first 12 of the sha1 of the
line as written>.ogg, and tools/make_voices.py uses them in place of a line's
own take (like the ElevenLabs recordings in tools/voice_eleven).

Not in a run: a line with the player's name in it ({called}; it is said in
pieces around the name), lines recorded with ElevenLabs, the player's own
lines, and pools of lines the game picks one from (the radio's requests,
the canteen's greetings), which are never heard back to back.

  python3 tools/scene_takes.py --list            # the runs, nothing made
  python3 tools/scene_takes.py [--jobs 2] [--only iyer,grace] [--again]
"""

import argparse
import hashlib
import json
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import act_voice  # noqa: E402
import make_voices  # noqa: E402

ROOT = make_voices.ROOT
RATE = make_voices.RATE
SCENES = os.path.join(ROOT, "tools", "voice_scenes")
# What each run was made from and how it went, so a second run only makes
# the runs whose lines or direction changed.
LOG = os.path.join(SCENES, "takes.json")
# Lists the game picks one line from: never heard back to back.
POOLS = ("songs/requests", "life/", "inside/lines")
NOT_VOICED = ("you", "patient", "relative", "kid")
# A passage the voice reads well in one go (it can make about 40 s; long
# passages drift). A longer run is cut into passages of whole lines.
MOST_WORDS = 55
TAKES = 6
VERSION = 1


def piece_path(who, text):
    return os.path.join(SCENES, who, hashlib.sha1(text.encode()).hexdigest()[:12] + ".ogg")


def eleven(who, text):
    return os.path.exists(os.path.join(make_voices.ELEVEN, who, hashlib.sha1(text.encode()).hexdigest()[:12]
                                       + ".ogg"))


def runs():
    """[(where, [(who, text, mood)])]: every run of two or more lines one
    character says back to back, in story order."""
    found = []

    def close(where, run):
        if len(run) >= 2:
            found.append((where, list(run)))
        run.clear()

    def walk_list(items, where):
        run = []
        for item in items:
            if not isinstance(item, dict):
                continue
            if "say" in item and "text" in item:
                who, text, mood = str(item["say"]), str(item["text"]), str(item.get("mood", ""))
                if (who in NOT_VOICED or who not in make_voices.VOICES or "{" in text or eleven(who, text)
                        or (run and run[-1][0] != who)):
                    close(where, run)
                if not (who in NOT_VOICED or who not in make_voices.VOICES or "{" in text or eleven(who, text)):
                    run.append((who, text, mood))
            if "choose" in item and isinstance(item["choose"], list):
                close(where, run)
                for index, option in enumerate(item["choose"]):
                    if isinstance(option, dict):
                        for key, value in option.items():
                            walk_any(value, where + "/choose%d.%s" % (index, key))
            for key, value in item.items():
                if key == "choose" or key == "say":
                    continue
                if isinstance(value, (list, dict)):
                    close(where, run)
                    walk_any(value, where + "/" + key)
        close(where, run)

    def walk_any(node, where):
        if isinstance(node, list):
            if node and all(isinstance(x, dict) for x in node):
                walk_list(node, where)
            else:
                for index, x in enumerate(node):
                    walk_any(x, "%s/%d" % (where, index))
        elif isinstance(node, dict):
            for key, value in node.items():
                walk_any(value, where + "/" + key)

    for name in sorted(os.listdir(os.path.join(ROOT, "story"))):
        if name.endswith(".json") and name not in ("cast.json", "cases.json", "patients.json", "mistakes.json"):
            if name in ("thread_talks.json", "chase.json"):
                # Written with stand-ins: each side of the story has its own people.
                for side in ("man", "woman"):
                    walk_any(make_voices.for_side(name, side), name[:-5] + "/" + side)
                continue
            with open(os.path.join(ROOT, "story", name)) as file:
                walk_any(json.load(file), name[:-5])
    return [(where, run) for where, run in found if not where.startswith(POOLS)]


def passages():
    """[(where, who, [(text, mood)])], each a run or a stretch of a long
    one, every line in at most one passage (a line said in two runs is made
    with the first)."""
    claimed = set()
    out = []
    for where, run in runs():
        stretch = []
        for who, text, mood in run + [(None, "", "")]:
            if who and (who, text) in claimed:
                who = None
            words = sum(len(act_voice.words_of(act_voice.plan_line(w, t, m)[1]).split()) for w, t, m in stretch)
            if who is None or (stretch and words + len(text.split()) > MOST_WORDS):
                if len(stretch) >= 2:
                    out.append((where, stretch[0][0], [(t, m) for _w, t, m in stretch]))
                    claimed.update((w, t) for w, t, _m in stretch)
                stretch = []
            if who is not None:
                stretch.append((who, text, mood))
    return out


def plan(who, lines):
    """(style, performance, [line performances]) for a passage: it is read in
    the style most of its words are directed in, each line as directed."""
    weights = {}
    says = []
    for text, mood in lines:
        style, say, _take = act_voice.plan_line(who, text, mood)
        weights[style] = weights.get(style, 0) + len(act_voice.words_of(say).split())
        say = say.strip()
        if say and say[-1] not in ".?!,;:]":
            say += "."
        says.append(say)
    style = max(sorted(weights), key=lambda name: weights[name])
    return style, " ".join(says), says


def digest(who, lines, take):
    style, said, _says = plan(who, lines)
    full = who in act_voice.FULL
    return hashlib.sha1(json.dumps([VERSION, who, act_voice.ref_digest(who), style, act_voice.said_text(said),
                                    full, take]).encode()).hexdigest()[:16]


def perform(who, lines, take):
    style, said, _says = plan(who, lines)
    if who in act_voice.FULL:
        return act_voice.act_full(who, said, style, take)
    return act_voice.act(who, said, style, take)


def frames_db(samples, size=0.01):
    frame = int(RATE * size)
    count = len(samples) // frame
    rms = np.sqrt(np.mean(samples[:count * frame].reshape(count, frame) ** 2, axis=1)) + 1e-7
    return 20 * np.log10(rms)


def cut_points(samples, says):
    """Where the take is cut between its lines (seconds), or None when the
    transcriber can't say where one line ends and the next begins."""
    import check_voices
    at16 = np.interp(np.arange(0, len(samples), RATE / 16000), np.arange(len(samples)), samples).astype(np.float32)
    heard_words, _text = check_voices.hear(at16)
    heard = [word for word, _start, _end in heard_words]
    expected, owner = [], []
    for index, say in enumerate(says):
        words = check_voices.norm_words(act_voice.words_of(say).replace("{called}", "Doctor"))
        expected += words
        owner += [index] * len(words)
    _found, _more, pairs = check_voices.word_match(expected, heard, check_voices.everyday(" ".join(says)))
    by_line = {}
    for i, j in sorted(pairs):
        by_line.setdefault(owner[i], []).append((i, j))
    db = frames_db(samples)
    cuts = []
    for index in range(len(says) - 1):
        mine, theirs = by_line.get(index), by_line.get(index + 1)
        if not mine or not theirs:
            return None
        last_i, last_j = mine[-1]
        first_i, first_j = theirs[0]
        # The line's last word and the next one's first must be heard (one
        # word of slack at each side), or the cut is a guess.
        line_end = max(i for i, o in enumerate(owner) if o == index)
        line_start = min(i for i, o in enumerate(owner) if o == index + 1)
        if line_end - last_i > 1 or first_i - line_start > 1 or first_j <= last_j:
            return None
        end, start = heard_words[last_j][2], heard_words[first_j][1]
        low = max(0.0, min(end, start) - 0.12)
        high = min(len(samples) / RATE, max(end, start) + 0.12)
        window = db[int(low * 100):int(high * 100) + 1]
        if len(window) == 0:
            return None
        quiet = window <= window.min() + 6
        best, best_len, run_at, run_len = int(np.argmin(window)), 0, 0, 0
        for k, q in enumerate(quiet):
            if q:
                if run_len == 0:
                    run_at = k
                run_len += 1
                if run_len > best_len:
                    best, best_len = run_at + run_len // 2, run_len
            else:
                run_len = 0
        cuts.append(low + best / 100)
    return cuts


def finished(samples, who, text):
    """A piece as make_voices.turbo_clip makes a recorded take."""
    samples = make_voices.trim(samples, keep=0.04)
    if "..." not in text:
        samples = make_voices.close_gaps(samples)
    samples = make_voices.phone(samples) if make_voices.VOICES[who].get("phone") else make_voices.room(samples)
    return make_voices.level(samples)


def fade(samples, at_start=True, at_end=True):
    size = min(len(samples) // 4, int(RATE * 0.008))
    out = samples.copy()
    if size > 0:
        if at_start:
            out[:size] *= np.linspace(0, 1, size, dtype=np.float32)
        if at_end:
            out[-size:] *= np.linspace(1, 0, size, dtype=np.float32)
    return out


def make(job):
    """Performs one passage until every piece passes. Returns its log entry."""
    import tempfile
    import check_voices
    where, who, lines, tried_from = job
    style, said, says = plan(who, lines)
    tried = []
    for take in range(tried_from, tried_from + TAKES):
        samples = perform(who, lines, take)
        cuts = cut_points(samples, says)
        if cuts is None:
            tried.append({"take": take, "why": ["couldn't tell where the lines meet"]})
            continue
        edges = [0] + [int(c * RATE) for c in cuts] + [len(samples)]
        pieces, results = [], []
        for index, (text, mood) in enumerate(lines):
            raw = fade(samples[edges[index]:edges[index + 1]], index > 0, index < len(lines) - 1)
            done = finished(raw, who, text)
            with tempfile.NamedTemporaryFile(suffix=".ogg", delete=False) as handle:
                path = handle.name
            make_voices.encode(done, path)
            line_style, say, _t = act_voice.plan_line(who, text, mood)
            result = check_voices.check(path, {"who": who, "text": text, "say": say, "style": line_style})
            os.unlink(path)
            pieces.append(raw)
            results.append(result)
        if all(result["ok"] for result in results):
            for (text, _mood), raw in zip(lines, pieces):
                path = piece_path(who, text)
                os.makedirs(os.path.dirname(path), exist_ok=True)
                pcm = (np.clip(raw, -1, 1) * 32767).astype("<i2").tobytes()
                import subprocess
                subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                                "-c:a", "libvorbis", "-q:a", "5", path + ".tmp.ogg"], input=pcm, check=True)
                os.replace(path + ".tmp.ogg", path)
            return {"where": where, "who": who, "lines": [t for t, _m in lines], "style": style, "take": take,
                    "digest": digest(who, lines, take), "ok": True, "tried": tried,
                    "heard": [r["heard"] for r in results]}
        tried.append({"take": take, "why": [w for r in results for w in r["why"]]})
    return {"where": where, "who": who, "lines": [t for t, _m in lines], "style": style, "ok": False,
            "tried": tried}


def worker_init():
    os.environ.setdefault("VOICE_THREADS", "2")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--only", default="")
    parser.add_argument("--again", action="store_true", help="remake passages that failed before")
    args = parser.parse_args()
    only = set(filter(None, args.only.split(",")))
    found = [p for p in passages() if not only or p[1] in only]
    if args.list:
        for where, who, lines in found:
            print("%s  %s (%s)" % (where, who, plan(who, lines)[0]))
            for text, mood in lines:
                print("    %s" % text)
        print("%d passages, %d lines" % (len(found), sum(len(p[2]) for p in found)))
        return 0
    log = {}
    if os.path.exists(LOG):
        with open(LOG) as file:
            log = json.load(file)
    todo = []
    for where, who, lines in found:
        key = "%s\t%s" % (who, lines[0][0])
        before = log.get(key)
        if before and before.get("ok") and before.get("digest") == digest(who, lines, before["take"]) and all(
                os.path.exists(piece_path(who, t)) for t, _m in lines):
            continue
        if before and not before.get("ok") and not args.again and before.get("lines") == [t for t, _m in lines]:
            continue
        start = (max(t["take"] for t in before["tried"]) + 1) if before and before.get("tried") else 0
        todo.append((where, who, lines, start))
    print("%d passages to make (%d lines)" % (len(todo), sum(len(t[2]) for t in todo)), flush=True)
    from multiprocessing import get_context
    done = 0
    with get_context("spawn").Pool(args.jobs, initializer=worker_init) as pool:
        for entry in pool.imap_unordered(make, todo):
            done += 1
            log["%s\t%s" % (entry["who"], entry["lines"][0])] = entry
            os.makedirs(SCENES, exist_ok=True)
            with open(LOG + ".tmp", "w") as file:
                json.dump(dict(sorted(log.items())), file, indent=1, ensure_ascii=False)
            os.replace(LOG + ".tmp", LOG)
            print("%d/%d %s %s %s" % (done, len(todo), "ok" if entry["ok"] else "FAILED", entry["who"],
                                      entry["lines"][0][:50]), flush=True)
    failed = [e for e in log.values() if not e.get("ok")]
    print("%d passages made, %d never passed" % (sum(1 for e in log.values() if e.get("ok")), len(failed)))
    for entry in failed:
        print("  FAILED %s: %s | %s" % (entry["who"], entry["lines"][0][:60],
                                         "; ".join(entry["tried"][-1]["why"]) if entry["tried"] else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
