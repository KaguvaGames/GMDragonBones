"""The parts of the dragon."""
import math
import numpy as np
from art import *

SIDES = (-1, 1)


def skull():
    c = Clay(400, 420, 200, 215)
    x, y = c.x, c.y
    ax = np.abs(x)
    c.ball(0, -40, -10, 116, 128, 95, k=0)
    c.ball(0, 40, 10, 128, 110, 80, k=30)
    for s in SIDES:
        c.ball(s * 92, 62, 20, 58, 74, 62, -s * 14, k=26)                      # cheeks
        c.ball(s * 116, 118, -8, 34, 60, 40, -s * 24, k=20)
        c.tube([(s * 20, 12, 132, 24), (s * 58, -34, 124, 27), (s * 108, -66, 76, 22), (s * 160, -112, 20, 5)], k=14)      # brows
        c.tube([(s * 40, 34, 104, 15), (s * 84, 36, 92, 13), (s * 124, 12, 52, 9), (s * 146, -6, 24, 4)], k=12)            # under the eyes
        for i, (px, py, r, l) in enumerate(((132, 60, 15, 44), (140, 104, 14, 42), (132, 148, 12, 34))):                   # cheek spikes
            c.tube([(s * (px - 26), py, 34, r), (s * (px + l * 0.4), py + 6, 20, r * 0.6), (s * (px + l), py - 6, 6, 1.5)], k=7)
    c.tube([(0, -118, 74, 26), (0, -50, 110, 34), (0, 40, 150, 46), (0, 110, 168, 52)], k=26)                              # bridge of the nose
    for i in range(6):                                                                                                    # plates along it
        yy = -128 + i * 32
        c.tube([(0, yy + 12, 96 + i * 13, 17 - i * 0.6), (0, yy - 14, 118 + i * 12, 3)], k=5)
    for px, l, w in ((0, 74, 20), (34, 60, 17), (66, 42, 15)):                                                            # a crown of spikes
        for s in SIDES:
            top = -156 + 0.006 * px * px
            c.tube([(s * px, top + 34, 60, w), (s * px * 1.12, top + 2, 50, w * 0.8), (s * px * 1.35, top - l * 0.62, 24, 1.5)], k=9)
    socket = np.zeros_like(x)
    for s in SIDES:
        socket = np.maximum(socket, c.carve(s * 78, -2, 39, 27, 40, -s * 20, 2))
    rough = noise(x.shape, 60, 3) - 0.5
    size = 12 + 9 * smooth(30, 150, ax) + 5 * smooth(-40, -140, y)
    c.tone += rough * 0.5 - 0.10 * smooth(-60, -170, y) + 0.16 * np.exp(-(ax / 40) ** 2)
    c.scales(size, 3.4, 5, where=(1 - socket) * (0.45 + 0.55 * smooth(24, 60, ax)))
    c.soft = 0.85 * smooth(-158, -186, y + 0.12 * ax) + 0.85 * smooth(150, 176, ax) * smooth(-90, -60, y) + 0.7 * smooth(146, 165, ax) * smooth(-60, -90, y)
    c.tone -= 0.35 * socket
    c.glow = 0.0 * x
    for s in SIDES:                                                                                                       # hot cracks in the cheeks
        for a, b, r in ((104, 66, 5), (116, 88, 6), (112, 112, 5), (96, 132, 4)):
            q = np.hypot((x - s * a) / 1.7, y - b + 0.35 * (x - s * a) * s) / r
            c.glow += np.exp(-(q / 0.95) ** 4) + 0.25 * np.exp(-(q / 2.2) ** 2)
            c.z -= 4 * np.exp(-(q / 1.2) ** 4)
    c.done("skull")


