"""Writes the dragon of the demo in the DragonBones format (JSON 5.5): dragon_ske.json, a page and an atlas for each skin, and dragon_n.png, which says how the
surface leans (red, green) and where it glows (blue). Everything is drawn and rigged by code: no outside art.

Usage: python make_dragon.py <output folder>       DRAGON_SS=1 makes a quick draft
"""
import json, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from art import *
from rig import *
import dragon_parts

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
FPS = 30
HEAD = -500                                                 # the middle of the head over the wall
os.makedirs(OUT, exist_ok=True)


# ---- pictures -----------------------------------------------------------------------------------------------------------------

# ---- skeleton -----------------------------------------------------------------------------------------------------------------

bone("root")
bone("all", "root")
bone("chest", "all", 0, -60, -90, 110, world=True)
bone("neck1", "chest", 0, -170, -90, 100, world=True)
bone("neck2", "neck1", 0, -270, -90, 100, world=True)
bone("neck3", "neck2", 0, -370, -90, 60, world=True)
bone("head", "neck3", 0, -430, 0, world=True)
bone("muzzle", "head")
bone("jaw", "head")
bone("throat", "head")
bone("charm", "chest", 0, -128, 0, world=True)

for side, s in (("r", 1), ("l", -1)):
    bone("wing_" + side, "chest", s * 130, -290, 0, world=True)
    BONES[-1]["transform"] = {**BONES[-1]["transform"]}
    if s < 0:                                               # the left wing is the right one turned over
        BONES[-1]["transform"]["scY"] = -1                  # its parent points up, so this is left and right
        WORLD[-1] = WORLD[INDEX["chest"]] @ mat(BONES[-1]["transform"]["x"], BONES[-1]["transform"]["y"], BONES[-1]["transform"]["skX"], 1, -1)
        turned = WORLD[-1]
        BONES[-1]["transform"]["skX"] += 180
        BONES[-1]["transform"]["skY"] += 180
        WORLD[-1] = WORLD[INDEX["chest"]] @ mat(BONES[-1]["transform"]["x"], BONES[-1]["transform"]["y"], BONES[-1]["transform"]["skX"], 1, -1)
    along = math.degrees(math.atan2(WRIST[1], WRIST[0]))
    bone("arm_" + side, "wing_" + side, 0, 0, along, float(np.hypot(*WRIST)))
    for i, t in enumerate(TIPS):
        d = t - WRIST
        bone(f"finger{i}_{side}", "arm_" + side, float(np.hypot(*WRIST)), 0, math.degrees(math.atan2(d[1], d[0])) - along, float(np.hypot(*d)) * 0.5)
        bone(f"tip{i}_{side}", f"finger{i}_{side}", float(np.hypot(*d)) * 0.5, 0, 0, float(np.hypot(*d)) * 0.5)
for side, s in (("r", 1), ("l", -1)): bone("paw_" + side, "root", s * 235, -10, 0, 0, s, 1)
bone("stone", "root")


# ---- the head: grids that turn like a solid -------------------------------------------------------------------------------------

PIVOT = np.array([0.0, 40.0, -30.0])


def turned(p, yaw, pitch):
    x, y, z = (p - PIVOT).T
    a, b = math.radians(yaw), math.radians(pitch)
    x, z = x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a)
    y, z = y * math.cos(b) + z * math.sin(b), z * math.cos(b) - y * math.sin(b)
    k = 1100 / (1100 - z)
    return np.stack([x * k + PIVOT[0], y * k + PIVOT[1]], 1)


