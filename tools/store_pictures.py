"""The App Store's pictures: eight scenes from the game, one line over each.

    STORE_PICTURES=1 godot --path . --resolution 2868x1320 -s res://tools/screenshots.gd -- shots iphone NAMES
    STORE_PICTURES=1 godot --path . --resolution 2752x2064 -s res://tools/screenshots.gd -- shots ipad NAMES
    python3 tools/store_pictures.py shots store

NAMES are the scenes below with commas between them (python3
tools/store_pictures.py names prints them). The pictures have to suit
everybody, whatever the game's own age rating is: no blood, nobody hurt.
Needs Pillow, fonttools and brotli.
"""
import io
import os
import sys

FONT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "fonts", "Fredoka-SemiBold.woff2")
SHOTS = [
    ("199-goat", "There is a goat in casualty"),
    ("162d-table-phone", "Ward 4, standing on your table"),
    ("162n-sitting-with-them", "Pull up a chair. It helps"),
    ("25-team", "Your first operation. Everybody is watching"),
    ("213-mum-on-ward", "Mum brings lunch. The whole ward looks"),
    ("211-game-dance", "Yes, there is a dance-off"),
    ("182b-phone-files", "150 small mysteries. Not for bedtime"),
    ("206-party-diwali", "The shift ends. The evening doesn't"),
]
TOP, LOW = (18, 124, 128), (11, 35, 40)


def font_file():
    from fontTools.ttLib import TTFont
    font = TTFont(FONT)
    font.flavor = None
    made = io.BytesIO()
    font.save(made)
    return made.getvalue()


def backdrop(width, height):
    from PIL import Image
    strip = Image.new("RGB", (1, height))
    strip.putdata([tuple(int(a + (b - a) * y / height) for a, b in zip(TOP, LOW)) for y in range(height)])
    return strip.resize((width, height))


def page(shot, line, font_bytes, share):
    """The scene under its line. share: the letters' height, of the page's."""
    from PIL import Image, ImageDraw, ImageFont
    width, height = shot.size
    size = int(height * share)
    strip = int(size * 2.05)
    font = ImageFont.truetype(io.BytesIO(font_bytes), size)
    made = backdrop(width, height)
    scale = (height - strip) / height * 0.985
    wide, high = int(width * scale), int(height * scale)
    corner = int(height * 0.03)
    mask = Image.new("L", (wide, high), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, wide - 1, high + corner * 2], corner, fill=255)
    made.paste(shot.resize((wide, high), Image.LANCZOS), ((width - wide) // 2, strip), mask)
    draw = ImageDraw.Draw(made)
    draw.text(((width - draw.textlength(line, font=font)) / 2, strip / 2), line, font=font, fill=(244, 251, 250), anchor="lm")
    return made


def main():
    if sys.argv[1:] == ["names"]:
        print(",".join(name for name, _line in SHOTS))
        return
    from PIL import Image
    source, target = sys.argv[1:3]
    os.makedirs(target, exist_ok=True)
    font_bytes = font_file()
    for device, share in (("iphone", 0.075), ("ipad", 0.052)):
        for number, (name, line) in enumerate(SHOTS, 1):
            shot = Image.open(os.path.join(source, "%s-%s.png" % (device, name))).convert("RGB")
            made = page(shot, line, font_bytes, share)
            made.save(os.path.join(target, "%s-%d-%s.png" % (device, number, name)))
            print(device, number, made.size, line)


if __name__ == "__main__":
    main()
