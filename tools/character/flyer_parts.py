"""The parts of the flying dragon, seen from its side. It looks to the right."""
import math
import numpy as np
from art import *
import dragon_parts as front

BACK = np.array([(-640, 3), (-560, 9), (-460, 17), (-360, 27), (-260, 41), (-170, 62), (-90, 84), (-20, 96), (60, 104), (120, 98), (170, 80), (220, 64), (280, 54), (340, 50), (380, 48)], float)      # x, half thickness


def torso():
    """Tail, body and neck in one piece, drawn straight. (0, 0) is the middle of the body, the head sits at x = 350."""
    c = Clay(1130, 330, 720, 175, 1.15)
    x, y = c.x, c.y
    r = np.interp(x, BACK[:, 0], BACK[:, 1])
    mid = np.interp(x, [-640, -200, 40, 200, 380], [0, 0, 14, 0, 0])
    px = -604.0                                                                 # a row of plates along the back, each leaning to the tail
    while px < 330:
        w = float(np.interp(px, [-604, -300, 0, 160, 330], [9, 17, 27, 24, 15]))
        h = float(np.interp(px, [-604, -300, -40, 160, 330], [15, 30, 50, 46, 26]))
        if not 88 < px < 196:                                                   # the saddle
            top = float(np.interp(px, [-640, -200, 40, 200, 380], [0, 0, 14, 0, 0]) - np.interp(px, BACK[:, 0], BACK[:, 1]))
            c.tube([(px + w * 0.5, top + 12, 4, w * 0.62), (px + w * 0.05, top - h * 0.42, 3, w * 0.42), (px - w * 0.95, top - h, 0, 1.2)], k=5)
        px += w * 1.42
    c.tube([(-650, 0, 0, 7), (-676, -3, 2, 24), (-706, -6, 0, 2)], k=6, flat=0.5)      # the blade at the end of the tail
    c.tube([(-655, 0, 0, 7), (-690, -30, 0, 14), (-716, -54, -2, 1.5)], k=6, flat=0.5)
    c.tube([(-655, 0, 0, 7), (-690, 26, 0, 13), (-712, 48, -2, 1.5)], k=6, flat=0.5)
    v = (y - mid) / np.maximum(r, 2)
    inside = np.sqrt(np.clip(1 - v * v, 0, 1))
    c.join(np.where((x > -650) & (x < 384), r * inside * 0.95 + 6 - np.maximum(0, np.abs(v) - 1) * 60, LOW), np.where((x > -650) & (x < 384), (1 - np.abs(v)) * r, -20), 5)
    c.ball(108, 26, 26, 82, 74, 82, 14, k=30)                                   # shoulder
    c.ball(-96, 6, 20, 78, 66, 74, -10, k=30)                                   # hip
    for i in range(4): c.tube([(28 - i * 26, -46 + i * 4, 84 - i * 4, 5), (14 - i * 26, 10, 100 - i * 6, 8), (30 - i * 26, 62 - i * 2, 74 - i * 4, 4)], k=9)      # ribs
    c.tube([(150, -6, 74, 20), (230, -10, 46, 15), (330, -8, 36, 13)], k=16)
    belly = smooth(0.38, 0.50, v + 0.05 * np.sin(x * 0.02)) * (c.on > 0) * smooth(-640, -520, x)
    step = np.interp(x, [-640, -300, 0, 380], [15, 22, 31, 22])
    f = (np.cumsum(1 / step, axis=1) / c.k) % 1
    c.z += belly * 9 * f ** 1.4 * (1 - smooth(0.92, 1.0, f))
    where = (1 - belly) * (np.abs(v) < 1.02)
    c.scales(np.interp(x, [-640, -300, 0, 200, 380], [8, 12, 19, 16, 12]), 3.8, 171, where=where)
    c.tone += (noise(x.shape, 70, 172) - 0.5) * 0.6 * (1 - belly) + 0.20 * smooth(0.1, -0.9, v) * (1 - belly) - belly * (0.10 - 0.34 * f + 0.4 * smooth(0.9, 1.0, f)) - 0.12 * smooth(0.2, 1.0, v) * (1 - belly)
    blade = smooth(-650, -662, x)
    c.soft = np.clip(belly * 0.92 + 0.85 * smooth(-0.98, -1.12, v) * (np.abs(x) < 700) + 0.9 * blade, 0, 1)
    c.glow = 0.85 * belly * np.exp(-((v - 0.66) / 0.16) ** 2) * smooth(0.12, 0.0, np.minimum(f, 1 - f)) * smooth(-120, 60, x)
    c.done("torso")


