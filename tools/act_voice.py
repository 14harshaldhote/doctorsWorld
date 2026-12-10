"""The acting voice: Chatterbox Turbo by Resemble AI (MIT licence), a free,
open voice model that runs offline on an ordinary computer.

It copies each character's voice from a short recording of them
(tools/voice_refs/<who>.ogg), and acts each line the way its direction says
(tools/voice_direction.json): which style, and the line as it's performed,
with a sigh, a chuckle or a gasp where a person would make one.

The voice takes its manner (how far the tune moves, how quickly it goes) from
the recording it copies, so each style is the character's own recording,
reshaped: a lively line copies a livelier version of them, a deadpan line a
flatter, slower one. The words, and how they land, come from the model.

make_voices.py uses this for every clip (--engine turbo). Needs, besides
make_voices.py's own:  pip install chatterbox-tts praat-parselmouth
(the model, about 2 GB, downloads itself the first time).
"""

import hashlib
import json
import os
import re

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REFS = os.path.join(ROOT, "tools", "voice_refs")
DIRECTION = os.path.join(ROOT, "tools", "voice_direction.json")
TAKES = os.path.join(ROOT, "tools", "voice_takes.json")
CACHE = os.path.join(os.path.expanduser("~"), ".cache", "doctorsworld", "refs")
RATE = 24000
# Changes whenever the way a clip is made changes, so every clip is remade.
VERSION = 1

# Each style as a reshaping of the character's own recording: how far its
# tune moves compared with how they normally talk, and how much slower.
STYLES = {
    "plain": (1.0, 1.0),     # how they talk: instructions, facts, calm
    "lively": (1.7, 0.97),   # happy, excited, worried, scared, urgent, angry
    "dry": (0.8, 1.12),      # deadpan: sarcasm said flat, dry jokes, stern
    "mock": (2.0, 1.06),     # sarcasm said big: mock delight, mock shock
    "soft": (0.85, 1.1),     # gentle, sad, tender, weak
    "tired": (0.7, 1.18),    # worn out
}
# A line with no direction of its own is played by its mood.
MOOD_STYLE = {"": "plain", "calm": "plain", "focused": "plain", "happy": "lively", "worried": "lively",
              "angry": "lively", "shocked": "lively", "tired": "tired"}
# The sounds the voice can make between words (all it was trained on).
TAGS = ("[sigh]", "[chuckle]", "[laugh]", "[gasp]", "[groan]", "[sniff]", "[clear throat]", "[cough]", "[shush]")
TAG = re.compile(r"\s*\[(?:%s)\]\s*" % "|".join(re.escape(tag[1:-1]) for tag in TAGS))
TITLES = {"Dr.": "Doctor", "Mr.": "Mister", "Mrs.": "Missus", "Ms.": "Miz"}
UNITS = {"kg": "kilos", "mg": "milligrams", "ml": "millilitres", "cm": "centimetres", "mm": "millimetres",
         "km": "kilometres"}
# Words this voice says wrongly as written (checked by ear-by-machine: the
# clip is transcribed and compared, every take, by two different
# listeners), spelt the way they are said.
RESPELL = {"Rai": "Rye", "Dhillon": "Dillon", "Tetanus": "Tettanus", "tetanus": "tettanus", "Margao": "Margow",
           # Indian names, places and food the voice misread, each checked by
           # hearing the sounds it made with and without the respelling.
           "Puri": "Poori", "puri": "poori", "beti": "baytee", "Paratha": "Paraata", "paratha": "paraata",
           "Achha": "Uchcha", "payesh": "puh-yesh", "Thepla": "Tay-pla", "laddoos": "luddoos",
           "laddoo": "luddoo", "chole": "cho-lay", "Pune": "Poonay", "Shinde": "Shinday", "Patil": "Paatil",
           "Hegde": "Hegday", "Bedi": "Baydee", "Bhave": "Bhaavay", "Bhosale": "Bhosalay", "Kurup": "Koorup",
           "Kunte": "Koontay", "Rathod": "Raatod", "Kamath": "Kaamat", "Sawant": "Saavant", "Bhide": "Bee-day",
           "Nagpur": "Nag-poor", "Rehan": "Ray-han", "pani": "parni", "Pani": "Parni"}

