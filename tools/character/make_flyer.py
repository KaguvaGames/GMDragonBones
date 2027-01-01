"""Writes the flying dragon with its rider and the beacon tower in the DragonBones format: flyer_ske.json, a page and an atlas for each skin, and flyer_n.png
(how the surface leans, and where it glows). Everything is drawn and rigged by code: no outside art.

Usage: python make_flyer.py <output folder>       DRAGON_SS=1 makes a quick draft
"""
import sys
from art import *
from rig import *
import flyer_parts

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)
for f in flyer_parts.ALL: f()
pages(OUT, "flyer")
FAR = dict(rM=46, gM=42, bM=56)                             # what is on the other side is darker


def pic(name, x=0, y=0, scale=1.0, angle=0, flip=1):
    """A picture with its own (0, 0) at x, y."""
    p = PARTS[name]
    cx, cy = (p["w"] / 2 - p["ox"]) * scale * flip, (p["h"] / 2 - p["oy"]) * scale
    a = math.radians(angle)
    k = scale / p["res"]
    t = dict(x=x + cx * math.cos(a) - cy * math.sin(a), y=y + cx * math.sin(a) + cy * math.cos(a), skX=angle, skY=angle, scX=k * flip, scY=k)
    return dict(name=name, transform={n: round(v, 4) for n, v in t.items()})


# ---- the knight -----------------------------------------------------------------------------------------------------------------

bone("hip")
bone("back", "hip", 0, -4)
bone("neck", "back", 2, -64)
bone("arm", "back", 0, -46)
for i in range(3): bone(f"cloak{i}", f"cloak{i - 1}" if i else "back", 44 if i else -4, 0 if i else -58, 0 if i else 180, 44)
slot("cloak", "hip", grid(8, 3, "cloak", lambda x, y: (x - 2, y - 58), lambda x, y, f=chain(["cloak0", "cloak1", "cloak2"], [0, 44, 90], 24): f(-x)))
slot("knight", "back", pic("knight", 0, 4))
slot("helmet", "neck", pic("helmet"))
slot("sword", "arm", pic("sword"))
cloak = lambda n, k: [dict(name=f"cloak{i}", **turn(lambda t, i=i: k * (4 + 5 * i) * wave(t, 0.14 * i, 2) + 3 * k * wave(t, 0.1 * i, 5), n, 2)) for i in range(3)]
ANIMS.append(dict(name="ride", duration=60, playTimes=0, fadeInTime=0.3, bone=[dict(name="back", **turn(lambda t: 6 + 3 * wave(t, 0.1), 60)), dict(name="neck", **turn(lambda t: -4 - 3 * wave(t, 0.2), 60)), dict(name="arm", **turn(lambda t: 34 + 4 * wave(t, 0.25), 60)), *cloak(60, 1)]))
ANIMS.append(dict(name="cheer", duration=60, playTimes=0, fadeInTime=0.25, bone=[dict(name="back", **turn(lambda t: -8 + 3 * wave(t, 0.1), 60)), dict(name="neck", **turn(lambda t: -8 - 3 * wave(t, 0.2), 60)), dict(name="arm", **turn(lambda t: -66 + 9 * wave(t, 0.25, 2), 60)), *cloak(60, 1.5)]))
KNIGHT = armature("knight", "ride", plain=True)

# ---- the tower ------------------------------------------------------------------------------------------------------------------

bone("root")
bone("fire", "root", 0, -96)
for i in range(3): bone(f"flag{i}", f"flag{i - 1}" if i else "root", 52 if i else 0, 0 if i else 62, 0 if i else 90, 52)
slot("basket", "root", pic("basket", 0, -8))
slot("tower", "root", pic("tower"))
slot("flag", "root", grid(4, 8, "banner", lambda x, y: (x, y + 62), lambda x, y, f=chain(["flag0", "flag1", "flag2"], [0, 52, 110], 28): f(y)))
ANIMS.append(dict(name="wind", duration=90, playTimes=0, bone=[dict(name=f"flag{i}", **turn(lambda t, i=i: 3 + (2.5 + 3 * i) * wave(t, 0.15 * i, 2), 90)) for i in range(3)]))
TOWER = armature("tower", "wind", plain=True)

# ---- the dragon: drawn straight, then bent by its bones ---------------------------------------------------------------------------

