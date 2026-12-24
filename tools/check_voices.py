"""Listens to every clip the acting voice made (by machine) and fails the
ones that would sound wrong in the game, so they can be made again.

For each clip, from what make_voices.py noted about it:

  * words: the clip is transcribed (Whisper, small English model) and the
    words heard must be the line's words (a name heard a little differently,
    "Iyer" as "Ayer", still counts: names are compared by their sound);
  * glitches: no long silence or noise before, after or inside the words
    (except where the line has a sigh or a trailing "..."), and a believable
    pace;
  * the same voice: it must sound like the character's own voice sample
    (tools/voice_refs), not drift into someone else;
  * the tune: a line must not come out flat. Every line moves (no robot
    monotone), and a lively or mocking line moves a lot.

It also writes where each word really ends, for the subtitles and the mouth.

  python3 tools/check_voices.py [--only iyer,tom] [--retake]

--retake gives every failed clip its next take (tools/voice_takes.json), so
the next make_voices.py run makes it again with a different performance; a
line that has failed MAX_TAKES times is listed for a person to look at.
Needs:  pip install faster-whisper praat-parselmouth chatterbox-tts
"""

import argparse
import difflib
import json
import os
import re
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import act_voice  # noqa: E402
import make_voices  # noqa: E402

CHECKS_FILE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "voice_checks.json")
# Lines whose every take the transcriber mishears the same way though the
# words are said right ("Lifted" always comes back "life did"), each
# listened to again by hand: "who<TAB>line" -> what it hears.
HEARD_OK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "voice_heard_ok.json")
NAME_CHECKS_FILE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "voice_name_checks.json")
MAX_TAKES = 5
# How far a line's tune must move (semitones between its low and high
# points) for a line of LONG seconds or more: any line, and a lively one.
LONG = 1.5
MOVES_AT_LEAST = 3.5
LIVELY_MOVES_AT_LEAST = 6.0
LIVELY = ("lively", "mock")
# How close to the character's own voice (voice-encoder likeness, 0 to 1).
SAME_VOICE = 0.6
# Seconds of nothing allowed before, after and between the words.
LEAD, TAIL, GAP = 1.0, 1.2, 1.6
# Quiet put before a clip for the transcriber (see hear).
PAD = 0.6
SAME = {"mom": "mum", "mommy": "mummy", "ok": "okay", "theater": "theatre", "color": "colour", "favorite": "favourite",
        "gray": "grey", "center": "centre", "liter": "litre", "milliliters": "millilitres", "doctor's": "doctors",
        "alright": "all right", "hmm": "hm", "mm": "hm", "mmm": "hm", "hmph": "hm", "mmh": "hm", "mhm": "hm",
        "ohh": "oh", "ooh": "oh", "aah": "ah", "ahh": "ah", "shh": "shush", "shhh": "shush", "percent": "per cent",
        # Titles the transcriber writes without their full stop.
        "mr": "mister", "mrs": "missus", "ms": "miz", "dr": "doctor",
        # Numbers said alone sound like these, and the transcriber can't tell.
        "too": "two", "to": "two", "for": "four", "won": "one", "ate": "eight",
        # British spellings it writes the American way, and words that sound the same.
        "learnt": "learned", "spelt": "spelled", "burnt": "burned", "dreamt": "dreamed", "spoilt": "spoiled",
        "cellar": "seller", "t": "tea", "write": "right", "tire": "tyre"}
# Sounds rather than words: a listener hears them, but the transcriber often
# leaves them out or writes one where a sigh or a groan was, so they may be
# missing or extra.
SOUNDS = {"hm", "oh", "ah", "uh", "um", "huh", "ow", "ugh", "phew",
          # A tag on the end of a sentence ("Always look, na."), which it hears as "now".
          "na"}