class Sheet:
    """A surface: a grid over a part of the head, with the depth of every point."""

    def __init__(self, name, parent, x, y, w, h, nx, ny, depth):
        self.name, self.x, self.y, self.w, self.h, self.nx, self.ny = name, x, y, w, h, nx, ny
        g = [(x - w + 2 * w * i / nx, y - h + 2 * h * j / ny) for j in range(ny + 1) for i in range(nx + 1)]
        self.points = np.array([(a, b, depth(a, b)) for a, b in g], float)
        INDEX[name] = len(BONES)
        self.rest = turned(self.points, 0, 0)
        up = WORLD[INDEX[parent]]
        self.off = np.array([up[0, 2], up[1, 2] - HEAD])
        BONES.append(dict(name=name, type="surface", parent=parent, segmentX=nx, segmentY=ny, vertices=[round(float(v), 2) for v in (self.rest - self.off).ravel()]))
        WORLD.append(None)

    def moved(self, yaw, pitch):
        return [round(float(v), 2) for v in (turned(self.points, yaw, pitch) - self.rest).ravel()]

    def at(self, x, y):
        """From the drawing to the surface's own space, where the grid is a square from -200 to 200."""
        return (x - self.x) / self.w * 200, (y - self.y) / self.h * 200


def face(x, y):
    """How far the face comes towards us: a smooth shape, so that no grid ever folds over."""
    return float(np.interp(y, [-260, -200, -120, 0, 120, 205], [-40, 5, 66, 112, 146, 140])) - 0.0034 * x * x + 16 * math.exp(-(x / 50) ** 2)


def nose(x, y):
    return face(x, min(y, 170)) + float(smooth(20, 130, y)) * 62 - 0.0022 * x * x


def chin(x, y):
    return 150 - 0.0055 * x * x - 0.35 * max(0, y - 230)


for f in dragon_parts.ALL: f()
pages(OUT, "dragon")
SHEETS = [
    Sheet("face_back", "head", 0, -130, 370, 310, 12, 10, lambda x, y: 24 - 0.0004 * x * x - 0.10 * max(0, -150 - y)),
    Sheet("face_maw", "throat", 0, 189, 120, 110, 4, 4, lambda x, y: 92),
    Sheet("face_jaw", "jaw", 0, 250, 135, 105, 8, 6, chin),
    Sheet("face", "head", 0, -5, 200, 210, 10, 10, face),
    Sheet("face_nose", "muzzle", 0, 145, 135, 125, 8, 8, nose),
]
SHEET = {s.name: s for s in SHEETS}
for side, s in (("r", 1), ("l", -1)):
    for what, dx, dy in (("pupil", 0, 0), ("lid", 0, -40)):
        x, y = SHEET["face"].at(s * 78, -2 + dy)
        bone(f"{what}_{side}", "head")                      # its place is on the surface
        BONES[-1].update(parent="face", transform=dict(x=round(x, 2), y=round(y, 2), **({} if what == "pupil" else dict(skX=s * -17, skY=s * -17, scY=0.62))))


# ---- pictures on it ---------------------------------------------------------------------------------------------------------------

for side, s in (("l", -1), ("r", 1)):
    slot("wing_" + side, "root", grid(12, 11, "wing", lambda x, y, s=s: (s * (130 + x), -290 + y), wing_weights(side)))
up = chain(["chest", "neck1", "neck2", "neck3"], [0, 170, 270, 370], 60)
slot("body", "root", grid(8, 12, "body", lambda x, y: (x, y - 170), lambda x, y: up(170 - y)))
slot("charm", "charm", dict(type="armature", name="charm"))
for side, s in (("l", -1), ("r", 1)):
    on = lambda ox, oy, s=s: (lambda x, y: SHEET["face_back"].at(s * (ox + x), oy + y))
    slot("fin_" + side, "face_back", grid(5, 5, "fin", on(110, 30)))
    slot("horn_small_" + side, "face_back", grid(4, 4, "horn_small", on(92, -70)))
    slot("horn_" + side, "face_back", grid(7, 7, "horn", on(58, -110)))