def snout():
    c = Clay(270, 260, 135, 100)
    x, y = c.x, c.y                                                            # (0, 0): the middle of the muzzle
    ax = np.abs(x)
    c.ball(0, 4, 0, 96, 78, 88, k=0)
    c.ball(0, -44, 0, 66, 50, 84, k=22)
    for s in SIDES:
        c.ball(s * 56, 24, 16, 54, 52, 62, s * 10, k=18)                       # the sides of the lip
        c.ball(s * 42, -30, 54, 32, 25, 40, -s * 24, k=12)                     # nostrils
        c.tube([(s * 16, -66, 72, 8), (s * 40, -66, 74, 12), (s * 74, -46, 48, 8), (s * 92, -18, 20, 3)], k=9)
        c.tube([(s * 4, 58, 78, 12), (s * 30, 74, 70, 13), (s * 60, 66, 54, 12), (s * 88, 70, 28, 12), (s * 108, 44, 4, 6)], k=8)      # lip
        for i in range(4):                                                     # it wrinkles its nose
            c.tube([(s * (20 + 5 * i), -6 + 13 * i, 88, 4), (s * (52 + 6 * i), -12 + 12 * i, 78, 7), (s * (84 + 2 * i), 2 + 11 * i, 44, 3)], k=5)
    c.tube([(0, -4, 88, 9), (0, 40, 86, 12), (0, 66, 76, 9)], k=9)
    c.tube([(0, -40, 92, 20), (0, -62, 124, 12), (0, -82, 142, 2)], k=9)       # the horn on the nose
    holes = 0 * x
    for s in SIDES: holes = np.maximum(holes, c.carve(s * 45, -30, 15, 7, 36, s * 30, 2))
    c.scales(11 + 5 * smooth(0, 90, ax), 2.6, 15, where=(1 - holes) * smooth(76, 50, y) * 0.9)
    c.tone += (noise(x.shape, 50, 16) - 0.5) * 0.5 + 0.12 * smooth(0, -70, y) - 0.5 * holes
    c.soft = 0.9 * np.exp(-(ax / 15) ** 4) * smooth(-46, -66, y) + 0.35 * smooth(50, 68, y)
    c.glow = 0.55 * holes ** 3
    lip = c.on.copy()
    teeth = 0 * x
    for px, l, r in ((11, 26, 8), (33, 62, 14), (55, 34, 10), (76, 46, 12), (95, 26, 8)):                                    # teeth of the upper jaw
        for s in SIDES:
            t = Clay.__new__(Clay)
            before = c.on.copy()
            top = 72 - 0.0016 * px * px
            c.tube([(s * px, top - 8, 60 - px * 0.3, r), (s * (px + 1), top + l * 0.5, 58 - px * 0.3, r * 0.72), (s * (px - 3), top + l, 50 - px * 0.3, 0.8)], k=0)
            teeth = np.maximum(teeth, smooth(-0.4, 0.4, c.on - np.maximum(before, 0)) * (lip < 2))
    c.soft = np.maximum(c.soft, teeth * 1.0)
    c.tone = np.where(teeth > 0.5, 0.72 + 0.22 * smooth(110, 60, y), c.tone)
    p = c.done("snout")
    # it grows out of the bridge of the nose: no line and a soft edge at the top
    yy = (np.arange(p["alpha"].shape[0]) + 0.5) / p["res"] - p["oy"]
    top = smooth(-20, -52, yy)[:, None]
    d = nd.distance_transform_edt(p["alpha"] > 0.5) / p["res"]
    p["ink"] = p["ink"] * (1 - top * smooth(14, 5, d))
    p["alpha"] = p["alpha"] * (1 - top * (1 - smooth(1, 13, d)) * (np.abs((np.arange(p["alpha"].shape[1]) + 0.5) / p["res"] - p["ox"]) > 0))


def jaw():
    c = Clay(270, 210, 135, 60)
    x, y = c.x, c.y
    ax = np.abs(x)
    c.ball(0, 44, 0, 86, 52, 66, k=0)
    c.ball(0, 70, 0, 56, 46, 60, k=20)
    for s in SIDES:
        c.tube([(s * 6, 14, 60, 11), (s * 46, 10, 52, 12), (s * 86, -6, 22, 11), (s * 112, -36, 0, 8)], k=9)
        for px, py, l in ((20, 100, 40), (50, 88, 34), (76, 62, 28)):
            c.tube([(s * px, py - 16, 44, 11), (s * (px + 5), py + l * 0.4, 40, 7), (s * (px + 2), py + l, 30, 1)], k=6)
    c.tube([(0, 92, 52, 13), (0, 122, 46, 8), (0, 146, 30, 1)], k=6)
    hole = smooth(12, 2, y + 0.0016 * ax ** 2 * 1.2 + 4) * (ax < 92)
    c.scales(13, 2.6, 25, where=smooth(18, 34, y))
    c.tone += (noise(x.shape, 40, 26) - 0.5) * 0.5
    c.soft = 0.75 * smooth(60, 30, ax) * smooth(26, 40, y) + 0.9 * smooth(90, 108, y + 0.35 * ax)
    lip = c.on.copy()
    teeth = 0 * x
    for px, l, r in ((12, 18, 7), (32, 22, 8), (52, 34, 10), (76, 20, 7)):
        for s in SIDES:
            before = c.on.copy()
            top = 6 - 0.0016 * px * px
            c.tube([(s * px, top + 8, 62 - px * 0.3, r), (s * px, top - l * 0.5, 60 - px * 0.3, r * 0.7), (s * (px + 2), top - l, 54 - px * 0.3, 0.8)], k=0)
            teeth = np.maximum(teeth, smooth(-0.4, 0.4, c.on - np.maximum(before, 0)) * (lip < 2))
    c.soft = np.maximum(c.soft, teeth)
    c.tone = np.where(teeth > 0.5, 0.86, c.tone)
    c.done("jaw")


