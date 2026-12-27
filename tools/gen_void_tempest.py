"""Draws the "Void Tempest" aura of the Customise Character window: violet and gold lightning that climbs around the body.

    python tools/gen_void_tempest.py [output folder]

Everything is drawn here from random paths (fixed seed), nothing is copied from an image. The sheet follows
AttachedEffect:setSheet, as in gen_astral_set.py: two rows, behind and in front of the creature.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import gen_astral_set as base
from gen_astral_set import CENTRE, ORBIT, UP, save

NAME, FRAMES, DELAY = "void-tempest", 24, 70
TAU = 2 * math.pi
CORE, LILAC, VOID, DEEP = (253, 246, 255), (214, 160, 255), (160, 72, 246), (104, 34, 186)
GOLD, GOLD_LIGHT = (246, 200, 72), (255, 240, 184)

# first frame, frames alive, angle of the foot, turns around the body, height of both ends, radius, golden
BOLTS = [
    (0, 8, 0.2, 0.62, 0, 29, 17, False), (4, 7, 3.4, -0.48, 2, 24, 18, False), (8, 8, 1.7, -0.66, 0, 30, 17, True),
    (12, 7, 5.2, 0.50, 3, 26, 18, False), (16, 8, 2.6, 0.64, 0, 29, 17, False), (20, 7, 0.9, -0.52, 1, 25, 18, True),
]


def place(angle, height, radius):
    ground = np.array([math.cos(angle), math.sin(angle)]) * radius
    return CENTRE + ground + UP * height, int(ground.sum() > 0)


def jagged(rng, bolt, spread):
    """Points of a bolt, from the foot to the top: (screen, in front of the creature)."""
    _, _, foot, turns, low, high, radius, _ = bolt
    count, points = 15, []
    for k in range(count + 1):
        t = k / count
        p, front = place(foot + TAU * turns * t + rng.uniform(-0.10, 0.10), low + (high - low) * t,
                         radius * (1 - 0.30 * t) + rng.uniform(-1, 1) * spread)
        points.append((p + np.array([rng.uniform(-1, 1), rng.uniform(-1, 1)]) * spread * 0.6, front))
    return points


def stroke(draws, points, tint, width=1, keep=None):
    for k, ((a, _), (b, front)) in enumerate(zip(points, points[1:])):
        if keep is None or keep(k / (len(points) - 1)):
            draws[front].line([tuple(np.round(a)), tuple(np.round(b))], fill=(*tint, 255), width=width)


def fork(rng, draws, start, front, tint, length):
    angle, p = rng.uniform(0, TAU), start
    for _ in range(length):
        angle += rng.uniform(-0.9, 0.9)
        q = p + np.array([math.cos(angle), math.sin(angle)]) * rng.uniform(2, 3.6)
        draws[front].line([tuple(np.round(p)), tuple(np.round(q))], fill=(*tint, 255), width=1)
        p = q


def paint(frame):
    lines = [Image.new("RGBA", (ORBIT, ORBIT), (0, 0, 0, 0)) for _ in range(2)]
    draws = [ImageDraw.Draw(image) for image in lines]
    for index, bolt in enumerate(BOLTS):
        age = (frame - bolt[0]) % FRAMES
        if age >= bolt[1]:
            continue
        life = age / (bolt[1] - 1)
        shape = random.Random(index * 97 + age // 2)  # the path jumps every two frames
        noise = random.Random(index * 1009 + age)
        points = jagged(shape, bolt, 2.0)
        edge, bright = (GOLD, GOLD_LIGHT) if bolt[7] else (VOID, CORE)
        if age == 0:  # it leaves the ground
            keep = lambda t: t < 0.45
        elif life < 0.6:
            keep = None
        else:  # it breaks into pieces that get shorter
            holes = [noise.random() for _ in range(3)]
            size = 0.30 * (1.15 - life)
            keep = lambda t: any(abs(t - h) < size for h in holes)
        # a second, darker path beside the first one, then the edge, then the white core
        if life < 0.7:
            stroke(draws, jagged(noise, bolt, 3.0), DEEP if not bolt[7] else VOID, 1, lambda t: int(t * 15 + index) % 5 < 2)
        if 0 < life < 0.6:
            stroke(draws, points, edge, 3, keep)
        stroke(draws, points, bright if life < 0.75 else (edge if bolt[7] else LILAC), 1, keep)
        if 0 < life < 0.75:  # the core is thicker in some places
            stroke(draws, points, bright, 2, lambda t: (keep is None or keep(t)) and int(t * 15 + index + age // 2) % 5 < 2)
        if life < 0.75:
            for _ in range(3):
                k = noise.randrange(1, len(points) - 1)
                if keep is None or keep(k / 15):
                    fork(noise, draws, *points[k], edge, noise.randrange(2, 4))
    # short sparks that run on the ground
    rng = random.Random(frame // 2 + 500)
    for _ in range(3):
        a = rng.uniform(0, TAU)
        points = [place(a + 0.16 * k, rng.uniform(0, 1.5), 19 + rng.uniform(-1.5, 1.5)) for k in range(4)]
        stroke(draws, points, rng.choice((VOID, LILAC, VOID)))
    # golden embers that rise
    for k in range(6):
        life = (frame / FRAMES + k * 0.37) % 1
        p, front = place(k * 2.4 + life, 3 + 24 * life, 18 - 3 * life)
        x, y = np.round(p)
        draws[front].point((x, y), fill=(*(GOLD_LIGHT if life < 0.4 else GOLD), 255 if life < 0.75 else 140))

    sheet = np.zeros((ORBIT * 2, ORBIT, 4), np.uint8)
    for row, image in enumerate(lines):
        sheet[row * ORBIT:(row + 1) * ORBIT] = np.asarray(shine(image, row == 0, frame))
    return sheet


def shine(image, ground, frame):
    """Soft light around the lines (and, under the creature, on the ground)."""
    a = np.asarray(image).astype(float)
    alpha = a[..., 3:] / 255
    soft = np.zeros_like(a)
    for radius, power in ((1.4, 0.8), (3.4, 1.1)):
        blurred = [np.asarray(Image.fromarray((a[..., c] * alpha[..., 0]).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), float)
                   for c in range(3)]
        weight = np.asarray(Image.fromarray(a[..., 3].astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), float) / 255
        soft[..., :3] += np.stack(blurred, -1) * power
        soft[..., 3] += weight * power
    weight = np.maximum(soft[..., 3:], 1e-6)
    tint = soft[..., :3] / weight * 0.45 + np.array(VOID) * 0.55
    level = np.minimum(weight[..., 0], 0.62)
    if ground:
        yy, xx = np.mgrid[0:ORBIT, 0:ORBIT]
        d = np.hypot(xx - CENTRE[0], yy - CENTRE[1])
        floor = np.clip(1 - np.abs(d - 13) / 10, 0, 1) * (0.20 + 0.05 * math.sin(TAU * 2 * frame / FRAMES))
        tint = (tint * level[..., None] + np.array(DEEP) * floor[..., None]) / np.maximum(level + floor, 1e-6)[..., None]
        level = np.minimum(level + floor, 0.66)
    level[level < 0.02] = 0
    glow = Image.fromarray(np.dstack([np.clip(tint, 0, 255), level * 255]).astype(np.uint8), "RGBA")
    glow.alpha_composite(image)
    return glow


if __name__ == "__main__":
    os.makedirs(base.OUT, exist_ok=True)
    frames = [paint(f) for f in range(FRAMES)]
    save(NAME, frames, DELAY)
    whole = Image.fromarray(frames[3][:ORBIT].copy(), "RGBA")
    whole.alpha_composite(Image.fromarray(frames[3][ORBIT:].copy(), "RGBA"))
    whole.crop((13, 17, 77, 81)).save(os.path.join(base.OUT, NAME + "-icon.png"))