def head():
    """Skull and upper jaw. (0, 0) is where the neck ends."""
    c = Clay(360, 210, 80, 118)
    x, y = c.x, c.y
    c.ball(34, -14, 0, 76, 64, 62, -6, k=0)
    c.ball(2, 0, 0, 58, 54, 52, k=20)
    c.tube([(40, -8, 24, 52), (110, -2, 22, 42), (180, 6, 18, 33), (232, 12, 12, 24)], k=22)                                 # muzzle
    c.tube([(60, -44, 34, 18), (120, -32, 34, 15), (180, -18, 28, 13), (228, -10, 20, 12)], k=12)                            # its ridge
    c.ball(226, -12, 30, 26, 17, 24, 24, k=9)                                                                               # nostril
    c.tube([(220, -26, 26, 10), (236, -46, 22, 7), (236, -70, 12, 1)], k=7)                                                 # the horn on the nose
    c.tube([(44, -40, 56, 9), (78, -56, 60, 16), (112, -46, 52, 12), (142, -28, 40, 5)], k=9)                                # brow
    c.tube([(34, -66, 36, 13), (14, -88, 30, 9), (-14, -106, 14, 1)], k=8)
    c.tube([(-2, -58, 34, 13), (-26, -72, 26, 8), (-56, -80, 10, 1)], k=8)
    c.tube([(66, 10, 58, 8), (98, 2, 56, 11), (132, -6, 46, 6)], k=9)                                                        # under the eye
    for i, (a, b, l) in enumerate(((-8, 22, 60), (6, 42, 50), (-20, 0, 54))):                                               # cheek spikes
        c.tube([(a + 14, b - 4, 46, 14), (a - l * 0.4, b + 3, 34, 9), (a - l, b - 2, 14, 1.2)], k=7)
    c.tube([(20, 34, 44, 14), (70, 34, 48, 12), (130, 32, 42, 11), (190, 34, 34, 11), (240, 28, 22, 10)], k=8)               # lip
    socket = c.carve(90, -26, 27, 17, 30, 12, 2)
    hole = c.carve(232, -10, 9, 5, 22, 30, 2)
    c.scales(12 + 3 * smooth(120, 0, x), 2.8, 181, where=(1 - socket) * (1 - hole) * smooth(40, 24, y))
    c.tone += (noise(x.shape, 46, 182) - 0.5) * 0.5 + 0.20 * smooth(0, -60, y) - 0.4 * socket - 0.5 * hole
    c.soft = np.clip(0.9 * smooth(-62, -80, y + 0.0 * x) + 0.85 * smooth(-22, -46, x) + 0.35 * smooth(22, 36, y), 0, 1)
    c.glow = 0.55 * hole ** 3
    for a, b, r in ((26, 6, 5), (40, 20, 5), (14, 18, 4), (52, 6, 4)):
        q = np.hypot((x - a) / 1.7, y - b + 0.35 * (x - a)) / r
        c.glow += np.exp(-(q / 0.95) ** 4) + 0.25 * np.exp(-(q / 2.2) ** 2)
        c.z -= 4 * np.exp(-(q / 1.2) ** 4)
    lip = c.on.copy()
    teeth = 0 * x
    for a, l, r in ((236, 30, 8), (216, 42, 10), (194, 22, 7), (172, 30, 8), (150, 20, 7), (128, 26, 8), (106, 17, 6)):
        before = c.on.copy()
        c.tube([(a, 34, 34, r), (a - 2, 40 + l * 0.5, 32, r * 0.7), (a - 7, 42 + l, 26, 0.8)], k=0)
        teeth = np.maximum(teeth, smooth(0.1, 0.7, c.on - np.maximum(before, 0)) * (lip < 2))
    c.soft = np.maximum(c.soft, teeth)
    c.tone = np.where(teeth > 0.5, 0.74 + 0.2 * smooth(70, 44, y), c.tone)
    c.done("head")