def maw():
    c = Clay(220, 190, 110, 60)
    x, y = c.x, c.y
    q = c.ball(0, 24, 0, 98, 92, 10, k=0)
    c.z = -40 * np.clip(1 - q, 0, 1)
    ridge = 0.5 + 0.5 * np.sin(np.hypot(x / 1.2, y - 10) * 0.28)
    c.fixed = np.zeros(x.shape + (3,)) + np.array([64, 10, 26.0]) + (ridge * smooth(1.0, 0.3, q))[..., None] * np.array([70, 14, 20])
    c.glow = 1.0 * np.exp(-((x / 40) ** 2 + ((y - 4) / 30) ** 2)) + 0.4 * np.exp(-((x / 80) ** 2 + ((y - 4) / 60) ** 2))
    c.done("maw", outline=3)
    c = Clay(120, 130, 60, 20)
    x, y = c.x, c.y
    along, across, on = c.tube([(0, 0, 0, 30), (0, 40, 14, 34), (0, 84, 16, 24), (0, 100, 8, 8)], k=0, flat=0.6)
    c.z -= 8 * np.exp(-(x / 4) ** 2)
    c.z += noise(x.shape, 10, 33) * 3
    c.fixed = np.zeros(x.shape + (3,)) + np.array([214, 74, 92.0]) * (0.75 + 0.35 * noise(x.shape, 16, 34))[..., None]
    c.done("tongue")


def horns():
    """The big horn on the right side; the left one is the same picture turned over."""
    c = Clay(330, 330, 40, 290)
    x, y = c.x, c.y
    a, v, on = c.tube([(0, 0, 0, 40), (62, -44, 10, 38), (138, -76, 10, 30), (206, -124, 0, 21), (240, -190, -10, 12), (236, -262, -20, 1.5)], k=0, n=16)
    wave = np.sin(a * 92 + 1.2 * np.cos(v * 2.2))
    c.z += (4.2 * (1 - a) + 0.6) * np.clip(wave, -0.4, 1) * np.sqrt(np.clip(1 - v * v, 0, 1))
    c.soft += 1
    c.tone = 0.10 + 0.95 * smooth(0.0, 0.9, a) + (noise(x.shape, 24, 41) - 0.5) * 0.5 - 0.22 * (wave < -0.6)
    c.done("horn", inner=0.3)
    c = Clay(170, 150, 20, 120)
    x, y = c.x, c.y
    a, v, on = c.tube([(0, 0, 0, 24), (50, -20, 6, 19), (98, -52, 0, 11), (130, -98, -8, 1.2)], k=0, n=14)
    wave = np.sin(a * 60 + np.cos(v * 2.2))
    c.z += 2.4 * (1 - a) * np.clip(wave, -0.4, 1) * np.sqrt(np.clip(1 - v * v, 0, 1))
    c.soft += 1
    c.tone = 0.12 + 0.9 * smooth(0.0, 0.9, a) + (noise(x.shape, 20, 42) - 0.5) * 0.4 - 0.2 * (wave < -0.6)
    c.done("horn_small", inner=0.3)