slot("maw", "face_maw", grid(4, 4, "maw", lambda x, y: SHEET["face_maw"].at(x, y + 165)))
slot("tongue", "face_maw", grid(2, 4, "tongue", lambda x, y: SHEET["face_maw"].at(x, y + 178)))
slot("jaw", "face_jaw", grid(8, 6, "jaw", lambda x, y: SHEET["face_jaw"].at(x, y + 205)))
slot("skull", "face", grid(10, 10, "skull", lambda x, y: SHEET["face"].at(x, y)))
for side, s in (("l", -1), ("r", 1)):
    slot("eye_" + side, "face", grid(2, 2, "eye", lambda x, y, s=s: SHEET["face"].at(s * 78 + x, y - 2)))
    slot("pupil_" + side, "pupil_" + side, picture("pupil"))
    slot("shine_" + side, "face", grid(1, 1, "shine", lambda x, y, s=s: SHEET["face"].at(s * 78 - 9 + x, y - 12)))
    d = picture("lid")
    d["transform"]["y"] = round(d["transform"]["y"] + 40, 3)
    slot("lid_" + side, "lid_" + side, d)
slot("snout", "face_nose", grid(8, 8, "snout", lambda x, y: SHEET["face_nose"].at(x, y + 120)))
slot("hit_head", "head", dict(type="boundingBox", name="head", subType="ellipse", width=300, height=440, transform=dict(y=0)))
slot("hit_body", "chest", dict(type="boundingBox", name="body", subType="rectangle", width=330, height=430, transform=dict(x=90)))
slot("wall_l", "stone", picture("wall"))
SHOWS["wall_l"][0]["transform"]["x"] -= 498
slot("wall_r", "stone", picture("wall"))
SHOWS["wall_r"][0]["transform"].update(x=498, scX=-1)
for side in "lr": slot("paw_" + side, "paw_" + side, picture("paw"))


# ---- animations -------------------------------------------------------------------------------------------------------------------

def wings(frames, lift, fan, curl, step=3):
    """lift: the whole wing, up is less; fan: how far the fingers open; curl: how the tips bend; all functions of time and delay."""
    out = []
    for side in "lr":
        out.append(dict(name="arm_" + side, **turn(lambda t: lift(t, 0.0), frames, step)))
        for i in range(5):
            out.append(dict(name=f"finger{i}_{side}", **turn(lambda t, i=i: fan(t, 0.04 + 0.02 * i) * (i - 1.2) * 0.9 + 0.35 * lift(t, 0.08), frames, step)))
            out.append(dict(name=f"tip{i}_{side}", **turn(lambda t, i=i: curl(t, 0.12 + 0.02 * i), frames, step)))
    return out


ANIMS.append(dict(name="idle", duration=120, playTimes=0, fadeInTime=0.4, bone=[
    dict(name="chest", **size(lambda t: (1 + 0.012 * wave(t), 1 + 0.022 * wave(t)), 120)),
    dict(name="neck1", **turn(lambda t: 1.2 * wave(t, 0.2), 120)),
    dict(name="neck2", **turn(lambda t: -1.6 * wave(t, 0.3), 120)),
    *wings(120, lambda t, d: 3.5 * wave(t, 0.1 + d), lambda t, d: 2.2 * wave(t, 0.3 + d), lambda t, d: 5 * wave(t, 0.35 + d), 6)]))
ANIMS.append(dict(name="flap", duration=36, playTimes=0, fadeInTime=0.25, bone=[
    dict(name="all", **move(lambda t: (0, 10 * wave(t, 0.30)), 36, 3)),
    dict(name="neck1", **turn(lambda t: 1.0 * wave(t, 0.5), 36, 3)),
    *wings(36, lambda t, d: 4 - 24 * wave(t, d), lambda t, d: 4 + 7 * wave(t, 0.1 + d), lambda t, d: 16 * wave(t, 0.10 + d))]))