_direction = None
_takes = None
_model = None
_conds = {}


def direction():
    """{text: {"style": ..., "say": ...}} for every directed line."""
    global _direction
    if _direction is None:
        _direction = {}
        if os.path.exists(DIRECTION):
            with open(DIRECTION) as file:
                _direction = json.load(file).get("lines", {})
    return _direction


def takes():
    """{"who\\ttext": take} for lines remade after a failed check."""
    global _takes
    if _takes is None:
        _takes = {}
        if os.path.exists(TAKES):
            with open(TAKES) as file:
                _takes = json.load(file)
    return _takes


def plan_line(who, text, mood):
    """How a line is played: (style, what is performed, take)."""
    found = direction().get(text, {})
    style = found.get("style") or MOOD_STYLE.get(mood or "", "plain")
    say = found.get("say") or text
    return style, say, int(takes().get("%s\t%s" % (who, text), 0))


def words_of(say):
    """A performance without its sounds: what is actually said."""
    return re.sub(r"\s+", " ", TAG.sub(" ", say)).strip()


ONES = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
        "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


def _small(n):
    """0 to 99: "forty-four"."""
    if n < 20:
        return ONES[n]
    return TENS[n // 10] + ("" if n % 10 == 0 else "-" + ONES[n % 10])


def _whole(n):
    """Any count, the British way: "two hundred and fourteen"."""
    if n < 100:
        return _small(n)
    if n < 1000:
        hundreds, rest = divmod(n, 100)
        return ONES[hundreds] + " hundred" + (" and " + _small(rest) if rest else "")
    if n < 1000000:
        thousands, rest = divmod(n, 1000)
        return _whole(thousands) + " thousand" + ("" if not rest else (" and " if rest < 100 else " ") + _whole(rest))
    return " ".join(ONES[int(digit)] for digit in str(n))


def _year(n):
    """1971 "nineteen seventy-one", 2004 "two thousand and four"."""
    if 2000 <= n < 2010:
        return "two thousand" + (" and " + ONES[n - 2000] if n > 2000 else "")
    century, rest = divmod(n, 100)
    if rest == 0:
        return _small(century) + " hundred"
    return _small(century) + (" oh " + ONES[rest] if rest < 10 else " " + _small(rest))


def _decade(n):
    """1840s "eighteen-forties", 1800s "eighteen hundreds"."""
    century, rest = divmod(n, 100)
    if rest == 0:
        return _small(century) + " hundreds"
    return _small(century) + " " + _small(rest)[:-1] + "ies"


def _reading(n):
    """A number on its own or off a monitor, the way staff read them out:
    pulse 144 "one forty-four", 105 "one oh five"."""
    if n < 100:
        return _small(n)
    if n == 100:
        return "one hundred"
    if n < 110:
        return "one oh " + ONES[n - 100]
    if n < 200:
        return "one " + _small(n - 100)
    return _whole(n)


def spoken_numbers(text, plain=None):
    """Numbers written out the way they are said. The voice reads figures
    badly on its own (123 comes out "one two three", 139 as mush), so it is
    given the words; the checker compares with the same words. plain says
    how a figure with nothing else to go on is said (as a reading off a
    monitor unless told otherwise); the checker tries each way for figures
    the transcriber wrote, since "call 112" is one one two."""
    plain = plain or SAID_AS["reading"]
    text = re.sub(r"\b(1[0-9]|20)(\d0)s\b", lambda match: _decade(int(match.group(0)[:-1])), text)
    text = re.sub(r"\b\d{1,3}(?:,\d{3})+\b", lambda match: _whole(int(match.group(0).replace(",", ""))), text)
    text = re.sub(r"\b(\d+)\.(\d+)\b", lambda match: _reading(int(match.group(1))) + " point " +
                  " ".join(ONES[int(digit)] for digit in match.group(2)), text)
    text = re.sub(r"\b(1[0-9]\d\d|20\d\d)\b", lambda match: _year(int(match.group(0))), text)
    text = re.sub(r"\b(\d+) ?%", lambda match: _whole(int(match.group(1))) + " percent", text)
    text = re.sub(r"\d+", lambda match: plain(match.group(0)), text)
    return re.sub(r"\s*%", " percent", text)


def _digits(figures):
    return " ".join(ONES[int(digit)] for digit in figures)


# Ways a figure on its own can be said.
SAID_AS = {"reading": lambda figures: _reading(int(figures)), "whole": lambda figures: _whole(int(figures)),
           "digits": _digits}


def said_text(say):
    """What the model is given for a performance: names as written (it says
    them better that way), titles, units and numbers in words, no stray
    marks."""
    text = say.replace("{called}", "Doctor")
    for title, said in TITLES.items():
        text = re.sub(r"\b" + re.escape(title), said, text)
    for word, said in RESPELL.items():
        text = re.sub(r"(?<![\w'])" + re.escape(word) + r"(?![\w]|'(?!s\b))", said, text)
    text = re.sub(r"(\d) ?(%s)\b" % "|".join(UNITS), lambda match: match.group(1) + " " + UNITS[match.group(2)], text)
    text = spoken_numbers(text)
    text = re.sub(r"[·—–]", ", ", text).replace("*", "").replace("_", " ").replace("~", "")
    return re.sub(r"\s+", " ", text).strip()


def ref_file(who):
    return os.path.join(REFS, "%s.ogg" % who)


_digests = {}


def ref_digest(who):
    """Changes when a character's recording does, so their clips are remade."""
    if who not in _digests:
        with open(ref_file(who), "rb") as file:
            _digests[who] = hashlib.sha1(file.read()).hexdigest()[:10]
    return _digests[who]


def reshape(source, target, tune, slower):
    """The recording with its tune widened or narrowed around its middle
    (in semitones) and slowed, by overlap-add (Praat)."""
    import subprocess
    import parselmouth
    from parselmouth.praat import call
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", source, "-f", "f64le", "-ac", "1", "-ar", str(RATE), "-"],
                         capture_output=True, check=True).stdout
    sound = parselmouth.Sound(np.frombuffer(raw, dtype="<f8").copy(), RATE)
    if tune == 1.0 and slower == 1.0:
        sound.scale_peak(0.89)
        sound.save(target, "WAV")
        return
    pitch = sound.to_pitch(time_step=0.01, pitch_floor=65, pitch_ceiling=600)
    heard = pitch.selected_array["frequency"]
    middle = float(np.median(heard[heard > 0]))
    manipulation = call(sound, "To Manipulation", 0.01, 65, 600)
    tier = call(manipulation, "Extract pitch tier")
    points = [(call(tier, "Get time from index", i), call(tier, "Get value at index", i))
              for i in range(1, call(tier, "Get number of points") + 1)]
    call(tier, "Remove points between", 0, sound.duration)
    for time, value in points:
        call(tier, "Add point", time, middle * 2 ** (np.log2(value / middle) * tune))
    call([tier, manipulation], "Replace pitch tier")
    if slower != 1.0:
        durations = call("Create DurationTier", "slower", 0, sound.duration)
        call(durations, "Add point", 0, slower)
        call([manipulation, durations], "Replace duration tier")
    reshaped = call(manipulation, "Get resynthesis (overlap-add)")
    reshaped.scale_peak(0.89)
    reshaped.save(target, "WAV")


