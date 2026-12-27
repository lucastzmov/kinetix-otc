"""Draws the "Void Tempest" aura of the Customise Character window: thin violet lightning, small and slow, around the body.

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

NAME, FRAMES, DELAY = "void-tempest", 32, 110
TAU = 2 * math.pi
CORE, LILAC, VOID, DEEP = (226, 190, 255), (190, 124, 250), (160, 72, 246), (104, 34, 186)

# first frame, frames alive, angle of the foot, turns around the body, height of both ends, radius
BOLTS = [
    (0, 9, 0.2, 0.42, 0, 17, 13), (8, 9, 3.4, -0.36, 1, 15, 13), (16, 9, 1.7, -0.44, 0, 18, 13), (24, 9, 5.2, 0.38, 1, 16, 13),
]


def place(angle, height, radius):
    ground = np.array([math.cos(angle), math.sin(angle)]) * radius
    return CENTRE + ground + UP * height, int(ground.sum() > 0)


def jagged(rng, bolt, spread):
    """Points of a bolt, from the foot to the top: (screen, in front of the creature)."""
    _, _, foot, turns, low, high, radius = bolt
    count, points = 11, []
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
        shape = random.Random(index * 97 + age // 4)  # the path changes every four frames
        noise = random.Random(index * 1009 + age)
        points = jagged(shape, bolt, 1.3)
        if age == 0:  # it leaves the ground
            keep = lambda t: t < 0.45
        elif life < 0.6:
            keep = None
        else:  # it breaks into pieces that get shorter
            holes = [noise.random() for _ in range(3)]
            size = 0.30 * (1.15 - life)
            keep = lambda t: any(abs(t - h) < size for h in holes)
        # violet, with a lighter core in some places only
        stroke(draws, points, VOID if life < 0.75 else DEEP, 1, keep)
        if life < 0.75:
            stroke(draws, points, LILAC, 1, lambda t: (keep is None or keep(t)) and int(t * 11 + index) % 4 != 0)
            stroke(draws, points, CORE, 1, lambda t: (keep is None or keep(t)) and int(t * 11 + index) % 4 == 2)
        if 0 < life < 0.6:
            fork(shape, draws, *points[shape.randrange(2, 9)], VOID, 2)
    # short sparks that run on the ground
    rng = random.Random(frame // 4 + 500)
    for _ in range(1):
        a = rng.uniform(0, TAU)
        points = [place(a + 0.16 * k, rng.uniform(0, 1.5), 13 + rng.uniform(-1, 1)) for k in range(3)]
        stroke(draws, points, VOID)
    # embers that rise
    for k in range(3):
        life = (frame / FRAMES + k * 0.37) % 1
        p, front = place(k * 2.4 + life, 2 + 16 * life, 13 - 2 * life)
        x, y = np.round(p)
        draws[front].point((x, y), fill=(*(LILAC if life < 0.4 else VOID), 255 if life < 0.75 else 140))

    sheet = np.zeros((ORBIT * 2, ORBIT, 4), np.uint8)
    for row, image in enumerate(lines):
        sheet[row * ORBIT:(row + 1) * ORBIT] = np.asarray(shine(image, row == 0, frame))
    return sheet


def shine(image, ground, frame):
    """Soft light around the lines (and, under the creature, on the ground)."""
    a = np.asarray(image).astype(float)
    alpha = a[..., 3:] / 255
    soft = np.zeros_like(a)
    for radius, power in ((1.2, 0.55), (2.6, 0.6)):
        blurred = [np.asarray(Image.fromarray((a[..., c] * alpha[..., 0]).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), float)
                   for c in range(3)]
        weight = np.asarray(Image.fromarray(a[..., 3].astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), float) / 255
        soft[..., :3] += np.stack(blurred, -1) * power
        soft[..., 3] += weight * power
    weight = np.maximum(soft[..., 3:], 1e-6)
    tint = soft[..., :3] / weight * 0.45 + np.array(VOID) * 0.55
    level = np.minimum(weight[..., 0], 0.42)
    if ground:
        yy, xx = np.mgrid[0:ORBIT, 0:ORBIT]
        d = np.hypot(xx - CENTRE[0], yy - CENTRE[1])
        floor = np.clip(1 - np.abs(d - 9) / 8, 0, 1) * (0.14 + 0.03 * math.sin(TAU * frame / FRAMES))
        tint = (tint * level[..., None] + np.array(DEEP) * floor[..., None]) / np.maximum(level + floor, 1e-6)[..., None]
        level = np.minimum(level + floor, 0.46)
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
    whole.crop((23, 23, 87, 87)).save(os.path.join(base.OUT, NAME + "-icon.png"))