ANIMS.append(dict(name="roar", duration=66, playTimes=1, fadeInTime=0.15, frame=[dict(duration=17), dict(duration=49, events=[dict(name="roar")])], bone=[
    dict(name="neck1", **turn(lambda t: 1.4 * wave(t, 0, 9) * piece(t, (0, 0), (0.28, 0), (0.36, 1), (0.8, 0.8), (1, 0)), 66, 1)),
    dict(name="neck2", **size(lambda t: (piece(t, (0, 1), (0.22, 0.84), (0.34, 1.12), (0.8, 1.08), (1, 1)), 1), 66, 3)),
    dict(name="chest", **size(lambda t: (piece(t, (0, 1), (0.22, 0.95), (0.34, 1.05), (0.8, 1.04), (1, 1)), piece(t, (0, 1), (0.22, 1.05), (0.34, 1.0), (1, 1))), 66, 3)),
    *wings(66, lambda t, d: piece(t - d * 0.6, (0, 0), (0.22, 16), (0.36, -26), (0.8, -20), (1, 0)), lambda t, d: piece(t - d * 0.6, (0, 0), (0.22, -8), (0.38, 9), (0.8, 7), (1, 0)), lambda t, d: piece(t - d * 0.6, (0, 0), (0.24, 14), (0.38, -12), (0.8, -6), (1, 0)))]))
paw = lambda f, n: [dict(name="paw_" + s, **move(lambda t, s=s: f(t if s == "l" else t - 0.07), n, 1)) for s in "lr"]
low = {n["name"]: i for i, n in enumerate(SLOTS)}
down = 2                                                    # the paws wait behind the two stones
ANIMS.append(dict(name="rise", duration=90, playTimes=1, fadeInTime=0, frame=[dict(duration=17, events=[]), dict(duration=43, events=[dict(name="slam", strings=["l"])]), dict(duration=30, events=[dict(name="up")])],
                  zOrder=dict(frame=[dict(duration=13, zOrder=[low["wall_l"], down, low["wall_r"], down]), dict(duration=77, zOrder=[])]), bone=[
    dict(name="all", **move(lambda t: (0, piece(t, (0, 980), (0.14, 900), (0.62, -34), (0.78, 8), (1, 0))), 90, 2)),
    dict(name="neck1", **turn(lambda t: piece(t, (0, 0), (0.3, -5), (0.6, 4), (1, 0)), 90, 3)),
    *paw(lambda t: (0, piece(t, (0, 250), (0.12, -58), (0.15, -58), (0.19, 6), (0.24, 0))), 90),
    *wings(90, lambda t, d: piece(t - d, (0, 60), (0.45, 52), (0.68, -22), (0.86, 5), (1, 0)), lambda t, d: piece(t - d, (0, -24), (0.45, -22), (0.72, 8), (0.88, -1), (1, 0)), lambda t, d: piece(t - d, (0, 30), (0.5, 26), (0.74, -14), (0.9, 3), (1, 0)))]))
ANIMS.append(dict(name="sink", duration=48, playTimes=1, fadeInTime=0.2, zOrder=dict(frame=[dict(duration=12, zOrder=[]), dict(duration=36, zOrder=[low["wall_l"], down, low["wall_r"], down])]), bone=[
    dict(name="all", **move(lambda t: (0, piece(t, (0, 0), (0.14, -34), (0.9, 980), (1, 980))), 48, 2)),
    *paw(lambda t: (0, piece(t, (0, 0), (0.24, -60), (0.6, 260), (1, 260))), 48),
    *wings(48, lambda t, d: piece(t - d, (0, 0), (0.18, -22), (0.6, 56), (1, 60)), lambda t, d: piece(t - d, (0, 0), (0.6, -22), (1, -24)), lambda t, d: piece(t - d, (0, 0), (0.6, 26), (1, 30)))]))

# The look: made of others, each of which the game steers. They add up.
YAW, PITCH = 30, 22