ORDINALS = {1: "first", 2: "second", 3: "third", 4: "fourth", 5: "fifth", 6: "sixth", 7: "seventh", 8: "eighth",
            9: "ninth", 10: "tenth", 11: "eleventh", 12: "twelfth", 13: "thirteenth", 14: "fourteenth",
            15: "fifteenth", 20: "twentieth", 21: "twenty first", 30: "thirtieth"}


def norm_words(text, said_as="reading"):
    """Words to compare: lower case, numbers and titles in words, no marks."""
    text = text.lower().replace("{called}", "doctor")
    text = re.sub(r"\bdr\.", "doctor", text)
    text = re.sub(r"\bmrs\.", "missus", text)
    text = re.sub(r"\bmr\.", "mister", text)
    text = re.sub(r"\bms\.", "miz", text)
    text = re.sub(r"\b(\d+)(st|nd|rd|th)\b", lambda match: ORDINALS.get(int(match.group(1)), match.group(1)), text)
    if said_as == "clock":
        # A time the transcriber wrote as 4.15, 6:45 or 645.
        text = re.sub(r"\b(\d{1,2})[.:]?(\d\d)\b", lambda match: match.group(1) + " " + (
            match.group(2) if match.group(2) != "00" else "") if int(match.group(2)) >= 10 or
            match.group(2) == "00" else match.group(1) + " oh " + match.group(2)[1], text)
    text = act_voice.spoken_numbers(text, act_voice.SAID_AS.get(said_as, act_voice.SAID_AS["reading"]))
    text = re.sub(r"\ba (hundred|thousand)\b", r"one \1", text)
    text = text.replace("-", " ").replace("'", "").replace("’", "")
    words = re.sub(r"[^a-z ]+", " ", text).split()
    out = []
    for word in words:
        out += SAME.get(word, word).split()
    return out


def sound(word):
    """A word as a rough sound skeleton, so a name heard a little
    differently (Iyer, Ayer; Khan, Kahn) still matches."""
    word = word.lower()
    for a, b in (("ph", "f"), ("bh", "b"), ("dh", "d"), ("th", "t"), ("kh", "k"), ("gh", "g"), ("sh", "s"),
                 ("ch", "c"), ("ck", "k"), ("q", "k"), ("c", "k"), ("z", "s"), ("w", "v"), ("x", "ks"),
                 ("y", "i")):
        word = word.replace(a, b)
    word = re.sub(r"([a-z])\1+", r"\1", word)
    return word[:1] + re.sub(r"[aeiou]", "", word[1:])


_dictionary = None
_names = set()
# Every word written in lower case somewhere: "The" or "Ward" at the start of
# a sentence is no name.
_lower = set()


def everyday(shown):
    """The words of a line that are everyday English (in the CMU pronouncing
    dictionary, and not a name in this line): these must be heard as
    spelt, near enough, not merely sound alike, so a garbled word
    ("Escalpola" for "Scalpel") fails."""
    global _dictionary, _names
    if _dictionary is None:
        import cmudict
        _dictionary = set(cmudict.words())
        # A name is a word written with a capital in the middle of a
        # sentence, in any line of the game.
        _names = set()
        texts = [job.get("text", "") for job in load(make_voices.JOBS_FILE).values()]
        for text in texts:
            _lower.update(re.findall(r"(?<![\w'])[a-z][a-z']*", text.replace("’", "'")))
            for match in re.finditer(r"(?<=[a-z0-9,;:]\s)([A-Z][a-z']+)", text):
                _names.update(norm_words(match.group(1)))
            for match in TITLED.finditer(text):
                _names.update(norm_words(match.group(1)))
    return {w for w in norm_words(shown) if w in _dictionary and w not in _names}


TITLED = re.compile(r"\b(?:Mr|Mrs|Ms|Dr)\.? ([A-Z][a-z']+)")