bone("root")
bone("body", "root", length=60)
bone("chest", "body", 60, 0, 0, 90)
for i, x in enumerate((150, 212, 274)): bone(f"neck{i}", f"neck{i - 1}" if i else "chest", x, 0, 0, 62, world=True)
bone("head", "neck2", 344, 0, 0, 200, world=True)
bone("jaw", "head", 22, 34, 0, 150)
bone("tongue", "jaw", 34, -6)
bone("ear", "head", 6, 4)
bone("pupil", "head", 92, -25)
bone("lid", "head", 90, -42)
TAIL = [-110, -200, -290, -380, -470, -560]
for i, x in enumerate(TAIL): bone(f"tail{i}", f"tail{i - 1}" if i else "body", x, 0, 180, 90, world=True)
bone("seat", "chest", 146, -72, 0, world=True)
WINGS = {"near": (34, -34, 0.96), "far": (74, -50, 0.90)}
for w, (wx, wy, k) in WINGS.items():
    bone("wing_" + w, "chest", wx, wy, 0, world=True)
    a, b = np.array([-WRIST[0], WRIST[1]]) * k, [np.array([-t[0], t[1]]) * k for t in TIPS]
    along = math.degrees(math.atan2(a[1], a[0]))
    bone("arm_" + w, "wing_" + w, 0, 0, along, float(np.hypot(*a)))
    for i, t in enumerate(b):
        d = t - a
        half = float(np.hypot(*d)) * 0.5
        bone(f"finger{i}_{w}", "arm_" + w, float(np.hypot(*a)), 0, math.degrees(math.atan2(d[1], d[0])) - along, half)
        bone(f"tip{i}_{w}", f"finger{i}_{w}", half, 0, 0, half)
LEGS = {"hind_near": ("body", -104, 28, 1.0), "hind_far": ("body", -70, 22, 0.92), "fore_near": ("chest", 104, 44, 0.80), "fore_far": ("chest", 134, 38, 0.74)}
for n, (up, x, y, k) in LEGS.items():
    bone(n, up, x, y, 90, 118, world=True, sx=k, sy=k)
    bone(n + "_foot", n, 118, 8, 0, 112)
for n, x in (("near", 190), ("far", 215)): bone("grab_" + n, "root", x, 190)       # where a front foot reaches, once the game asks for it


def wing_slot(w):
    wx, wy, k = WINGS[w]
    slot("wing_" + w, "root", grid(12, 11, "wing", lambda x, y: (wx - x * k, wy + y * k), wing_weights(w)), **(dict(color=FAR) if w == "far" else {}))


def leg_slot(n):
    dark = dict(color=FAR) if "far" in n else {}
    slot(n + "_foot", n + "_foot", pic("foot", angle=-90), **dark)
    slot(n, n, pic("thigh", angle=-90), **dark)


wing_slot("far")
leg_slot("hind_far")
leg_slot("fore_far")
line_of = chain(["tail5", "tail4", "tail3", "tail2", "tail1", "tail0", "body", "chest", "neck0", "neck1", "neck2"], [-900, -560, -470, -380, -290, -200, -110, 60, 150, 212, 274], 32)
slot("torso", "root", grid(44, 4, "torso", lambda x, y: (x, y), lambda x, y: line_of(x)))
slot("saddle", "seat", pic("saddle", 0, 0, 0.84))
slot("knight", "seat", dict(type="armature", name="knight", transform=dict(x=2, y=-18, scX=0.92, scY=0.92)))
leg_slot("hind_near")
leg_slot("fore_near")
slot("horn_far", "head", pic("horn", 30, -44, 0.52, -26, -1), color=FAR)
slot("throat", "root", grid(4, 1, "throat", lambda x, y: (344 + 22 + x, 30 + y * 0.22), lambda x, y: {"head": 1.0} if y < 0 else {"jaw": 1.0}))
slot("tongue", "tongue", pic("tongue", 0, 0, 0.9))
slot("jaw", "jaw", pic("jaw"))
slot("head", "head", pic("head"))
slot("eye", "head", pic("eye", 90, -25))
slot("pupil", "pupil", pic("pupil"))
slot("lid", "lid", pic("lid", 0, 17))
slot("ear", "ear", pic("fin", 0, 0, 0.56, 4, -1))
slot("horn_small", "head", pic("horn_small", 0, -34, 0.66, -34, -1))
slot("horn", "head", pic("horn", 12, -50, 0.58, -30, -1))
wing_slot("near")
slot("hit_head", "head", dict(type="boundingBox", name="head", subType="ellipse", width=330, height=170, transform=dict(x=90)))
slot("hit_body", "body", dict(type="boundingBox", name="body", subType="ellipse", width=420, height=210))

# how it holds itself; the meshes above were made for the straight pose
REST = dict(chest=-5, neck0=-30, neck1=-24, neck2=4, head=50, tail0=-7, tail1=-3, tail2=5, tail3=9, tail4=9, tail5=6, wing_near=0, seat=8, arm_near=24, arm_far=30, lid=0, ear=0,
            hind_near=42, hind_near_foot=48, hind_far=30, hind_far_foot=52, fore_near=34, fore_near_foot=64, fore_far=22, fore_far_foot=66)
