"""farm.py WORKER WORKERS : records one share of trial/work.json, each clip
taken again until it passes its checks. Everything goes to /tmp/out."""
import json, os, shutil, sys, time, traceback
ROOT = os.getcwd()
sys.path.insert(0, os.path.join(ROOT, "tools"))
os.environ.setdefault("VOICE_THREADS", "2")
import act_voice, check_voices, make_voices, scene_takes
make_voices.ENGINE = "turbo"
OUT = "/tmp/out"
me, workers = int(sys.argv[1]), int(sys.argv[2])
work = json.load(open(os.path.join(ROOT, "trial", "work.json")))
END = time.time() + 60 * float(os.environ.get("MINUTES", "60"))
os.makedirs(OUT, exist_ok=True)
rows = open("%s/rows_%02d.jsonl" % (OUT, me), "a")
# Every part of the checks is tried first, on a recording the game already
# has: a missing piece stops the worker at once.
_known = json.load(open(make_voices.JOBS_FILE))
_name = next(n for n in sorted(_known) if _known[n].get("text", "").count(" ") > 6 and os.path.exists(os.path.join(make_voices.OUT, n)))
print("check of a known clip:", check_voices.check(os.path.join(make_voices.OUT, _name), _known[_name]).get("ok"), flush=True)


def note(kind, **what):
    rows.write(json.dumps(dict(what, kind=kind), ensure_ascii=False) + "\n")
    rows.flush()


full = [c for c in work["clips"] if c["job"]["who"] in act_voice.FULL]
rest = [c for c in work["clips"] if c["job"]["who"] not in act_voice.FULL]
if me >= workers:
    # The slow voice has workers of its own.
    scenes, clips = [], full[me - workers::4]
else:
    scenes, clips = work["scenes"][me::workers], rest[me::workers]
print("worker", me, len(scenes), "passages", len(clips), "clips", flush=True)
for where, who, lines, start in scenes:
    try:
        entry = scene_takes.make((where, who, [tuple(l) for l in lines], start))
        note("scene", entry=entry)
        for text in entry["lines"]:
            path = scene_takes.piece_path(who, text)
            if entry["ok"]:
                target = os.path.join(OUT, os.path.relpath(path, ROOT))
                os.makedirs(os.path.dirname(target), exist_ok=True)
                shutil.copy(path, target)
        if not entry["ok"]:
            # Its lines are made one by one instead.
            for text, mood in lines:
                style, say, take = act_voice.plan_line(who, text, mood)
                clips.insert(0, {"spec": ["", who, text, 1.0, ".", mood], "take": take, "alone": True,
                                 "job": {"who": who, "text": text, "say": say, "style": style, "mood": mood, "piece": False}})
        print("passage", "ok" if entry["ok"] else "FAILED", who, flush=True)
    except Exception:
        traceback.print_exc()
for clip in clips:
    if time.time() > END:
        note("left", name=clip.get("name"), who=clip["job"]["who"], text=clip["job"]["text"])
        continue
    spec, job = tuple(clip["spec"]), clip["job"]
    key = "%s\t%s" % (job["who"], job["text"])
    tries = []
    try:
        for take in range(clip["take"], check_voices.MAX_TAKES):
            act_voice.takes()[key] = take
            name, part = make_voices.make_clip(spec)
            path = os.path.join(make_voices.OUT, name)
            result = check_voices.check(path, dict(job, take=take))
            ends = result.pop("ends", None)
            tries.append({"take": take, "name": name, "part": part, "result": result, "ends": ends})
            if result["ok"]:
                break
        for one in tries[-1:] if tries and tries[-1]["result"]["ok"] else tries:
            target = os.path.join(OUT, "assets/voices", one["name"])
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copy(os.path.join(make_voices.OUT, one["name"]), target)
        note("clip", key=key, spec=list(spec), tries=tries, alone=clip.get("alone", False))
        print("clip", "ok" if tries and tries[-1]["result"]["ok"] else "STUCK", len(tries), key[:60], flush=True)
    except Exception:
        traceback.print_exc()
        note("broke", key=key)
rows.close()
print("DONE", flush=True)