def names_in(shown):
    """The names in a line, as written (for the transcriber to listen for)."""
    everyday(shown)
    found = []
    for match in re.finditer(r"[A-Z][a-z]+(?:'[a-z]+)?", shown.replace("’", "'")):
        word = match.group(0)
        if word.endswith("'s"):
            word = word[:-2]
        if word in ("Mr", "Mrs", "Ms", "Dr", "Doctor") or word.lower() in _lower or \
                word.lower() in _dictionary and word.lower() not in _names:
            continue
        if any(w in _names or w not in _dictionary for w in norm_words(word)) and word not in found:
            found.append(word)
    return found


def word_match(expected, heard, strict=()):
    """How many expected words were heard (names by sound), and how many
    extra words were heard. Returns (matched, extra, pairs) with pairs
    [(expected index, heard index)]. Words in strict are compared by their
    letters, the rest by their sound."""
    matcher = difflib.SequenceMatcher(None, expected, heard, autojunk=False)
    pairs = []
    extra = 0
    for tag, i1, i2, j1, j2 in matcher.get_opcodes():
        if tag == "equal":
            pairs += [(i1 + k, j1 + k) for k in range(i2 - i1)]
        elif tag in ("replace", "delete", "insert"):
            # Words said a little differently: compare their sounds, joined
            # (a name heard as two words, "Kul Karni"). Everyday words alone
            # go by their letters; with a name or a drug among them
            # ("co-amoxiclav", heard "Coa Moxie Club") by their sounds.
            if all(w in strict for w in expected[i1:i2]):
                a, b, enough = "".join(expected[i1:i2]), "".join(heard[j1:j2]), 0.8
            else:
                a = "".join(sound(w) for w in expected[i1:i2])
                b = "".join(sound(w) for w in heard[j1:j2])
                enough = 0.7
            if a and b and difflib.SequenceMatcher(None, a, b).ratio() >= enough:
                for k in range(i2 - i1):
                    pairs.append((i1 + k, min(j2 - 1, j1 + k)))
            else:
                extra += sum(1 for w in heard[j1:j2] if w not in SOUNDS)
    found = {i for i, _ in pairs}
    found |= {i for i, w in enumerate(expected) if w in SOUNDS}
    return len(found), extra, pairs


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", "16000", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


_whisper = None
_encoder = None
_refs = {}


def whisper():
    global _whisper
    if _whisper is None:
        from faster_whisper import WhisperModel
        _whisper = WhisperModel("small.en", device="cpu", compute_type="int8", cpu_threads=4)
    return _whisper


def encoder():
    global _encoder
    if _encoder is None:
        import glob
        from chatterbox.models.voice_encoder import VoiceEncoder
        from safetensors.torch import load_file
        from huggingface_hub import snapshot_download
        folder = snapshot_download("ResembleAI/chatterbox-turbo", allow_patterns=["ve.safetensors"])
        _encoder = VoiceEncoder()
        _encoder.load_state_dict(load_file(glob.glob(os.path.join(folder, "ve.safetensors"))[0]))
        _encoder.eval()
    return _encoder


def likeness(samples):
    vector = encoder().embeds_from_wavs([samples], sample_rate=16000)[0]
    return vector / (np.linalg.norm(vector) + 1e-9)


def ref_likeness(who):
    """The character's own voice sample, through the same room or phone."""
    if who not in _refs:
        samples = decode(act_voice.ref_file(who))
        at24 = np.interp(np.arange(0, len(samples), 16000 / 24000), np.arange(len(samples)), samples)
        at24 = at24.astype(np.float32)
        made = make_voices.phone(at24) if make_voices.VOICES[who].get("phone") else make_voices.room(at24)
        _refs[who] = likeness(np.interp(np.arange(0, len(made), 1.5), np.arange(len(made)), made).astype(np.float32))
    return _refs[who]


def tune_range(samples):
    """Semitones between the 5th and 95th percentile of the voiced pitch."""
    import parselmouth
    pitch = parselmouth.Sound(samples.astype(np.float64), 16000).to_pitch(time_step=0.01, pitch_floor=65,
                                                                         pitch_ceiling=600)
    heard = pitch.selected_array["frequency"]
    heard = heard[heard > 0]
    if len(heard) < 8:
        return None
    tones = 12 * np.log2(heard / np.median(heard))
    return float(np.percentile(tones, 95) - np.percentile(tones, 5))