def jaw():
    """The lower jaw. (0, 0) is its hinge."""
    c = Clay(250, 130, 30, 48)
    x, y = c.x, c.y
    c.tube([(-6, 0, 0, 24), (50, 16, 0, 26), (120, 16, 0, 20), (180, 6, 0, 14), (198, 0, 0, 10)], k=0)
    for a, b, l in ((30, 34, 28), (66, 38, 30), (104, 34, 24)): c.tube([(a, b - 14, 12, 11), (a - 6, b + l * 0.4, 8, 6), (a - 16, b + l, 0, 1)], k=6)
    c.tube([(182, 8, 6, 10), (190, 28, 4, 6), (184, 46, 0, 1)], k=6)
    c.scales(12, 2.6, 191, where=smooth(4, 12, y))
    c.tone += (noise(x.shape, 40, 192) - 0.5) * 0.5
    c.soft = np.clip(0.7 * smooth(14, 30, y) + 0.3, 0, 1) * smooth(-4, 8, y)
    lip = c.on.copy()
    teeth = 0 * x
    for a, l, r in ((190, 26, 7), (170, 18, 6), (150, 28, 8), (128, 17, 6), (106, 22, 7), (84, 14, 6)):
        before = c.on.copy()
        c.tube([(a, 4, 12, r), (a - 1, -2 - l * 0.5, 12, r * 0.7), (a - 4, -4 - l, 8, 0.8)], k=0)
        teeth = np.maximum(teeth, smooth(0.1, 0.7, c.on - np.maximum(before, 0)) * (lip < 2))
    c.soft = np.maximum(c.soft, teeth)
    c.tone = np.where(teeth > 0.5, 0.86, c.tone)
    c.done("jaw")


def throat():
    """The red inside of the mouth: a wedge that opens with the jaw. (0, 0) is the hinge."""
    c = Clay(210, 60, 20, 30)
    x, y = c.x, c.y
    on = np.minimum(np.minimum(x + 16, 176 - x), 26 - np.abs(y))
    c.join(-10 + 0 * x, on, 0)
    c.fixed = np.zeros(x.shape + (3,)) + np.array([92, 14, 30.0]) + (0.5 + 0.5 * np.sin(x * 0.36))[..., None] * np.array([44, 8, 12])
    c.glow = 0.5 * np.exp(-((x + 10) / 34) ** 2)
    c.done("throat", outline=1)
    c = Clay(170, 50, 12, 28)
    a, v, on = c.tube([(0, 0, 0, 14), (60, -6, 0, 13), (110, -10, 0, 9), (148, -20, 0, 2)], k=0, flat=0.7)
    c.fixed = np.zeros(c.x.shape + (3,)) + np.array([222, 80, 96.0]) * (0.75 + 0.35 * noise(c.x.shape, 16, 34))[..., None]
    c.done("tongue", outline=2)


def limbs():
    c = Clay(150, 190, 75, 45, 1.3)                                             # thigh
    x, y = c.x, c.y
    c.tube([(0, 0, 0, 40), (4, 40, 4, 41), (0, 84, 0, 28), (-8, 122, 0, 20)], k=0)
    c.scales(14, 3.4, 201)
    c.tone += (noise(x.shape, 40, 202) - 0.5) * 0.5
    c.tube([(-22, 100, 14, 9), (-38, 108, 10, 5), (-54, 104, 4, 1)], k=5)
    c.soft = 0.8 * smooth(-28, -40, x) * smooth(84, 96, y)
    c.done("thigh")
    c = Clay(190, 190, 70, 26, 1.3)                                             # shin and foot
    x, y = c.x, c.y
    c.tube([(0, 0, 0, 20), (-10, 40, 0, 17), (-6, 84, 0, 14), (2, 106, 2, 17)], k=0)
    c.ball(16, 112, 6, 30, 19, 24, 8, k=10)
    claw = 0 * x
    for i, (a, b, l) in enumerate(((52, 104, 30), (56, 120, 34), (44, 134, 28))):
        c.tube([(16, 112, 14 + i * 4, 13), (36, (112 + b) / 2, 20 + i * 4, 12), (a, b, 14 + i * 4, 10)], k=6)
        before = c.on.copy()
        c.tube([(a - 2, b, 20 + i * 4, 9), (a + l * 0.6, b + 6, 18 + i * 4, 6), (a + l, b + 20, 10, 0.8)], k=0)
        claw = np.maximum(claw, smooth(0.1, 0.7, c.on - np.maximum(before, 0)) + 0.9 * smooth(a + 2, a + 7, x) * (np.abs(y - b - 6) < 16))
    c.tube([(-4, 104, 6, 10), (-26, 118, 6, 7), (-40, 136, 0, 1)], k=5)
    c.scales(11, 2.8, 203, where=1 - np.clip(claw, 0, 1))
    c.tone += (noise(x.shape, 40, 204) - 0.5) * 0.5
    c.soft = np.clip(claw, 0, 1)
    c.tone = np.where(claw > 0.5, 0.75, c.tone)
    c.done("foot")