def web(c, tips, root, sag, k=0):
    """A skin between fingers: a fan of points. Returns inside distance."""
    from PIL import ImageDraw
    pts = [root]
    for i in range(len(tips) - 1):
        (x0, y0), (x1, y1) = tips[i], tips[i + 1]
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        mx, my = mx + (root[0] - mx) * sag, my + (root[1] - my) * sag
        for t in np.arange(16) / 16:
            u = 1 - t
            pts.append((u * u * x0 + 2 * u * t * mx + t * t * x1, u * u * y0 + 2 * u * t * my + t * t * y1))
    pts.append(tips[-1])
    im = Image.new("L", (c.x.shape[1], c.x.shape[0]))
    ImageDraw.Draw(im).polygon([((a + c.ox) * c.k, (b + c.oy) * c.k) for a, b in pts], fill=255)
    m = np.asarray(im) > 127
    return np.where(m, nd.distance_transform_edt(m), -nd.distance_transform_edt(~m)) / c.k


def fins():
    c = Clay(210, 230, 20, 120)
    x, y = c.x, c.y
    tips = [(70, -104), (138, -84), (176, -26), (166, 38), (118, 90), (40, 92)]
    on = web(c, tips, (0, 0), 0.32)
    c.join(np.zeros_like(x) + 2 * np.sin(np.arctan2(y, x) * 14), on, 0)
    for i, (a, b) in enumerate(tips[:-1]):
        c.tube([(0, 0, 0, 10), (a * 0.5, b * 0.5 - 4, 6, 6), (a * 1.0, b * 1.0, 2, 1.6)], k=4)
    q = np.hypot(x, y) / 170
    c.tone += (noise(x.shape, 26, 51) - 0.5) * 0.7 - 0.25 * smooth(0.5, 0, q)
    c.soft = 0.65 * smooth(0.25, 0.95, q)
    c.glow = 0.0 * x
    c.done("fin", inner=0.3)


def eyes():
    c = Clay(86, 70, 43, 35, 2.0)
    x, y = c.x, c.y
    q = np.sqrt(c.ball(0, 0, 0, 37, 29, 26, k=0))
    a = np.arctan2(y, x)
    fibre = 0.5 + 0.5 * np.sin(a * 40 + 4 * noise(x.shape, 16, 61))
    r = np.hypot(x, y) / 26
    iris = np.stack([255 - 40 * r, 224 - 150 * r ** 1.5, 60 - 40 * r], -1) * (0.78 + 0.3 * fibre * smooth(0.2, 0.6, r))[..., None]
    c.fixed = iris * (1 - 0.75 * smooth(0.8, 1.1, r))[..., None]
    c.glow = 0.62 * smooth(1.0, 0.3, r)
    c.done("eye", outline=2.4)
    c = Clay(26, 58, 13, 29, 2.0)
    slit = np.abs(c.x) / (7.5 * np.sqrt(np.clip(1 - (c.y / 25) ** 2, 1e-4, 1)))
    c.join(0 * c.x, np.where(np.abs(c.y) < 25, (1 - slit) * 7, -5), 0)
    c.fixed = np.zeros(c.x.shape + (3,)) + np.array([14, 6, 16.0])
    c.done("pupil", outline=0)
    c = Clay(20, 16, 10, 8, 2.0)
    c.ball(0, 0, 0, 7.5, 5.5, 1, k=0)
    c.fixed = np.zeros(c.x.shape + (3,)) + 255.0
    c.glow += 1
    c.done("shine", outline=0)
    c = Clay(104, 66, 52, 50, 2.0)
    x, y = c.x, c.y
    c.ball(0, 6, 0, 46, 46, 34, k=0)
    c.on = np.minimum(c.on, 8 - y - 0.004 * x * x)
    c.scales(8, 1.6, 63)
    c.tone += 0.12
    c.done("lid", outline=2.6)