def word_ends(shown, heard_words, length):
    """Where each shown word ends (as make_voices.word_times counts them),
    from the heard words; words not heard are placed between their
    neighbours."""
    tokens = shown.split()
    owner, flat = [], []
    for index, token in enumerate(tokens):
        for word in norm_words(token):
            owner.append(index)
            flat.append(word)
    heard = [w for w, _s, _e in heard_words]
    _matched, _extra, pairs = word_match(flat, heard)
    ends = [None] * len(tokens)
    for i, j in pairs:
        ends[owner[i]] = max(ends[owner[i]] or 0.0, heard_words[j][2])
    known = [(i, t) for i, t in enumerate(ends) if t is not None]
    if not known:
        return None
    out = []
    for index in range(len(tokens)):
        if ends[index] is not None:
            out.append(ends[index])
            continue
        before = [(i, t) for i, t in known if i < index]
        after = [(i, t) for i, t in known if i > index]
        if before and after:
            (i0, t0), (i1, t1) = before[-1], after[0]
            out.append(t0 + (t1 - t0) * (index - i0) / (i1 - i0))
        elif before:
            out.append(min(length, before[-1][1] + 0.25 * (index - before[-1][0])))
        else:
            out.append(max(0.05, after[0][1] * (index + 1) / (after[0][0] + 1)))
    for index in range(1, len(out)):
        out[index] = max(out[index], out[index - 1] + 0.01)
    return [round(min(t, length), 3) for t in out]