for b in BONES:
    if REST.get(b["name"]):
        t = b.setdefault("transform", {})
        for k in ("skX", "skY"): t[k] = round(t.get(k, 0) + REST[b["name"]], 3)
    if b["name"] == "lid": b["transform"]["scY"] = 0.5


def flap(frames, beat, sweep, fan, curl, step=2):
    """beat: 1 is a wing held up, 0 seen on its edge, -1 down. sweep: forward. fan: how far the fingers open. curl: how the tips bend."""
    out = []
    for w, late in (("near", 0.0), ("far", 0.02)):
        out.append(dict(name="wing_" + w, **size(lambda t: (1 + 0.10 * (1 - abs(beat(t - late))), beat(t - late)), frames, step)))
        out.append(dict(name="arm_" + w, **turn(lambda t: sweep(t - late), frames, step)))
        for i in range(5):
            out.append(dict(name=f"finger{i}_{w}", **turn(lambda t, i=i: -fan(t - late - 0.03 - 0.015 * i) * (i - 1.2), frames, step)))
            out.append(dict(name=f"tip{i}_{w}", **turn(lambda t, i=i: -curl(t - late - 0.05 - 0.015 * i), frames, step)))
    return out


def swim(frames, k, n=1, step=3):
    """A wave that runs from the neck to the end of the tail."""
    out = [dict(name=f"tail{i}", **turn(lambda t, i=i: k * (2.0 + 1.5 * i) * wave(t, 0.10 + 0.13 * i, n), frames, step)) for i in range(6)]
    return out + [dict(name=f"neck{i}", **turn(lambda t, i=i: k * 2.2 * wave(t, 0.25 - 0.1 * i, n), frames, step)) for i in range(3)] + [dict(name="head", **turn(lambda t: -k * 4.5 * wave(t, 0.16, n), frames, step))]


def legs(frames, k, more=lambda n: 0.0, step=4):
    return [q for i, n in enumerate(LEGS) for q in (dict(name=n, **turn(lambda t: k * 4 * wave(t, 0.12 * i) + more(n), frames, step)), dict(name=n + "_foot", **turn(lambda t: k * 8 * wave(t, 0.12 * i + 0.15) + more(n) * 0.5, frames, step)))]


# down is quick and strong, up is slower
stroke = lambda t: math.cos(2 * math.pi * (t % 1) + 0.55 * math.sin(2 * math.pi * (t % 1)))
ANIMS.append(dict(name="fly", duration=38, playTimes=0, fadeInTime=0.35, frame=[dict(duration=10), dict(duration=28, events=[dict(name="beat")])], bone=[
    dict(name="body", **move(lambda t: (0, -20 * math.cos(2 * math.pi * (t - 0.18))), 38, 2), **turn(lambda t: 2.2 * wave(t, 0.1), 38, 2)),
    *flap(38, lambda t: 0.17 + 0.83 * stroke(t), lambda t: 4 + 15 * wave(t, 0.02), lambda t: 1.5 + 4.5 * wave(t, 0.0), lambda t: -20 * wave(t, 0.02)), *swim(38, 1.0), *legs(38, 1.0),
    dict(name="ear", **turn(lambda t: 7 * wave(t, 0.3), 38, 3))]))
ANIMS.append(dict(name="glide", duration=80, playTimes=0, fadeInTime=0.5, bone=[
    dict(name="body", **move(lambda t: (0, 7 * wave(t)), 80), **turn(lambda t: 1.2 * wave(t, 0.2), 80)),
    *flap(80, lambda t: 0.60 + 0.05 * wave(t, 0.1), lambda t: -15 + 2 * wave(t, 0.2), lambda t: 5 + 1.0 * wave(t, 0.1), lambda t: 7 + 3 * wave(t, 0.2, 4), 4), *swim(80, 0.55), *legs(80, 0.5, lambda n: 14),
    dict(name="ear", **turn(lambda t: -12 + 4 * wave(t, 0.3, 4), 80, 4))]))
