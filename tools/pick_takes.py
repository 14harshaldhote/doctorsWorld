"""Livelier takes for characters whose lines all share one tune.

The acting voice can land many lines of a character on the same melody,
which is what makes a voice sound like a machine even when each line is
fine on its own. For each character this measures the tune of every whole
line (four words or more) and how alike it is to the rest of their lines,
then for the most alike lines it makes a few more takes of the same
direction and keeps the take least like the rest, if it is no flatter and
passes everything tools/check_voices.py checks (a livelier take with a
wrong word is no better).

A kept take is written to tools/voice_takes.json as take 11 or more and
straight into assets/voices (journalled, so the next make_voices.py run
counts it as made). Run make_voices.py and check_voices.py after it.

  python3 tools/pick_takes.py tom,priya [--frac 0.4] [--extra 3] [--dry]

Needs what make_voices.py and check_voices.py need.
"""

import argparse
import fcntl
import json
import os
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import act_voice  # noqa: E402
import check_voices  # noqa: E402
import make_voices as mv  # noqa: E402

RATE = mv.RATE
# Takes picked here start above any the checker hands out, so the two never
# collide.
FIRST = 10


def tune(samples):
    """(the line's pitch shape at 40 points, in semitones; its spread)."""
    import parselmouth
    pitch = parselmouth.Sound(samples.astype(np.float64), RATE).to_pitch(
        time_step=0.01, pitch_floor=65, pitch_ceiling=600).selected_array["frequency"]
    voiced = pitch[pitch > 0]
    if len(voiced) < 40:
        return None
    semitones = 12 * np.log2(voiced / np.median(voiced))
    return np.interp(np.linspace(0, len(semitones) - 1, 40), np.arange(len(semitones)), semitones), float(np.std(semitones))


def alike(shape, others):
    return float(np.mean([np.corrcoef(shape, other)[0, 1] for other in others])) if others else 0.0


def perform(who, text, mood, take):
    """One take of a whole line, made exactly as make_voices.py makes it."""
    style, say, _ = act_voice.plan_line(who, text, mood)
    perform = say.strip()
    if perform and perform[-1] not in ".?!,;:]":
        perform += "."
    acting = act_voice.act_full if mv.by_full_model(who, say, mood) else act_voice.act
    samples = mv.trim(acting(who, perform, style, take), keep=0.04)
    if "..." not in say:
        samples = mv.close_gaps(samples)
    samples = mv.phone(samples) if mv.VOICES[who].get("phone") else mv.room(samples)
    return mv.level(samples), style, say


def passes(samples, job):
    """Whether a take passes the checker (words, glitches, voice, tune)."""
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "take.ogg")
        mv.encode(samples, path)
        return check_voices.check(path, job)["ok"]


def keep(who, text, take):
    """Notes a kept take, so make_voices.py makes the line with it."""
    key = "%s\t%s" % (who, text)
    # Two of these may run side by side: merge into the file as it is now.
    with open(act_voice.TAKES + ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        with open(act_voice.TAKES) as file:
            current = json.load(file)
        current[key] = take
        with open(act_voice.TAKES + ".tmp", "w") as file:
            json.dump(dict(sorted(current.items())), file, indent=0, ensure_ascii=False)
        os.replace(act_voice.TAKES + ".tmp", act_voice.TAKES)
        act_voice.takes()[key] = take
        fcntl.flock(lock, fcntl.LOCK_UN)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("who", help="comma list of cast ids")
    parser.add_argument("--frac", type=float, default=0.4, help="share of a character's lines to try again")
    parser.add_argument("--extra", type=int, default=3, help="takes tried for each of those lines")
    parser.add_argument("--min", type=float, default=0.10, help="only lines at least this alike to the rest")
    parser.add_argument("--dry", action="store_true", help="only measure and say what would be tried")
    args = parser.parse_args()
    with open(mv.JOBS_FILE) as file:
        jobs = json.load(file)
    for who in args.who.split(","):
        lines = []
        for name, job in jobs.items():
            if job["who"] != who or job.get("piece") or job.get("style") == "eleven" or job.get("mood") is None:
                continue
            path = os.path.join(mv.OUT, name)
            if len(act_voice.words_of(job["say"]).split()) < 4 or not os.path.exists(path):
                continue
            if name != mv.clip_name(who, job["text"], 1.0, ".", job["mood"]):
                continue  # made before a change: the next make_voices.py run remakes it
            measured = tune(mv.decode_take(path))
            if measured:
                lines.append({"text": job["text"], "mood": job["mood"], "shape": measured[0], "sd": measured[1]})
        shapes = [line["shape"] for line in lines]
        for index, line in enumerate(lines):
            line["alike"] = alike(line["shape"], shapes[:index] + shapes[index + 1:])
        before = float(np.mean([line["alike"] for line in lines])) if lines else float("nan")
        todo = sorted((line for line in lines if line["alike"] >= args.min), key=lambda line: -line["alike"])
        todo = todo[:max(1, int(len(lines) * args.frac))]
        print("%s: %d lines, alike %.3f, %d to try again" % (who, len(lines), before, len(todo)), flush=True)
        if args.dry:
            continue
        kept = 0
        for count, line in enumerate(todo, 1):
            first = int(act_voice.takes().get("%s\t%s" % (who, line["text"]), 0))
            others = [other["shape"] for other in lines if other is not line]
            best = None
            for extra in range(1, args.extra + 1):
                take = max(first, FIRST) + extra
                samples, style, say = perform(who, line["text"], line["mood"], take)
                measured = tune(samples)
                if not measured:
                    continue
                score = alike(measured[0], others)
                if score < (best or (line["alike"] - 0.05,))[0] and measured[1] >= line["sd"] * 0.85:
                    job = {"who": who, "text": line["text"], "say": say, "style": style, "mood": line["mood"]}
                    if passes(samples, job):
                        best = (score, take, samples, say, measured)
            if best:
                score, take, samples, say, measured = best
                keep(who, line["text"], take)
                name = mv.clip_name(who, line["text"], 1.0, ".", line["mood"])
                mv.encode(samples, os.path.join(mv.OUT, name))
                length = round(len(samples) / RATE, 3)
                info = {"clip": name, "length": length,
                        "words": mv.word_times(act_voice.words_of(say).replace("{called}", "Doctor"), length)}
                with open(mv.MADE_FILE, "a") as journal:
                    fcntl.flock(journal, fcntl.LOCK_EX)
                    journal.write(json.dumps(info) + "\n")
                    fcntl.flock(journal, fcntl.LOCK_UN)
                line["shape"], line["alike"] = measured[0], score
                kept += 1
            print("  %d/%d %s %.2f take %s | %s" % (count, len(todo), who, line["alike"],
                                                   best[1] if best else "-", line["text"][:60]), flush=True)
        after = float(np.mean([alike(line["shape"], [other["shape"] for other in lines if other is not line])
                               for line in lines])) if lines else float("nan")
        print("%s: alike %.3f -> %.3f, %d of %d tried lines kept a new take" % (who, before, after, kept, len(todo)),
              flush=True)


if __name__ == "__main__":
    sys.exit(main())