def ref_for(who, style):
    """The recording a style copies, made once and kept."""
    tune, slower = STYLES[style]
    path = os.path.join(CACHE, "%s_%s_%s.wav" % (who, style, ref_digest(who)))
    if not os.path.exists(path):
        os.makedirs(CACHE, exist_ok=True)
        # Each worker writes its own copy, so two making the same one at once
        # don't trip over each other's half-written file.
        scratch = "%s.%d.tmp.wav" % (path, os.getpid())
        reshape(ref_file(who), scratch, tune, slower)
        os.replace(scratch, path)
    return path


def model():
    global _model
    if _model is None:
        import torch
        torch.set_num_threads(int(os.environ.get("VOICE_THREADS", "2")))
        # oneDNN keeps a compiled kernel for every new length of audio it
        # sees, so a long run slowly fills the memory; the plain kernels are
        # as fast here.
        torch.backends.mkldnn.enabled = False
        from chatterbox.tts_turbo import ChatterboxTurboTTS
        _model = ChatterboxTurboTTS.from_pretrained(device="cpu")
    return _model


def conds(who, style):
    """What the model copies for a character in a style. The last few are
    kept; more would only fill the memory."""
    key = (who, style)
    if key not in _conds:
        if len(_conds) >= 12:
            del _conds[next(iter(_conds))]
        import torch
        voice = model()
        # Without this the copy keeps everything the model worked out on the
        # way to it (about 300 MB a voice), for the gradients nobody needs.
        with torch.inference_mode():
            voice.prepare_conditionals(ref_for(who, style))
        _conds[key] = voice.conds
    return _conds[key]