def rider():
    metal = np.array([176, 190, 214.0])
    red = np.array([206, 30, 34.0])
    gold = np.array([238, 180, 76.0])
    c = Clay(170, 110, 85, 40, 1.6)                                             # saddle with its cloth
    x, y = c.x, c.y
    on = np.minimum(np.minimum(66 - np.abs(x), y + 20 + 0.0 * x), 58 - y - 6 * np.abs(np.sin(x * 0.095)))
    c.join(10 * np.sqrt(np.clip(1 - (x / 80) ** 2, 0, 1)) + 1.6 * np.sin(x * 0.3), on, 0)
    edge = smooth(9, 6, on)
    c.fixed = red * (1 - edge[..., None]) * (0.75 + 0.4 * noise(x.shape, 22, 211))[..., None] + gold * edge[..., None]
    before = c.on.copy()
    c.tube([(-58, -26, 26, 9), (-30, -12, 30, 14), (10, -10, 30, 14), (44, -20, 28, 10), (54, -32, 24, 7)], k=3)
    leather = smooth(-0.5, 0.5, -10 - y + 0.0 * x + 8) * (c.z > 16)
    c.fixed = np.where(leather[..., None] > 0.5, np.array([120, 66, 40.0]) * (0.8 + 0.4 * noise(x.shape, 12, 212))[..., None], c.fixed)
    c.done("saddle", outline=2.2)
    c = Clay(110, 150, 50, 90, 1.6)                                             # the knight: body and leg
    x, y = c.x, c.y
    c.tube([(0, 0, 0, 20), (2, -34, 4, 23), (2, -62, 0, 15)], k=0)
    c.ball(4, -50, 14, 17, 14, 16, k=5)
    c.tube([(0, 0, 14, 16), (28, 8, 18, 14), (30, 32, 14, 10)], k=6)
    c.tube([(30, 30, 14, 10), (24, 48, 10, 9), (40, 54, 10, 7)], k=5)
    c.fixed = np.zeros(x.shape + (3,)) + metal
    cloth = (y > -44) & (y < 6) & (x < 20)
    c.fixed = np.where(cloth[..., None], red * (0.8 + 0.3 * noise(x.shape, 14, 213))[..., None], c.fixed)
    belt = np.abs(y + 4) < 3.4
    c.fixed = np.where((belt & (x < 22))[..., None], gold, c.fixed)
    c.done("knight", outline=2.2)
    c = Clay(110, 100, 56, 76, 1.6)                                             # helmet and plume
    x, y = c.x, c.y
    c.ball(2, -24, 0, 24, 26, 24, k=0)
    c.tube([(2, -6, 6, 17), (6, -14, 8, 18)], k=5)
    c.tube([(6, -20, 22, 6), (20, -18, 18, 6), (28, -16, 8, 4)], k=3)
    c.fixed = np.zeros(x.shape + (3,)) + metal
    slit = (np.abs(y + 25 - 0.10 * x) < 2.6) & (x > 6)
    c.fixed = np.where(slit[..., None], np.array([10, 6, 14.0]), c.fixed)
    before = c.on.copy()
    c.tube([(4, -48, 4, 6), (-10, -62, 6, 11), (-32, -58, 6, 12), (-48, -40, 2, 2)], k=2)
    plume = (c.on > before + 0.01) & (y < -34) & (x < 12)
    c.z += plume * 2 * np.sin(x * 0.5 + y * 0.3)
    c.fixed = np.where(plume[..., None], red * 1.15, c.fixed)
    c.done("helmet", outline=2.2)
    c = Clay(190, 60, 20, 30, 1.6)                                              # arm and sword, pointing to the right
    x, y = c.x, c.y
    c.tube([(0, 0, 0, 12), (24, 0, 4, 10), (44, 0, 6, 10)], k=0)
    c.fixed = np.zeros(x.shape + (3,)) + metal
    b = (x > 50) & (x < 160)
    w = np.interp(x, [50, 130, 162], [6.4, 5.4, 0.2])
    c.join(np.where(x > 48, 8 - np.abs(y), LOW), np.where((x > 48) & (x < 162), w - np.abs(y), -20), 0)
    c.fixed = np.where((x > 52)[..., None], np.array([226, 236, 250.0]) * np.where(y < 0, 1.0, 0.80)[..., None], c.fixed)
    c.tube([(51, -16, 8, 3.6), (51, 0, 10, 4.2), (51, 16, 8, 3.6)], k=1)
    c.fixed = np.where((np.abs(x - 51) < 5)[..., None], gold, c.fixed)
    c.done("sword", outline=1.8)
    c = Clay(170, 120, 150, 20, 1.6)                                            # cloak, blowing to the left
    x, y = c.x, c.y
    u = np.clip(-x / 140, 0, 1)
    top, low = -10 + 4 * u, 14 + 66 * u ** 0.8
    on = np.minimum(np.minimum(-x + 2, x + 136 + 6 * np.sin(y * 0.2)), np.minimum(y - top, low - y))
    c.join(6 * np.sin((y - top) / np.maximum(low - top, 4) * 9 + u * 3) * (0.3 + u), on, 0)
    c.fixed = red * (0.72 + 0.4 * noise(x.shape, 26, 215))[..., None]
    c.fixed = np.where((smooth(5, 3, low - y) > 0.5)[..., None], gold, c.fixed)
    c.done("cloak", outline=2)


