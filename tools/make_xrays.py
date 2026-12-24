#!/usr/bin/env python3
"""Works out the two X-ray films of a child's neck and chest (XrayFilm) and
saves them in assets/xray:
    python3 tools/make_xrays.py

An X-ray is a shadow: how bright a point is depends on how much of the body
the ray went through, and through what. So every part here (skin, muscle,
lungs, heart, bones with a denser rim) adds its thickness, and the film is
made from the sum. Nothing here is anybody's picture.
"""
import os

import numpy as np
from PIL import Image, ImageFilter

SIZE = 768
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "xray")
rng = np.random.default_rng(41)
Y, X = np.mgrid[0:SIZE, 0:SIZE] / float(SIZE - 1)


def curve(points, count=40):
    """A smooth line through the points (Catmull-Rom)."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        t = np.linspace(0, 1, max(4, count // (len(p) - 3)), endpoint=False)[:, None]
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    return np.vstack(out + [p[-2][None]])


def along(line):
    """For every point: how far it is from the line, and where along it (0 to 1)."""
    best = np.full(X.shape, 9.0)
    where = np.zeros(X.shape)
    for i in range(len(line) - 1):
        a, b = line[i], line[i + 1]
        d = b - a
        t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1]) / max(d @ d, 1e-12), 0, 1)
        far = np.hypot(X - a[0] - t * d[0], Y - a[1] - t * d[1])
        closer = far < best
        best[closer] = far[closer]
        where[closer] = ((i + t) / (len(line) - 1))[closer]
    return best, where


def rod(line, r0, r1=None, hollow=0.72, fade=(1.0, 1.0)):
    """A bone like a pipe: the ray meets most of it at the two edges."""
    r1 = r0 if r1 is None else r1
    far, where = along(np.array(line, float))
    r = r0 + (r1 - r0) * where
    out = np.sqrt(np.clip(1 - (far / r) ** 2, 0, None))
    inner = np.sqrt(np.clip(1 - (far / (r * hollow)) ** 2, 0, None)) * hollow
    return (out - 0.62 * inner) * r / 0.02 * (fade[0] + (fade[1] - fade[0]) * where)


def inside(points, soft):
    """How deep inside a closed outline a point is, 0 at its edge to 1."""
    from PIL import ImageDraw
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).polygon([tuple(q * (SIZE - 1)) for q in np.array(points, float)], fill=255)
    # A round body is thin at its edges: several blurs of the outline, together.
    whole = np.zeros(X.shape)
    for part in (0.25, 0.6, 1.0):
        blurred = np.asarray(mask.filter(ImageFilter.GaussianBlur(soft * part * SIZE)), float) / 255
        whole += np.clip(blurred * 2 - 1, 0, 1) * np.asarray(mask, float) / 255
    return whole / 3


def closed(points):
    return curve(list(points) + [points[0]], 160)


def blob(cx, cy, rx, ry, turn=0.0):
    c, s = np.cos(turn), np.sin(turn)
    u = ((X - cx) * c + (Y - cy) * s) / rx
    v = (-(X - cx) * s + (Y - cy) * c) / ry
    return np.sqrt(np.clip(1 - u * u - v * v, 0, None))


def block(cx, cy, rx, ry, turn=0.0, power=4.0):
    """A vertebra: a rounded block with a denser rim."""
    c, s = np.cos(turn), np.sin(turn)
    u = np.abs(((X - cx) * c + (Y - cy) * s) / rx)
    v = np.abs((-(X - cx) * s + (Y - cy) * c) / ry)
    q = (u**power + v**power) ** (1 / power)
    body = np.clip((1 - q) / 0.10, 0, 1)
    rim = np.exp(-(((q - 0.9) / 0.075) ** 2))
    return 0.62 * body + 0.5 * rim * (q < 1.05)


def film(dense, name, strong=1.0):
    dense = np.clip(dense, 0, None)
    light = 1 - np.exp(-dense * 0.62 * strong)
    light = np.clip((light - 0.05) / 0.80, 0, 1) ** 1.22
    picture = Image.fromarray((light * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))
    light = np.asarray(picture, float) / 255
    # The grain of the film, finer and coarser.
    grain = rng.normal(0, 1, X.shape)
    coarse = np.asarray(Image.fromarray(rng.normal(0, 1, (SIZE // 3, SIZE // 3)).astype(np.float32)).resize((SIZE, SIZE), Image.BICUBIC))
    light = light + (grain * 0.010 + coarse * 0.009) * (0.5 + light)
    # Darker towards the corners, where the beam ends.
    edge = np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y))
    light *= 0.35 + 0.65 * np.clip(edge / 0.03, 0, 1)
    light = np.clip(light, 0, 1)
    # Cold white on blue-black, like the film on a box.
    dark, bright = np.array([7, 13, 18.0]), np.array([232, 244, 248.0])
    out = dark + (bright - dark) * light[..., None]
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def both(points):
    return [points, [[1 - q[0], q[1]] for q in points]]


def front():
    d = np.zeros(X.shape)
    body = closed([[0.395, -0.05], [0.39, 0.12], [0.375, 0.22], [0.26, 0.275], [0.09, 0.31], [0.0, 0.40], [0.02, 0.55],
        [0.09, 0.62], [0.115, 0.8], [0.11, 1.08], [0.89, 1.08], [0.885, 0.8], [0.91, 0.62], [0.98, 0.55], [1.0, 0.40], [0.91, 0.31],
        [0.74, 0.275], [0.625, 0.22], [0.61, 0.12], [0.605, -0.05]])
    d += 0.82 * inside(body, 0.07)
    # The lungs: air, so less of everything.
    right = closed([[0.375, 0.325], [0.30, 0.35], [0.225, 0.46], [0.18, 0.62], [0.165, 0.775], [0.215, 0.765], [0.30, 0.735], [0.40, 0.755],
        [0.445, 0.79], [0.455, 0.66], [0.45, 0.5], [0.44, 0.37]])
    left = closed([[0.625, 0.325], [0.70, 0.35], [0.775, 0.46], [0.82, 0.62], [0.835, 0.80], [0.78, 0.79], [0.70, 0.765], [0.655, 0.775],
        [0.63, 0.70], [0.575, 0.60], [0.55, 0.5], [0.56, 0.37]])
    lungs = inside(right, 0.035) + inside(left, 0.035)
    d -= 0.62 * lungs
    # The vessels, branching out from the middle.
    for side in (-1, 1):
        for turn in np.linspace(-1.1, 1.25, 9):
            root = np.array([0.5 + side * 0.05, 0.535])
            way = np.array([side * np.cos(turn * 0.9), np.sin(turn)])
            wave = np.array([-way[1], way[0]]) * rng.uniform(-0.02, 0.02)
            line = curve([root, root + way * 0.07 + wave, root + way * 0.15 - wave, root + way * rng.uniform(0.2, 0.26)], 18)
            far, where = along(line)
            r = 0.0085 * (1 - 0.8 * where)
            d += 0.17 * np.sqrt(np.clip(1 - (far / r) ** 2, 0, None)) * (1 - 0.7 * where) * np.clip(lungs * 3, 0, 1)
    # Heart, great vessels and thymus; liver and stomach below.
    d += 0.60 * inside(closed([[0.455, 0.46], [0.44, 0.56], [0.428, 0.66], [0.45, 0.765], [0.56, 0.80], [0.665, 0.785], [0.69, 0.73],
        [0.645, 0.63], [0.585, 0.54], [0.565, 0.46], [0.53, 0.40], [0.475, 0.40]]), 0.035)
    d += 0.42 * inside(closed([[0.13, 0.80], [0.30, 0.735], [0.46, 0.79], [0.62, 0.84], [0.60, 1.06], [0.12, 1.06]]), 0.035)
    d += 0.25 * inside(closed([[0.6, 0.83], [0.72, 0.775], [0.86, 0.82], [0.87, 1.06], [0.6, 1.06]]), 0.035)
    d -= 0.42 * blob(0.715, 0.855, 0.065, 0.04, -0.2)
    # The windpipe and where it parts.
    d -= 0.34 * rod(curve([[0.5, -0.05], [0.5, 0.2], [0.497, 0.38], [0.495, 0.485]]), 0.021, 0.0165, 0.01) * 0.9
    d -= 0.22 * rod(curve([[0.495, 0.48], [0.47, 0.515], [0.435, 0.545]]), 0.0125, 0.010, 0.01, (1.0, 0.3))
    d -= 0.22 * rod(curve([[0.495, 0.48], [0.53, 0.52], [0.575, 0.545]]), 0.0115, 0.009, 0.01, (1.0, 0.3))
    # The spine: a body, its two little eyes and the tip behind.
    for i in range(17):
        y = -0.01 + i * (0.056 + i * 0.0004)
        wide = 0.033 + min(i, 14) * 0.0009
        tall = 0.0225 + min(i, 14) * 0.00025
        far = 0.72 if y < 0.36 else 0.52
        d += far * block(0.5, y, wide, tall)
        for side in (-1, 1):
            d += 0.30 * far * (blob(0.5 + side * wide * 0.62, y - 0.003, 0.0075, 0.0105) - 0.5 * blob(0.5 + side * wide * 0.62, y - 0.003, 0.0045, 0.0065))
            if y < 0.36:
                d += 0.32 * blob(0.5 + side * (wide + 0.011), y, 0.013, 0.012)
        d += 0.42 * far * blob(0.5, y + 0.014, 0.0055, 0.0125)
    # Twelve pairs of ribs: the back half nearly level, the front half steeper.
    for i in range(11):
        y = 0.325 + i * 0.0505
        out = [0.135, 0.2, 0.245, 0.275, 0.295, 0.31, 0.322, 0.33, 0.33, 0.315, 0.27][i]
        for side in (-1, 1):
            back = curve([[0.5 + side * 0.045, y], [0.5 + side * (0.05 + out * 0.3), y - 0.014], [0.5 + side * (out * 0.78), y + 0.014 + i * 0.002],
                [0.5 + side * out, y + 0.066 + i * 0.003]], 36)
            d += 0.52 * rod(back, 0.0118, 0.0098, 0.7)
            if i < 9:
                ends = 0.13 + i * 0.012
                fore = curve([[0.5 + side * out, y + 0.066 + i * 0.003], [0.5 + side * (out * 0.93), y + 0.115 + i * 0.003],
                    [0.5 + side * (ends + (out - ends) * 0.45), y + 0.155 + i * 0.002], [0.5 + side * ends, y + 0.17]], 30)
                d += 0.36 * rod(fore, 0.0100, 0.0118, 0.7, (1.0, 0.75))
    # Shoulder blades, collar bones, the tops of the arms.
    for side in (-1, 1):
        s = lambda q: [[0.5 + side * (a - 0.5), b] for a, b in q]
        d += 0.13 * inside(closed(s([[0.80, 0.345], [0.885, 0.33], [0.905, 0.40], [0.865, 0.50], [0.815, 0.625], [0.775, 0.50]])), 0.012)
        d += 0.26 * rod(curve(s([[0.885, 0.395], [0.862, 0.50], [0.815, 0.625]])), 0.006, 0.005)
        d += 0.60 * rod(curve(s([[0.528, 0.352], [0.60, 0.315], [0.69, 0.312], [0.77, 0.292], [0.862, 0.30]]), 40), 0.0135, 0.0115, 0.68)
        d += 0.30 * blob(0.5 + side * 0.044, 0.352, 0.018, 0.014)
        d += 0.34 * blob(0.5 + side * 0.445, 0.362, 0.036, 0.036)
        d += 0.52 * rod(curve(s([[0.952, 0.385], [0.972, 0.5], [0.985, 0.7], [0.99, 1.1]])), 0.028, 0.021, 0.66)
    # The jaw, at the top edge.
    d += 0.42 * rod(curve([[0.36, -0.06], [0.40, 0.022], [0.46, 0.056], [0.54, 0.056], [0.60, 0.022], [0.64, -0.06]]), 0.020, 0.020, 0.6)
    film(d, "front", 1.12)


def side():
    d = np.zeros(X.shape)
    body = closed([[0.30, -0.06], [0.325, 0.10], [0.315, 0.22], [0.24, 0.31], [0.16, 0.45], [0.12, 0.65], [0.13, 1.08], [0.90, 1.08], [0.90, 0.75],
        [0.88, 0.52], [0.84, 0.36], [0.755, 0.24], [0.72, 0.10], [0.74, -0.06]])
    d += 0.90 * inside(body, 0.07)
    chest = closed([[0.42, 0.345], [0.30, 0.43], [0.235, 0.58], [0.215, 0.73], [0.33, 0.765], [0.50, 0.775], [0.66, 0.85], [0.745, 0.90],
        [0.79, 0.74], [0.785, 0.55], [0.735, 0.40], [0.60, 0.33]])
    air = inside(chest, 0.04)
    d -= 0.66 * air
    d += 0.50 * inside(closed([[0.38, 0.50], [0.285, 0.60], [0.27, 0.72], [0.34, 0.785], [0.49, 0.785], [0.555, 0.70], [0.53, 0.58], [0.47, 0.50]]), 0.035)
    d += 0.44 * inside(closed([[0.19, 0.78], [0.42, 0.775], [0.62, 0.835], [0.75, 0.92], [0.78, 1.07], [0.14, 1.07]]), 0.03)
    d += 0.16 * inside(closed([[0.44, 0.50], [0.52, 0.48], [0.57, 0.54], [0.53, 0.60], [0.45, 0.58]]), 0.02)
    # The spine: a gentle S, blocks in front and their tails behind.
    line = curve([[0.625, -0.04], [0.595, 0.10], [0.605, 0.24], [0.665, 0.36], [0.745, 0.52], [0.77, 0.68], [0.745, 0.85], [0.70, 1.05]], 210)
    steps = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    at = 0.012
    i = 0
    while at < steps[-1] - 0.02:
        x = np.interp(at, steps, line[:, 0]); y = np.interp(at, steps, line[:, 1])
        x2 = np.interp(at + 0.02, steps, line[:, 0]); y2 = np.interp(at + 0.02, steps, line[:, 1])
        turn = -np.arctan2(x2 - x, y2 - y)
        tall = 0.0215 + min(i, 14) * 0.0004
        wide = 0.029 + min(i, 14) * 0.0011
        strong = 0.85 if y < 0.33 else 0.60
        d += strong * block(x, y, wide, tall, turn)
        back = np.array([np.cos(turn), np.sin(turn)]); down = np.array([-np.sin(turn), np.cos(turn)])
        c = np.array([x, y])
        d += 0.42 * strong * rod(curve([c + back * wide, c + back * (wide + 0.03) + down * 0.008, c + back * (wide + 0.062) + down * (0.030 if y > 0.33 else 0.012)], 10), 0.0095, 0.0065, 0.6)
        d += 0.30 * strong * blob(*(c + back * (wide + 0.012) - down * 0.004), 0.013, 0.017, turn)
        at += tall * 2 + 0.0085
        i += 1
    # Ribs, both sides of the chest nearly on top of each other.
    for i in range(10):
        for shift, strong in ((0.0, 0.42), (0.017, 0.26)):
            y = 0.365 + i * 0.053 + shift
            x = np.interp(y, line[:, 1], line[:, 0]) + 0.035
            front_x = [0.40, 0.335, 0.29, 0.265, 0.25, 0.25, 0.27, 0.31, 0.37, 0.46][i]
            drop = 0.12 + i * 0.012
            rib = curve([[x, y], [x + 0.022, y + 0.025], [x - 0.05, y + 0.062], [(x + front_x) / 2, y + drop * 0.86], [front_x, y + drop]], 34)
            d += strong * rod(rib, 0.0108, 0.0098, 0.7, (1.0, 0.8))
    d += 0.42 * rod(curve([[0.375, 0.385], [0.30, 0.46], [0.245, 0.56], [0.222, 0.67]]), 0.0095, 0.0085, 0.6)
    # The windpipe, in front; the gullet behind it hardly shows.
    d -= 0.46 * rod(curve([[0.40, 0.035], [0.408, 0.14], [0.425, 0.28], [0.465, 0.41], [0.498, 0.52]]), 0.0215, 0.0185, 0.01, (1.0, 0.75))
    d -= 0.30 * inside(closed([[0.375, -0.05], [0.47, -0.05], [0.445, 0.03], [0.425, 0.06], [0.395, 0.045]]), 0.02)
    # Jaw and the little bone under it.
    d += 0.55 * rod(curve([[0.52, -0.06], [0.485, 0.0], [0.40, 0.012], [0.30, -0.015]]), 0.022, 0.024, 0.62)
    d += 0.45 * rod(curve([[0.392, 0.082], [0.362, 0.076]]), 0.0065, 0.005, 0.5)
    # Shoulders, one over the other.
    d += 0.18 * blob(0.60, 0.33, 0.05, 0.05)
    d += 0.17 * rod(curve([[0.60, 0.33], [0.55, 0.18], [0.50, -0.04]]), 0.026, 0.022, 0.66) * 0.35
    film(d, "side", 1.05)


front()
side()