def body():
    """Neck, breast and shoulders from the front. (0, 0) is where the neck meets the breast."""
    c = Clay(620, 620, 310, 350, 1.25)
    x, y = c.x, c.y
    ax = np.abs(x)
    c.tube([(0, -330, 10, 84), (0, -210, 0, 92), (0, -90, -10, 108), (0, 0, -10, 132)], k=0, flat=0.9)
    c.ball(0, 90, -40, 196, 170, 150, k=40)
    for s in SIDES:
        c.ball(s * 184, 70, -50, 104, 120, 116, s * 18, k=36)                  # shoulders
        c.ball(s * 70, 60, 20, 84, 96, 90, -s * 14, k=30)                      # breast
        c.tube([(s * 62, -170, 40, 22), (s * 84, -60, 40, 30), (s * 150, 0, 40, 30)], k=26)
        c.ball(s * 224, 180, -50, 66, 110, 90, k=30)
        for i in range(6):                                                     # spikes at the sides of the neck
            yy = -286 + i * 50
            r = 84 + i * 6
            c.tube([(s * (r - 18), yy, 10, 15), (s * (r + 14), yy - 14, 4, 9), (s * (r + 34 + i * 2), yy - 38, -4, 1.2)], k=7)
    wide = np.interp(y, [-330, -100, 40, 250], [40, 54, 88, 70])
    plate = ax < wide
    k = (y + 400 + 0.10 * ax * ax / 30) / 33
    f = k % 1
    belly = smooth(1.02, 0.94, ax / wide)
    c.z += belly * (8 + 12 * f ** 1.5 * (1 - smooth(0.93, 1.0, f)))
    c.scales(15 + 9 * smooth(-100, 120, y), 4.2, 71, where=1 - belly)
    c.soft = belly * 0.92 + 0.9 * smooth(0, 1, (ax - np.interp(y, [-330, -40], [104, 140])) / 10) * smooth(-58, -66, y)
    c.tone += (noise(x.shape, 70, 72) - 0.5) * 0.6 * (1 - belly) - belly * (0.16 - 0.34 * f + 0.45 * smooth(0.9, 1.0, f))
    c.tone -= 0.20 * smooth(120, 240, y)
    heat = np.exp(-(ax / (wide * 0.55)) ** 2) * smooth(0.12, 0.0, np.minimum(f, 1 - f)) * smooth(-300, -100, y) * smooth(230, 80, y)
    c.glow = 0.95 * heat
    c.done("body")


def wing():
    """The right wing seen from the front, spread. (0, 0) is the shoulder."""
    c = Clay(660, 600, 30, 330, 1.0)
    x, y = c.x, c.y
    wrist = (232, -214)
    tips = [(420, -300), (600, -150), (610, 60), (500, 200), (330, 250)]
    low = (60, 150)
    on = np.maximum(web(c, tips, wrist, 0.20), web(c, [tips[-1], low, (0, 0)], wrist, 0.10))
    on = np.maximum(on, web(c, [low, (0, 0), wrist], tips[-1], 0.0))
    c.join(-10 + 9 * np.sin(np.arctan2(y - wrist[1], x - wrist[0]) * 11) + 10 * (noise(x.shape, 60, 81) - 0.5), on, 0)
    q = np.hypot(x - wrist[0], y - wrist[1]) / 440
    vein = np.abs(noise(x.shape, 46, 82) - 0.5) * 2
    vein = np.exp(-(vein / 0.05) ** 2)
    c.z += 1.6 * vein
    c.tone += (noise(x.shape, 50, 83) - 0.5) * 0.5 + 0.10 + 0.24 * smooth(0.2, 0.9, q)
    c.soft = 0.30 * smooth(0.3, 1.0, q)
    c.glow = 0.12 * vein * smooth(0.15, 0.6, q)
    skin = c.on.copy()
    for (a, b), r in zip(tips, (15, 14, 13, 12, 11)):
        mx, my = (wrist[0] + a) / 2, (wrist[1] + b) / 2
        dx, dy = a - wrist[0], b - wrist[1]
        c.tube([(*wrist, 14, r), (mx + dy * 0.10, my - dx * 0.10, 18, r * 0.72), (a, b, 6, 2.2)], k=6)
        c.tube([(a - dx * 0.05, b - dy * 0.05, 8, 5), (a + dx * 0.05, b + dy * 0.05, 4, 1)], k=3)
    c.tube([(-20, 20, 24, 40), (60, -60, 30, 32), (150, -120, 30, 25), (wrist[0], wrist[1], 26, 22)], k=10)
    c.tube([(wrist[0] - 4, wrist[1] + 6, 26, 16), (wrist[0] + 6, wrist[1] - 40, 24, 9), (wrist[0] + 30, wrist[1] - 84, 10, 1.4)], k=5)
    bone = smooth(-1, 3, nd.gaussian_filter(c.z, 1) - 6)
    c.scales(13, 2.6, 84, where=bone)
    c.tone -= 0.14 * bone
    c.soft = c.soft * (1 - bone) + 0.9 * np.exp(-(np.hypot(x - wrist[0] - 28, y - wrist[1] + 76) / 26) ** 4)
    c.done("wing", inner=0.35)