def bricks(c, rows, size, seed, inside):
    """Stones over a shape. inside: how deep in the shape a place is."""
    r = np.random.default_rng(seed)
    x, y = c.x, c.y
    rough = (noise(x.shape, 20, seed) - 0.5) * 6
    grime = noise(x.shape, 40, seed + 1)
    col = np.zeros(x.shape)
    k = 0
    yy = rows[0]
    c.join(-12 + 0 * x, inside, 0)
    while yy < rows[1]:
        px = x.min() - r.uniform(0, size)
        while px < x.max():
            w = r.uniform(size * 0.9, size * 1.6)
            d = np.minimum(np.minimum(np.minimum(x - px - 1.4, px + w - 1.4 - x), np.minimum(y - yy, yy + size * 0.62 - y)) + rough * 0.6, inside)
            c.z = np.where((d > 0) & (inside > 0), np.maximum(c.z, np.clip(d, 0, 6) * 1.6 + r.uniform(-2, 2)), c.z)
            col = np.where(d > 0, r.uniform(-0.16, 0.16), col)
            px += w
        yy += size * 0.62 + 2.4
    return np.array([104, 98, 122.0]) * (0.72 + 0.5 * grime + col)[..., None], grime


def tower():
    """(0, 0) is the middle of its top."""
    c = Clay(240, 640, 120, 60, 1.0)
    x, y = c.x, c.y
    ax = np.abs(x)
    wide = np.interp(y, [40, 60, 580], [96, 74, 92])
    shaft = np.minimum(wide - ax, np.minimum(y + 0, 580 - y))
    crown = np.minimum(98 - ax, np.minimum(y, 46 - y))
    teeth = np.minimum(np.minimum(98 - ax, 13 - np.abs((ax + 0) % 49 - 24.5 + 11)), np.minimum(y + 30, 20 - y))
    inside = np.maximum(np.maximum(shaft, crown), teeth)
    stone, grime = bricks(c, (-34, 590), 34, 221, inside)
    c.z += np.where(crown > 0, 14, 0) + 40 * np.sqrt(np.clip(1 - (x / 100) ** 2, 0, 1)) - 34
    c.fixed = stone * np.where(crown > 0, 1.12, 1.0)[..., None]
    moss = smooth(0.58, 0.72, grime + 0.10 * smooth(200, 560, y))
    c.fixed = c.fixed * (1 - 0.6 * moss[..., None]) + 0.6 * moss[..., None] * np.array([66, 100, 66.0])
    for wy, s in ((190, 1), (400, 0.8)):                                        # windows with light
        q = np.maximum(np.abs(x) / (15 * s), np.where(y < wy, np.hypot(x / (15 * s), (y - wy) / (18 * s)), (y - wy) / (34 * s)))
        frame = smooth(1.5, 1.42, q)
        c.fixed = np.where((frame > 0.5)[..., None], np.array([128, 122, 146.0]), c.fixed)
        hole = smooth(1.03, 0.97, q)
        c.fixed = c.fixed * (1 - hole[..., None]) + hole[..., None] * np.array([255, 170, 70.0])
        c.glow = np.maximum(c.glow, hole * 0.9 * (np.abs(x) > 1.6) * (np.abs(y - wy - 6) > 1.6))
        c.z -= 8 * hole
    c.done("tower", outline=2.4, inner=0.35)
    c = Clay(130, 100, 65, 84, 1.3)                                             # the iron basket. (0, 0) is its foot
    x, y = c.x, c.y
    coal = np.minimum(26 - np.hypot(x * 0.62, (y + 44) * 1.4), 30)
    lump = noise(x.shape, 12, 231)
    c.join(4 + 14 * lump, coal, 0)
    c.fixed = np.array([58, 44, 52.0]) * (0.5 + lump)[..., None]
    iron = np.zeros(x.shape, bool)
    for pts in ([(0, 0, 10, 7), (0, -16, 10, 6)], [(-30, 0, 8, 5), (0, -10, 12, 6), (30, 0, 8, 5)], [(-44, -60, 14, 5), (-34, -26, 16, 5), (0, -16, 18, 6), (34, -26, 16, 5), (44, -60, 14, 5)],
                [(-46, -58, 20, 5), (0, -50, 26, 5), (46, -58, 20, 5)], [(-16, -56, 24, 4), (-12, -18, 20, 4)], [(16, -56, 24, 4), (12, -18, 20, 4)]):
        before = c.z.copy()
        c.tube(pts, k=0)
        iron |= c.z > before + 0.01
    c.fixed = np.where(iron[..., None], np.array([86, 78, 100.0]), c.fixed)
    c.done("basket", outline=2.2)
    c = Clay(110, 190, 55, 10, 1.4)                                             # a banner with the K
    x, y = c.x, c.y
    on = np.minimum(np.minimum(44 - np.abs(x), y), 168 - np.abs(np.abs(x) - 22) * 1.1 - y)
    c.join(3 * np.sin(x * 0.16), on, 0)
    c.fixed = np.array([205, 24, 28.0]) * (0.8 + 0.3 * noise(x.shape, 24, 241))[..., None]
    c.fixed = np.where((on < 7)[..., None], np.array([240, 182, 78.0]), c.fixed)
    letter = ["##...##", "##..##.", "##.##..", "####...", "###....", "####...", "##.##..", "##..##.", "##...##"]
    i, j = np.floor((x + 28) / 8).astype(int), np.floor((y - 40) / 8).astype(int)
    k = np.array([[ch == "#" for ch in row] for row in letter])
    ok = (i >= 0) & (i < 7) & (j >= 0) & (j < 9)
    hit = np.where(ok, k[np.clip(j, 0, 8), np.clip(i, 0, 6)], False) & (((x + 28) % 8) > 0.6) & (((y - 40) % 8) > 0.6)
    c.fixed = np.where(hit[..., None], np.array([255, 250, 244.0]), c.fixed)
    c.z += np.where(hit, 2.5, 0)
    c.done("banner", outline=2)