def judge_words(shown, text):
    """What is wrong with the words heard (a list, empty when they're right).
    Figures the transcriber wrote are read each way they could be said, and
    the closest is taken."""
    expected = norm_words(shown)
    best = None
    for said_as in (list(act_voice.SAID_AS) + ["clock"] if re.search(r"\d", text) else ["reading"]):
        found, more, pairs = word_match(expected, norm_words(text, said_as), everyday(shown))
        if best is None or found - more > best[0] - best[1]:
            best = (found, more, pairs)
    matched, extra, pairs = best
    # Every name must be there: a line can lose one ordinary word in ten to
    # the transcriber, but "Mr. Chill" for Mr. Chopra is the voice's fault.
    names = set(norm_words(" ".join(names_in(shown))))
    heard_at = {i for i, _j in pairs} | {i for i, w in enumerate(expected) if w in SOUNDS}
    lost = sorted({w for i, w in enumerate(expected) if w in names and i not in heard_at})
    if re.fullmatch(r"[\d\s.,!?]+", shown) and re.sub(r"\D", "", text) == re.sub(r"\D", "", shown):
        # A number on its own, written by the transcriber as figures in its
        # own way ("1.36" for one thirty-six): the figures are what count.
        matched, extra = len(expected), 0
    need = len(expected) if len(expected) <= 3 else int(np.ceil(len(expected) * 0.9))
    why = []
    if matched < need:
        why.append("words: heard %r" % text)
    if extra > max(1, len(expected) // 6):
        why.append("extra words: heard %r" % text)
    if lost and matched >= need:
        why.append("names: %s not heard in %r" % (", ".join(lost), text))
    return why


def heard_ok(job, text):
    """Whether this is the mishearing already listened to and passed for
    the line (see HEARD_OK)."""
    accepted = load(HEARD_OK).get("%s\t%s" % (job.get("who"), job.get("text")))
    return accepted is not None and norm_words(accepted) == norm_words(text)


def hear(samples, names=()):
    """([(word, start, end)], [text]) for a clip. The transcriber misses a
    short word said in the very first instant ("Fixed. It took a while."
    comes back without "Fixed"), so it is given a moment of quiet first, as
    a listener would have, and the times are measured from the clip's start."""
    padded = np.concatenate([np.zeros(int(PAD * 16000), dtype=np.float32), samples])
    # Names can be given to it: it doesn't know Hegde or Chawla, and writes
    # Hector and Charla however well they are said. (A word it is given at
    # the very start it may take as already said, so a line is always heard
    # unprompted first.)
    segments, _info = whisper().transcribe(padded, beam_size=5, language="en", condition_on_previous_text=False,
                                           vad_filter=False, word_timestamps=True,
                                           hotwords=" ".join(names) or None)
    heard_words, text = [], []
    for segment in segments:
        text.append(segment.text.strip())
        for word in segment.words or []:
            for piece in norm_words(word.word):
                heard_words.append((piece, max(0.0, word.start - PAD), max(0.0, word.end - PAD)))
    return heard_words, text


def check(path, job):
    """{"ok": bool, "why": [...], ...} for one clip."""
    samples = decode(path)
    length = len(samples) / 16000
    shown = act_voice.words_of(job["say"]).replace("{called}", "Doctor")
    expected = norm_words(shown)
    heard_words, text = hear(samples)
    why = judge_words(shown, " ".join(text))
    names = names_in(shown)
    if why and names:
        # Heard again told the names: if the words are right that way, the
        # names were said right and only spelt wrong ("Hector" for Hegde).
        # Told only the names, it never invents the rest of the line.
        again, text_again = hear(samples, names)
        why_again = judge_words(shown, " ".join(text_again))
        if len(why_again) < len(why):
            heard_words, text, why = again, text_again, why_again
    listened = bool(why) and heard_ok(job, " ".join(text))
    if listened:
        why = []
    say = job["say"].strip()
    if heard_words and not listened:
        # (A line listened to and passed was also heard where its words
        # start and stop: what is missed is said, only not caught.)
        lead = heard_words[0][1]
        tail = length - heard_words[-1][2]
        if lead > LEAD and not say.startswith("["):
            why.append("%.1f s before the words" % lead)
        if tail > TAIL and not say.endswith("]") and not say.endswith("..."):
            why.append("%.1f s after the words" % tail)
        gaps = [b[1] - a[2] for a, b in zip(heard_words, heard_words[1:])]
        if gaps and max(gaps) > GAP and "[" not in say and "..." not in say:
            why.append("a %.1f s hole" % max(gaps))
        spoken_for = max(0.2, heard_words[-1][2] - heard_words[0][1])
        pace = len(expected) / spoken_for
        if len(expected) >= 4 and not 1.0 <= pace <= 6.0:
            why.append("pace %.1f words a second" % pace)
    elif expected and not heard_words:
        why.append("nothing heard")
    result = {"heard": " ".join(text), "length": round(length, 2)}
    if length >= 1.2 and job["style"] != "eleven":
        # (An ElevenLabs recording is a different voice from the sample the
        # likeness is measured against, so only the acting voice is held to it.)
        result["voice"] = round(float(likeness(samples) @ ref_likeness(job["who"])), 3)
        if result["voice"] < SAME_VOICE:
            why.append("voice %.2f like their own" % result["voice"])
    moves = tune_range(samples)
    if moves is not None:
        result["moves"] = round(moves, 1)
        if length >= LONG:
            least = LIVELY_MOVES_AT_LEAST if job["style"] in LIVELY else MOVES_AT_LEAST
            if moves < least:
                why.append("flat: the tune moves %.1f semitones" % moves)
    result["ok"] = not why
    result["why"] = why
    result["ends"] = word_ends(shown, heard_words, length) if heard_words else None
    return result


def check_name(path, who, said):
    """The same checks for one recorded name ("Doctor Verma."), from the
    name cache: every word heard, the name by its sound, no long silence."""
    from scipy.signal import resample_poly
    samples = resample_poly(np.load(path)["samples"].astype(np.float32), 2, 3).astype(np.float32)
    length = len(samples) / 16000
    heard_words, text = hear(samples)
    if not word_match(["doctor"] + norm_words(said), [w for w, _s, _e in heard_words], {"doctor"})[0] == \
            1 + len(norm_words(said)):
        heard_words, text = hear(samples, [said])
    expected = ["doctor"] + norm_words(said)
    heard = [w for w, _s, _e in heard_words]
    matched, extra, _pairs = word_match(expected, heard, {"doctor"})
    why = []
    if matched < len(expected) or extra > 1:
        why.append("words: heard %r" % " ".join(text))
    if heard_words:
        if heard_words[0][1] > LEAD:
            why.append("%.1f s before the words" % heard_words[0][1])
        if length - heard_words[-1][2] > TAIL:
            why.append("%.1f s after the words" % (length - heard_words[-1][2]))
    else:
        why.append("nothing heard")
    result = {"heard": " ".join(text), "length": round(length, 2), "who": who, "said": said}
    if length >= 1.2:
        result["voice"] = round(float(likeness(samples) @ ref_likeness(who)), 3)
        if result["voice"] < SAME_VOICE:
            why.append("voice %.2f like their own" % result["voice"])
    result["ok"] = not why
    result["why"] = why
    return result


def check_names(retake):
    """--names: every recorded name in every voice that says names."""
    _lines, _numbers, voices, _skipped = make_voices.plan("", set())
    checks = load(NAME_CHECKS_FILE)
    todo = []
    for _keys, said in make_voices.name_bank():
        for who, ending in voices:
            path = make_voices.name_cache_path(who, said, ending)
            if os.path.exists(path):
                todo.append((os.path.basename(path), path, who, said, ending))
    fresh = [job for job in todo if job[0] not in checks]
    print("%d names to check" % len(fresh), flush=True)
    for count, (key, path, who, said, _ending) in enumerate(fresh, 1):
        checks[key] = check_name(path, who, said)
        if not checks[key]["ok"]:
            print("FAIL %s: %s | %s" % (who, said, "; ".join(checks[key]["why"])), flush=True)
        if count % 200 == 0:
            save(NAME_CHECKS_FILE, checks)
            print("  %d / %d" % (count, len(fresh)), flush=True)
    save(NAME_CHECKS_FILE, checks)
    failed = [job for job in todo if not checks[job[0]]["ok"]]
    print("%d names checked, %d failed" % (len(todo), len(failed)), flush=True)
    if retake and failed:
        takes = load(act_voice.TAKES)
        stuck = 0
        for key, path, who, said, ending in failed:
            take_key = "%s\t%s" % (who, make_voices.name_said(said, ending))
            if int(takes.get(take_key, 0)) + 1 >= MAX_TAKES:
                stuck += 1
                print("  STUCK %s: %s" % (who, said))
                continue
            takes[take_key] = int(takes.get(take_key, 0)) + 1
            os.remove(path)  # so the next make_voices.py run records it again
            checks.pop(key, None)
        save(NAME_CHECKS_FILE, checks)
        with open(act_voice.TAKES, "w") as file:
            json.dump(dict(sorted(takes.items())), file, indent=0, ensure_ascii=False)
        print("%d names get another take; %d have used every take" % (len(failed) - stuck, stuck))
    return 0


def load(path):
    if os.path.exists(path):
        with open(path) as file:
            return json.load(file)
    return {}


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".tmp", "w") as file:
        json.dump(data, file)
    os.replace(path + ".tmp", path)