ANIMS.append(dict(name="roar", duration=66, playTimes=1, fadeInTime=0.15, frame=[dict(duration=19), dict(duration=47, events=[dict(name="roar")])], bone=[
    dict(name="body", **turn(lambda t: piece(t, (0, 0), (0.22, 7), (0.36, -20), (0.8, -16), (1, 0)), 66, 2)),
    dict(name="neck0", **turn(lambda t: piece(t, (0, 0), (0.22, -26), (0.36, 14), (0.8, 10), (1, 0)), 66, 2)), dict(name="neck1", **turn(lambda t: piece(t, (0, 0), (0.22, -18), (0.36, 10), (0.8, 8), (1, 0)), 66, 2)),
    dict(name="head", **turn(lambda t: piece(t, (0, 0), (0.22, 34), (0.36, -22), (0.8, -18), (1, 0)) + 1.6 * wave(t, 0, 11) * piece(t, (0, 0), (0.3, 0), (0.4, 1), (0.8, 0.8), (1, 0)), 66, 1)),
    *flap(66, lambda t: piece(t % 1, (0, 1), (0.22, 0.82), (0.36, 1.08), (0.8, 1.02), (1, 1)), lambda t: piece(t % 1, (0, 4), (0.22, -16), (0.36, 26), (0.8, 22), (1, 4)), lambda t: piece(t % 1, (0, 1), (0.22, -5), (0.38, 7), (0.8, 6), (1, 1)), lambda t: piece(t % 1, (0, 0), (0.24, 14), (0.38, -12), (0.8, -6), (1, 0))),
    *[dict(name=f"tail{i}", **turn(lambda t, i=i: piece(t, (0, 0), (0.26, -5), (0.42, 9), (0.8, 6), (1, 0)), 66, 3)) for i in range(6)], *legs(66, 0.4, lambda n: -24.0 if "fore" in n else -8.0)]))

# what the game steers: it adds up with the rest
ANIMS += [
    dict(name="look", duration=40, playTimes=0, bone=[dict(name=n, rotateFrame=steps(lambda v, k=k: dict(rotate=round(k * v, 2)))) for n, k in (("neck0", 9), ("neck1", 13), ("neck2", 13), ("head", 9))]),
    dict(name="bend", duration=40, playTimes=0, bone=[dict(name=n, rotateFrame=steps(lambda v, k=k: dict(rotate=round(k * v, 2)))) for n, k in (("chest", 5), ("neck0", 5), *((f"tail{i}", 7) for i in range(6)))]),
    dict(name="eye", duration=40, playTimes=0, bone=[dict(name="pupil", translateFrame=steps(lambda v: dict(x=round(6 - 2 * abs(v), 2), y=round(6 * v, 2))))]),
    dict(name="mouth", duration=10, playTimes=0, bone=[dict(name="jaw", rotateFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, rotate=37)]), dict(name="tongue", rotateFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, rotate=-13)]),
                                                       dict(name="head", rotateFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, rotate=-11)])]),
    dict(name="blink", duration=10, playTimes=0, bone=[dict(name="lid", scaleFrame=[dict(duration=10, tweenEasing=0), dict(duration=0, x=1, y=2.2)])]),
]
grabs = lambda n, w: dict(name="grab_" + n, frame=[dict(duration=10, tweenEasing=0, weight=0, bendPositive=True), dict(duration=0, weight=1, bendPositive=True)][w:])
ANIMS += [dict(name="grab_" + n, duration=10, playTimes=0, ik=[grabs(n, 0)]) for n in ("near", "far")]
ANIMS.append(dict(name="steer", type="tree", duration=30, playTimes=0, fadeInTime=0, timeline=[dict(name=n, type=40, frame=[dict(duration=30, value=v)]) for n, v in (("look", 0.5), ("bend", 0.5), ("eye", 0.5), ("mouth", 0), ("blink", 0), ("grab_near", 0), ("grab_far", 0))]))
FLYER = armature("flyer", "fly", ik=[dict(name="grab_" + n, bone=f"fore_{n}_foot", target="grab_" + n, chain=1, bendPositive=True, weight=0) for n in ("near", "far")])
# parts of a skin as skins of their own, to put on over another: "frost wings"
GROUPS = dict(wings=("wing_near", "wing_far"), head=("head", "jaw", "throat", "tongue", "eye", "pupil", "lid", "ear", "horn", "horn_small", "horn_far"),
              body=("torso", *(n + e for n in LEGS for e in ("", "_foot"))))
rows = FLYER["skin"][1]["slot"]
for skin in SKINS:
    for g, names in GROUPS.items():
        FLYER["skin"].append(dict(name=f"{skin} {g}", slot=json.loads(json.dumps([q for q in rows if q["name"] in names]).replace("frost/", skin + "/"))))

n = [a.pop("points") for a in (FLYER, KNIGHT, TOWER)]
with open(os.path.join(OUT, "flyer_ske.json"), "w", newline="\n") as f:
    json.dump(dict(frameRate=30, name="flyer", version="5.5", compatibleVersion="5.5", armature=[FLYER, KNIGHT, TOWER]), f, separators=(",", ":"))
for a, k in zip((FLYER, KNIGHT, TOWER), n): print(a["name"], len(a["bone"]), "bones", len(a["slot"]), "slots", k, "mesh points")
for f in sorted(os.listdir(OUT)): print(f, os.path.getsize(os.path.join(OUT, f)) // 1024, "KB")
