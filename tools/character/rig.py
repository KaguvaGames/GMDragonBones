"""What both dragons share: the pages with the pictures, and the bones, slots, meshes and keys of the DragonBones format."""
import json, math, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from art import *


# ---- pictures -----------------------------------------------------------------------------------------------------------------

def pack(names, width):
    rects, bottom = {}, 0
    for n in sorted(names, key=lambda n: (-PARTS[n]["alpha"].size, n)):
        h, w = PARTS[n]["alpha"].shape
        xs = sorted({2} | {r[0] + r[2] + 4 for r in rects.values()})
        ys = sorted({2} | {r[1] + r[3] + 4 for r in rects.values()})
        free = lambda x, y: x + w + 2 <= width and all(x + w + 4 <= r[0] or r[0] + r[2] + 4 <= x or y + h + 4 <= r[1] or r[1] + r[3] + 4 <= y for r in rects.values())
        x, y = next((x, y) for y in ys for x in xs if free(x, y))
        rects[n] = (x, y, w, h)
        bottom = max(bottom, y + h + 2)
    height = 1
    while height < bottom: height *= 2
    return rects, height


def pages(out, name, width=2048):
    rects, height = pack(list(PARTS), width)
    alpha, nrm = np.zeros((height, width)), np.zeros((height, width, 3))
    nrm[..., :2] = 0.5
    for n, (x, y, w, h) in rects.items():
        p, s = PARTS[n], np.s_[y:y + h, x:x + w]
        alpha[s] = p["alpha"]
        nrm[s] = np.stack([p["nx"] * 0.5 + 0.5, p["ny"] * 0.5 + 0.5, p["glow"]], -1)
    near = nd.distance_transform_edt(alpha < 0.5, return_distances=False, return_indices=True)      # no dark halo round the parts
    for skin in SKINS:
        page = np.zeros((height, width, 3))
        for n, (x, y, w, h) in rects.items(): page[y:y + h, x:x + w] = painted(PARTS[n], skin)
        im = np.dstack([page[near[0], near[1]], np.clip(alpha * 255, 0, 255)]).round().astype(np.uint8)
        Image.fromarray(im, "RGBA").quantize(256, Image.Quantize.FASTOCTREE, dither=0).save(os.path.join(out, f"{name}_{skin}_tex.png"), optimize=True)
        sub = [dict(name=f"{skin}/{n}", x=r[0], y=r[1], width=r[2], height=r[3]) for n, r in sorted(rects.items())]
        with open(os.path.join(out, f"{name}_{skin}_tex.json"), "w", newline="\n") as f:
            json.dump(dict(name=name, imagePath=f"{name}_{skin}_tex.png", width=width, height=height, SubTexture=sub), f, separators=(",", ":"))
    glow = nrm[..., 2].copy()
    nrm = nrm[near[0], near[1]]
    nrm[..., 2] = glow
    half = Image.fromarray((np.clip(nrm, 0, 1) * 255).round().astype(np.uint8), "RGB").resize((width // 2, height // 2), Image.BOX)
    half.save(os.path.join(out, name + "_n.png"), optimize=True)
    print("page", width, height, "pictures", len(rects))


# ---- skeleton -----------------------------------------------------------------------------------------------------------------

def mat(x=0, y=0, r=0, sx=1, sy=1):
    a = math.radians(r)
    return np.array([[math.cos(a) * sx, -math.sin(a) * sy, x], [math.sin(a) * sx, math.cos(a) * sy, y], [0, 0, 1]])


BONES, INDEX, WORLD = [], {}, []


def bone(name, parent=None, x=0, y=0, r=0, length=0, sx=1, sy=1, world=False):
    """With world, x, y and r are given in the space of the character."""
    up = WORLD[INDEX[parent]] if parent else np.eye(3)
    if world:
        x, y, _ = np.linalg.inv(up) @ [x, y, 1]
        turned = math.degrees(math.atan2(up[1, 0], up[0, 0]))
        r = r - turned if np.linalg.det(up[:2, :2]) > 0 else turned - r
    t = {k: round(float(v), 3) for k, v, d in (("x", x, 0), ("y", y, 0), ("skX", r, 0), ("skY", r, 0), ("scX", sx, 1), ("scY", sy, 1)) if abs(v - d) > 1e-6}
    b = dict(name=name)
    if parent: b["parent"] = parent
    if length: b["length"] = round(length, 2)
    if t: b["transform"] = t
    INDEX[name] = len(BONES)
    BONES.append(b)
    WORLD.append(up @ mat(x, y, r, sx, sy))


# ---- slots --------------------------------------------------------------------------------------------------------------------

SLOTS, SHOWS = [], {}


def slot(name, parent, *displays, **more):
    SLOTS.append(dict(name=name, parent=parent, **more))
    SHOWS[name] = displays


def grid(nx, ny, picture, place, weigh=None):
    p = PARTS[picture]
    v, uv, tri, weights, used = [], [], [], [], set()
    for j in range(ny + 1):
        for i in range(nx + 1):
            a, b = i / nx, j / ny
            x, y = place(a * p["w"] - p["ox"], b * p["h"] - p["oy"])
            v += [round(float(x), 2), round(float(y), 2)]
            uv += [round(a, 5), round(b, 5)]
            if weigh:
                w = {k: q for k, q in weigh(a * p["w"] - p["ox"], b * p["h"] - p["oy"]).items() if q > 0.004}
                total = sum(w.values())
                weights.append(len(w))
                for k, q in w.items():
                    weights += [INDEX[k], round(q / total, 4)]
                    used.add(INDEX[k])
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            tri += [q, q + 1, q + nx + 1, q + 1, q + nx + 2, q + nx + 1]
    m = dict(type="mesh", name=picture, width=p["alpha"].shape[1], height=p["alpha"].shape[0], vertices=v, uvs=uv, triangles=tri)
    if weigh:
        m["weights"] = weights
        m["slotPose"] = [1, 0, 0, 1, 0, 0]
        m["bonePose"] = [round(float(q), 5) for k in sorted(used) for q in (k, WORLD[k][0, 0], WORLD[k][1, 0], WORLD[k][0, 1], WORLD[k][1, 1], WORLD[k][0, 2], WORLD[k][1, 2])]
    return m


def picture(name, **more):
    p = PARTS[name]
    x, y = p["w"] / 2 - p["ox"], p["h"] / 2 - p["oy"]
    k = 1 / p["res"]
    return dict(name=name, transform={k2: round(v, 4) for k2, v in dict(x=x, y=y, scX=k, scY=k).items()}, **more)


def chain(names, places, room):
    """How much each bone of a line of bones counts at a place."""
    def f(q):
        w = {}
        for i, n in enumerate(names):
            a = 1 if i == 0 else float(smooth(places[i] - room, places[i] + room, q))
            b = 0 if i == len(names) - 1 else float(smooth(places[i + 1] - room, places[i + 1] + room, q))
            w[n] = max(0, a - b)
        return w
    return f


# the wing: where its wrist and the ends of its fingers are
WRIST = np.array([232, -214])
TIPS = np.array([(420, -300), (600, -150), (610, 60), (500, 200), (330, 250)])


def wing_weights(side):
    angles = [math.atan2(*(t - WRIST)[::-1]) for t in TIPS]
    end = math.atan2(-WRIST[1], -WRIST[0])

    def f(x, y):
        r, a = math.hypot(x - WRIST[0], y - WRIST[1]), math.atan2(y - WRIST[1], x - WRIST[0])
        near = float(smooth(46, 6, r))
        w = {"arm_" + side: near}
        def add(i, q):
            far = float(smooth(0.32, 0.72, r / np.hypot(*(TIPS[i] - WRIST))))
            w[f"finger{i}_{side}"] = w.get(f"finger{i}_{side}", 0) + q * (1 - near) * (1 - far)
            w[f"tip{i}_{side}"] = w.get(f"tip{i}_{side}", 0) + q * (1 - near) * far
        if a <= angles[0]:
            if a < -1.2: w["arm_" + side] = 1.0
            else: add(0, 1)
        elif a >= angles[-1]:
            t = min(1, (a - angles[-1]) / (end - angles[-1]))
            add(4, 1 - t)
            w["arm_" + side] += t * (1 - near)
        else:
            i = next(i for i in range(4) if a <= angles[i + 1])
            t = (a - angles[i]) / (angles[i + 1] - angles[i])
            add(i, 1 - t)
            add(i + 1, t)
        return w
    return f


def skins_of():
    """The same slots in every colour: the first one has the meshes, the others share them."""
    skins = []
    for skin in SKINS:
        rows = []
        for s in SLOTS:
            list_ = []
            for d in SHOWS[s["name"]]:
                if d.get("type") in ("armature", "boundingBox"):
                    if skin == "ember": list_.append(d)
                    continue
                name = d["name"]
                if d.get("type") == "mesh" and skin != "ember":
                    # the same mesh with other pictures
                    list_.append(dict(type="mesh", name=f"{skin}/{s['name']}", path=f"{skin}/{name}", width=d["width"], height=d["height"], share=f"ember/{s['name']}", skin="default"))
                else: list_.append({**d, "name": f"{skin}/{s['name']}", "path": f"{skin}/{name}"})
            if list_: rows.append(dict(name=s["name"], display=list_))
        skins.append(dict(name="" if skin == "ember" else skin, slot=rows))
    return skins


def armature(name, animation, plain=False, **more):
    """Closes what was built so far as one character and starts again with nothing. plain: it looks the same in every skin."""
    if plain: skins = [dict(name="", slot=[dict(name=s["name"], display=[{**d, "path": "ember/" + d["name"], "name": s["name"]} for d in SHOWS[s["name"]]]) for s in SLOTS])]
    else: skins = skins_of()
    a = dict(type="Armature", name=name, frameRate=30, bone=list(BONES), slot=list(SLOTS), skin=skins, animation=list(ANIMS), defaultActions=[dict(gotoAndPlay=animation)], **more)
    a["points"] = sum(len(d.get("uvs", [])) // 2 for r in SHOWS.values() for d in r)
    for l in (BONES, WORLD, SLOTS, ANIMS): l.clear()
    for l in (INDEX, SHOWS): l.clear()
    return a


# ---- animations ---------------------------------------------------------------------------------------------------------------

def keyed(f, frames, make, step=5):
    out = []
    for i in range(0, frames, step): out.append(dict(duration=min(step, frames - i), tweenEasing=0, **make(f(i / frames))))
    out.append(dict(duration=0, **make(f(1.0))))
    return out


turn = lambda f, frames, step=5: dict(rotateFrame=keyed(f, frames, lambda v: dict(rotate=round(v, 3)), step))
move = lambda f, frames, step=5: dict(translateFrame=keyed(f, frames, lambda v: dict(x=round(v[0], 2), y=round(v[1], 2)), step))
size = lambda f, frames, step=5: dict(scaleFrame=keyed(f, frames, lambda v: dict(x=round(v[0], 4), y=round(v[1], 4)), step))
wave = lambda t, p=0.0, n=1: math.sin(2 * math.pi * (n * t - p))
ANIMS = []


def piece(t, *marks):
    """Through (time, value) marks, softly."""
    for (a, va), (b, vb) in zip(marks, marks[1:]):
        if t <= b: return va + (vb - va) * float(smooth(a, b, t))
    return marks[-1][1]


STEPS = (-1, -0.5, 0, 0.5, 1)


def steps(make):
    return [dict(duration=10 if i < 4 else 0, tweenEasing=0, **make(v)) for i, v in enumerate(STEPS)]