# Characters acted by the full Chatterbox model (also MIT) instead of Turbo.
# The full model has an emotion dial, which Turbo lacks: in a side-by-side
# test it gave Priya a tune that changes from line to line the way a
# person's does, and said words Turbo got wrong ("blood thinners", "lend").
# It is about six times slower and makes no sighs or chuckles, so it acts
# only the characters it clearly suits, and only their whole story lines of
# a few words or more: the pieces said around a name or a number stay with
# Turbo.
FULL = {"priya"}
FULL_VERSION = 1
# It mumbles very short lines ("Breathing." came out as two made-up words),
# so lines shorter than this many words stay with Turbo.
FULL_MIN_WORDS = 6
# How far each style turns the dial: (exaggeration, cfg_weight). More
# exaggeration is a bigger performance; a lower cfg_weight lets it run freer.
DIAL = {"plain": (0.55, 0.5), "dry": (0.6, 0.45), "lively": (0.85, 0.35), "mock": (0.95, 0.3),
        "soft": (0.45, 0.5), "tired": (0.4, 0.5)}
_full = None
_full_conds = {}


def full_model():
    global _full
    if _full is None:
        import torch
        torch.set_num_threads(int(os.environ.get("VOICE_THREADS", "2")))
        from chatterbox.tts import ChatterboxTTS
        _full = ChatterboxTTS.from_pretrained(device="cpu")
    return _full


def full_conds(who, style):
    """What the full model copies for a character in a style, dial set."""
    key = (who, style)
    if key not in _full_conds:
        if len(_full_conds) >= 12:
            del _full_conds[next(iter(_full_conds))]
        import torch
        voice = full_model()
        with torch.inference_mode():
            voice.prepare_conditionals(ref_for(who, style), exaggeration=DIAL[style][0])
        _full_conds[key] = voice.conds
    return _full_conds[key]


def act_full(who, say, style, take=0):
    """One performance by the full model: float samples at 24 kHz. It reads
    the words only, so the sounds in brackets are left out."""
    import torch
    voice = full_model()
    voice.conds = full_conds(who, style)
    torch.manual_seed(seed(who, say, style, take))
    text = said_text(words_of(say))
    if text and text[-1] not in ".?!,;:":
        text += "."
    exaggeration, cfg_weight = DIAL[style]
    with torch.inference_mode():
        wav = voice.generate(text, exaggeration=exaggeration, cfg_weight=cfg_weight)
    return wav.squeeze(0).float().numpy().astype(np.float32)


def seed(*key):
    return int.from_bytes(hashlib.sha1(json.dumps(key).encode()).digest()[:4], "big")


def act(who, say, style, take=0):
    """One performance: float samples at 24 kHz."""
    import torch
    voice = model()
    voice.conds = conds(who, style)
    torch.manual_seed(seed(who, say, style, take))
    text = said_text(say)
    if text and text[-1] not in ".?!,;:" and not text.endswith("]"):
        text += "."
    with torch.inference_mode():
        wav = voice.generate(text)
    return wav.squeeze(0).numpy().astype(np.float32)