def paw():
    """The right hand, holding on to the wall. (0, 0) is the wrist."""
    c = Clay(230, 210, 115, 70, 1.5)
    x, y = c.x, c.y
    c.ball(0, 6, 0, 78, 58, 60, k=0)
    c.ball(4, -14, -6, 66, 50, 56, k=20)
    claw = 0 * x
    for px, l, t in ((-66, 40, -12), (-24, 58, -4), (22, 58, 4), (64, 42, 12)):
        c.tube([(px * 0.8, 10, 44, 24), (px, 42, 58, 23), (px + t, 40 + l * 0.62, 44, 19)], k=9)
        c.ball(px, 40, 48, 22, 18, 32, k=7)
        before = c.on.copy()
        c.tube([(px + t * 0.9, 30 + l * 0.72, 56, 13), (px + t * 1.2, 40 + l, 56, 9), (px + t * 0.9, 58 + l * 1.12, 40, 1.2)], k=2)
        claw = np.maximum(claw, np.exp(-(np.maximum(0, np.abs(x - px - t * 1.1) - 9) / 3) ** 2) * smooth(38 + l * 0.72, 44 + l * 0.72, y))
    c.scales(14, 3.4, 91, where=1 - claw)
    c.tone += (noise(x.shape, 40, 92) - 0.5) * 0.5
    c.soft = claw
    c.tone = np.where(claw > 0.5, 0.25 + 0.6 * smooth(130, 90, y), c.tone)
    c.done("paw")


def collar():
    c = Clay(330, 120, 165, 40, 1.5)
    x, y = c.x, c.y
    a, v, on = c.tube([(-150, -20, 0, 13), (-80, 20, 30, 15), (0, 36, 44, 16), (80, 20, 30, 15), (150, -20, 0, 13)], k=0)
    link = np.abs((a * 15) % 1 - 0.5) * 2
    c.z += 6 * smooth(0.75, 0.5, link)
    c.fixed = np.zeros(x.shape + (3,)) + np.array([236, 176, 70.0]) * (0.55 + 0.55 * smooth(0.8, 0.5, link))[..., None] * (0.85 + 0.3 * noise(x.shape, 20, 95))[..., None]
    c.done("collar", outline=2.4)
    c = Clay(84, 100, 42, 50, 2.0)
    x, y = c.x, c.y
    d = np.maximum(np.abs(x) * 1.25 + np.abs(y) * 0.92 - 40, 0)
    on = 40 - (np.abs(x) * 1.25 + np.abs(y) * 0.92)
    c.join(np.minimum(on, 15) * 1.2, on, 0)
    inner = smooth(9, 12, on)
    c.fixed = np.array([236, 176, 70.0]) * (1 - inner[..., None]) + inner[..., None] * np.array([255, 244, 220.0])
    c.glow = inner * (0.75 + 0.25 * (x + y < -4))
    c.done("gem", outline=2.2, inner=0.2)


def wall():
    c = Clay(1000, 190, 500, 30, 1.0)
    x, y = c.x, c.y
    r = np.random.default_rng(7)
    grime = noise(x.shape, 40, 96)
    c.z[:] = LOW
    col = np.zeros(x.shape)
    rough = (noise(x.shape, 24, 97) - 0.5) * 9
    for row, (y0, y1) in enumerate(((-6, 46), (50, 104), (108, 162))):
        px = -520 + row * 33
        while px < 520:
            w = r.uniform(74, 128)
            d = np.minimum(np.minimum(x - px - 2, px + w - 2 - x), np.minimum(y - y0, y1 - y)) + rough
            c.join(np.clip(d, -4, 9) * 1.5 + r.uniform(-3, 3), np.where(d > -0.5, d + 3, -9), 0)
            col = np.where(d > 0, r.uniform(-0.15, 0.15), col)
            px += w
    c.on = np.maximum(c.on, np.minimum(y - 4, 9) * (y < 156) - 9 * (y >= 156))
    c.z = np.maximum(c.z, -12)
    c.z += grime * 9
    moss = smooth(0.56, 0.70, grime + 0.12 * smooth(40, -6, y))
    base = np.array([92, 84, 104.0]) * (0.75 + 0.55 * grime + col)[..., None]
    c.fixed = base * (1 - moss[..., None] * 0.7) + moss[..., None] * 0.7 * np.array([70, 104, 66.0])
    c.done("wall", outline=2)


ALL = (skull, snout, jaw, maw, horns, fins, eyes, body, wing, paw, collar, wall)