def rejudge():
    """Every clip judged again on its words, from what the transcriber heard
    last time, without listening again (after the rules change)."""
    jobs = load(make_voices.JOBS_FILE)
    checks = load(CHECKS_FILE)
    before = sum(1 for name, result in checks.items() if name in jobs and not result["ok"])
    for name, result in checks.items():
        if name not in jobs:
            continue
        shown = act_voice.words_of(jobs[name]["say"]).replace("{called}", "Doctor")
        others = [why for why in result["why"] if not why.startswith(("words:", "extra words:"))]
        words = judge_words(shown, result["heard"])
        if words and heard_ok(jobs[name], result["heard"]):
            words = []
        result["why"] = words + others
        result["ok"] = not result["why"]
    save(CHECKS_FILE, checks)
    after = sum(1 for name, result in checks.items() if name in jobs and not result["ok"])
    print("%d clips failed before, %d now" % (before, after))
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", default="", help="comma list of cast ids")
    parser.add_argument("--retake", action="store_true", help="give failed clips their next take")
    parser.add_argument("--names", action="store_true", help="check the recorded names instead of the lines")
    parser.add_argument("--again", action="store_true", help="listen again to clips that failed before")
    parser.add_argument("--rejudge", action="store_true",
                        help="judge the words of failed clips again from what was heard, after a rule changes")
    args = parser.parse_args()
    if args.names:
        return check_names(args.retake)
    if args.rejudge:
        return rejudge()
    only = set(filter(None, args.only.split(",")))
    jobs = load(make_voices.JOBS_FILE)
    checks = load(CHECKS_FILE)
    timings = load(make_voices.TIMINGS_FILE)
    if args.again:
        checks = {name: result for name, result in checks.items() if result["ok"]}
    todo = [(name, job) for name, job in sorted(jobs.items())
            if (not only or job["who"] in only) and name not in checks
            and os.path.exists(os.path.join(make_voices.OUT, name))]
    print("%d clips to check" % len(todo), flush=True)
    for count, (name, job) in enumerate(todo, 1):
        result = check(os.path.join(make_voices.OUT, name), job)
        ends = result.pop("ends")
        if ends:
            timings[name] = ends
        checks[name] = result
        if not result["ok"]:
            print("FAIL %s %s: %s | %s" % (name, job["who"], job["text"][:70], "; ".join(result["why"])), flush=True)
        if count % 50 == 0:
            save(CHECKS_FILE, checks)
            save(make_voices.TIMINGS_FILE, timings)
            print("  %d / %d" % (count, len(todo)), flush=True)
    save(CHECKS_FILE, checks)
    save(make_voices.TIMINGS_FILE, timings)
    mine = {name: checks[name] for name, job in jobs.items() if name in checks and (not only or job["who"] in only)
            and os.path.exists(os.path.join(make_voices.OUT, name))}
    failed = {name: result for name, result in mine.items() if not result["ok"]}
    print("%d clips checked, %d failed" % (len(mine), len(failed)), flush=True)
    if args.retake and failed:
        takes = load(act_voice.TAKES)
        stuck = []
        for name in failed:
            job = jobs[name]
            key = "%s\t%s" % (job["who"], job["text"])
            if job["style"] == "eleven":
                # A recording can't be retaken here: a person listens to it.
                stuck.append((job["who"], job["text"], ["ElevenLabs recording"] + failed[name]["why"]))
                continue
            if job.get("scene"):
                # A piece of a one-take run that fails here is dropped: the
                # line goes back to its own take on the next make_voices run.
                piece = os.path.join(make_voices.ROOT, job["scene"])
                if os.path.exists(piece):
                    os.unlink(piece)
                    if os.path.exists(piece + ".import"):
                        os.unlink(piece + ".import")
                print("  dropped one-take piece %s: %s" % (job["who"], job["text"][:60]))
                continue
            if int(takes.get(key, 0)) + 1 >= MAX_TAKES:
                stuck.append((job["who"], job["text"], failed[name]["why"]))
                continue
            takes[key] = int(takes.get(key, 0)) + 1
        with open(act_voice.TAKES, "w") as file:
            json.dump(dict(sorted(takes.items())), file, indent=0, ensure_ascii=False)
        print("%d clips get another take; %d have used every take" % (len(failed) - len(stuck), len(stuck)))
        for who, text, why in stuck:
            print("  STUCK %s: %s | %s" % (who, text, "; ".join(why)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