def small_eye():
    c = Clay(56, 40, 28, 20, 2.0)
    x, y = c.x, c.y
    c.ball(0, 0, 0, 23, 15, 14, 10, k=0)
    r = np.hypot(x, y) / 17
    c.fixed = np.stack([255 - 40 * r, 224 - 150 * r ** 1.5, 60 - 40 * r], -1) * (1 - 0.7 * smooth(0.85, 1.3, r))[..., None]
    c.glow = 0.62 * smooth(1.1, 0.3, r)
    c.done("eye", outline=2)
    c = Clay(20, 34, 10, 17, 2.0)
    slit = np.abs(c.x) / (4.6 * np.sqrt(np.clip(1 - (c.y / 13) ** 2, 1e-4, 1)))
    c.join(0 * c.x, np.where(np.abs(c.y) < 13, (1 - slit) * 4.5, -5), 0)
    c.fixed = np.zeros(c.x.shape + (3,)) + np.array([14, 6, 16.0])
    c.done("pupil", outline=0)
    c = Clay(64, 44, 32, 34, 2.0)
    x, y = c.x, c.y
    c.ball(0, 2, 0, 28, 30, 20, 10, k=0)
    c.on = np.minimum(c.on, 5 - y - 0.004 * x * x + 0.16 * x)
    c.scales(7, 1.4, 63)
    c.tone += 0.12
    c.done("lid", outline=2.2)


def wing(): front.wing()
def horns(): front.horns()
def fin(): front.fins()


ALL = (torso, head, jaw, throat, limbs, rider, tower, small_eye, wing, horns, fin)