ANIMS += [
    dict(name="turn_x", duration=40, playTimes=0, timeline=[dict(name=s.name, type=50, frame=steps(lambda v, s=s: dict(value=s.moved(v * YAW, 0)))) for s in SHEETS],
         bone=[dict(name="neck3", rotateFrame=steps(lambda v: dict(rotate=round(5 * v, 2)))), dict(name="head", translateFrame=steps(lambda v: dict(x=round(20 * v, 2), y=round(4 * v * v, 2))), rotateFrame=steps(lambda v: dict(rotate=round(-1.5 * v, 2))))]),
    dict(name="turn_y", duration=40, playTimes=0, timeline=[dict(name=s.name, type=50, frame=steps(lambda v, s=s: dict(value=s.moved(0, v * PITCH)))) for s in SHEETS],
         bone=[dict(name="head", translateFrame=steps(lambda v: dict(x=0, y=round(26 * v, 2))))]),
    dict(name="eye_x", duration=40, playTimes=0, bone=[dict(name="pupil_" + s, translateFrame=steps(lambda v: dict(x=round(15 * v, 2), y=0))) for s in "lr"]),
    dict(name="eye_y", duration=40, playTimes=0, bone=[dict(name="pupil_" + s, translateFrame=steps(lambda v: dict(x=0, y=round(9 * v, 2)))) for s in "lr"]),
    dict(name="mouth", duration=10, playTimes=0, bone=[
        dict(name="jaw", translateFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, y=66)], scaleFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, x=1.04, y=1.05)]),
        dict(name="muzzle", translateFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, y=-13)]), dict(name="throat", translateFrame=[dict(duration=10, tweenEasing=0, y=-26), dict(duration=0, y=6)])]),
    dict(name="blink", duration=10, playTimes=0, bone=[dict(name="lid_" + s, scaleFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, x=1, y=2.3)]) for s in "lr"]),
]
ANIMS.append(dict(name="look", type="tree", duration=30, playTimes=0, fadeInTime=0, timeline=[dict(name=n, type=40, frame=[dict(duration=30, value=v)]) for n, v in (("turn_x", 0.5), ("turn_y", 0.5), ("eye_x", 0.5), ("eye_y", 0.5), ("mouth", 0), ("blink", 0))]))

# ---- the file ---------------------------------------------------------------------------------------------------------------------

skins = skins_of()
dragon = dict(type="Armature", name="dragon", frameRate=FPS, bone=BONES, slot=SLOTS, skin=skins, animation=ANIMS, defaultActions=[dict(gotoAndPlay="idle")])
g = picture("gem")
g.update(name="gem", path="ember/gem")
charm = dict(type="Armature", name="charm", frameRate=FPS, bone=[dict(name="ring", transform=dict(y=-44)), dict(name="gem", parent="ring", transform=dict(y=44))], slot=[dict(name="gem", parent="gem")], skin=[dict(name="", slot=[dict(name="gem", display=[g])])],
             animation=[dict(name="glow", duration=60, playTimes=0, bone=[dict(name="ring", **turn(lambda t: 5 * wave(t), 60))], slot=[dict(name="gem", colorFrame=[dict(duration=30, tweenEasing=0, value=dict(rM=78, gM=70, bM=70)), dict(duration=30, tweenEasing=0, value=dict(rO=30, gO=24)), dict(duration=0, value=dict(rM=78, gM=70, bM=70))])])],
             defaultActions=[dict(gotoAndPlay="glow")])
with open(os.path.join(OUT, "dragon_ske.json"), "w", newline="\n") as f:
    json.dump(dict(frameRate=FPS, name="dragon", version="5.5", compatibleVersion="5.5", armature=[dragon, charm]), f, separators=(",", ":"))
print(len(BONES), "bones", len(SHEETS), "surfaces", len(SLOTS), "slots", sum(len(d.get("uvs", [])) // 2 for r in SHOWS.values() for d in r), "mesh points")
for f in sorted(os.listdir(OUT)): print(f, os.path.getsize(os.path.join(OUT, f)) // 1024, "KB")
