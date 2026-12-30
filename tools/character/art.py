"""The drawing tools of the demo's dragon: every part is modelled as a height map (round shapes and tubes that melt together), and from that
come its light, its outline and its colours. No outside art."""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import os
SS = int(os.environ.get('DRAGON_SS', 2))                                        # drawn larger, then made smaller
INK = np.array([20, 10, 22], float)
PARTS = {}                                    # name -> dict of maps, at the final size
LOW = -400.0


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(shape, cell, seed, octaves=3):
    r = np.random.default_rng(seed)
    out, amp, total = np.zeros(shape), 1.0, 0
    for _ in range(octaves):
        a = r.random((int(shape[0] / cell) + 4, int(shape[1] / cell) + 4))
        out += amp * nd.zoom(a, cell, order=3)[int(cell):int(cell) + shape[0], int(cell):int(cell) + shape[1]]
        total += amp
        amp *= 0.5
        cell = max(2, cell / 2)
    return out / total


def line(points, n=12):
    """A smooth line through points of any number of values."""
    p = np.array(points, float)
    out = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(0, i - 1)], p[i], p[i + 1], p[min(len(p) - 1, i + 2)]
        for t in np.arange(n) / n:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [p[-1]])


class Clay:
    """A piece being modelled. x to the right, y down, z to the viewer, in units; (0, 0) is at (ox, oy) of the picture."""

    def __init__(self, w, h, ox, oy, res=1.5):
        self.w, self.h, self.ox, self.oy, self.res = w, h, ox, oy, res
        k = res * SS
        y, x = np.mgrid[0:round(h * k), 0:round(w * k)]
        self.k = k
        self.x, self.y = (x + 0.5) / k - ox, (y + 0.5) / k - oy
        self.z = np.full(x.shape, LOW)
        self.on = np.full(x.shape, -99.0)     # how far inside the shape
        self.soft = np.zeros(x.shape)         # 0 skin, 1 pale (belly, horn)
        self.tone = np.full(x.shape, 0.5)
        self.glow = np.zeros(x.shape)
        self.fixed = None

    def join(self, z, on, k, where=None):
        """Melts a shape into the rest; k is how round the seam is."""
        z = np.where(on > -k, z, LOW)
        if k > 0:
            h = np.clip(0.5 + 0.5 * (z - self.z) / k, 0, 1)
            both = (self.z > LOW + 1) & (z > LOW + 1)
            self.z = np.where(both, self.z + (z - self.z) * h + k * h * (1 - h), np.maximum(self.z, z))
        else:
            self.z = np.maximum(self.z, z)
        self.on = np.maximum(self.on, on)

    def ball(self, x, y, z, a, b, c, turn=0, k=14):
        t = math.radians(turn)
        dx, dy = self.x - x, self.y - y
        u, v = (dx * math.cos(t) + dy * math.sin(t)) / a, (-dx * math.sin(t) + dy * math.cos(t)) / b
        q = u * u + v * v
        r = np.sqrt(np.maximum(q, 1e-9))
        self.join(z + c * np.sqrt(np.clip(1 - q, 0, 1)) - np.maximum(0, r - 1) * 60, (1 - r) * min(a, b), k)
        return q

    def tube(self, points, k=8, flat=1.0, n=10):
        """points: (x, y, z, radius). Returns how far along (0 to 1), and across (-1 to 1)."""
        p = line(points, n)
        room = p[:, 3].max() * 1.6 + k + 4
        i0, i1 = (np.clip(((v + o) * self.k).astype(int), 0, m) for v, o, m in ((np.array([p[:, 1].min() - room, p[:, 1].max() + room]), self.oy, self.x.shape[0]), (np.array([p[:, 0].min() - room, p[:, 0].max() + room]), self.ox, self.x.shape[1])))
        box = np.s_[i0[0]:max(i0[1], i0[0] + 1), i1[0]:max(i1[1], i1[0] + 1)]
        px, py = self.x[box], self.y[box]
        best = np.full(px.shape, 1e9)
        along, across, zz, rr = (np.zeros(px.shape) for _ in range(4))
        for i in range(len(p) - 1):
            (x0, y0, z0, r0), (x1, y1, z1, r1) = p[i], p[i + 1]
            dx, dy = x1 - x0, y1 - y0
            m = max(1e-6, dx * dx + dy * dy)
            t = np.clip(((px - x0) * dx + (py - y0) * dy) / m, 0, 1)
            ex, ey = px - x0 - t * dx, py - y0 - t * dy
            d = np.hypot(ex, ey)
            r = r0 + (r1 - r0) * t
            q = d / np.maximum(r, 0.3)
            near = q < best
            best = np.where(near, q, best)
            along = np.where(near, (i + t) / (len(p) - 1), along)
            across = np.where(near, q * np.sign(dx * ey - dy * ex), across)
            zz, rr = np.where(near, z0 + (z1 - z0) * t, zz), np.where(near, r, rr)
        whole = self.z, self.on
        self.z, self.on = self.z[box], self.on[box]
        self.join(zz + flat * rr * np.sqrt(np.clip(1 - best * best, 0, 1)) - np.maximum(0, best - 1) * 60, (1 - best) * rr, k)
        whole[0][box], whole[1][box] = self.z, self.on
        self.z, self.on = whole
        res = []
        for v, rest in ((along, 0.0), (across, 9.0), (best < 1, False)):
            a = np.full(self.x.shape, rest)
            a[box] = v
            res.append(a)
        return tuple(res)

    def carve(self, x, y, a, b, depth, turn=0, sharp=2):
        t = math.radians(turn)
        dx, dy = self.x - x, self.y - y
        q = ((dx * math.cos(t) + dy * math.sin(t)) / a) ** 2 + ((-dx * math.sin(t) + dy * math.cos(t)) / b) ** 2
        g = np.exp(-q ** sharp)
        self.z -= depth * g
        return g

    def scales(self, size, bump, seed, where=1.0, stretch=1.0, turn=None):
        """Scales like tiles: cells round scattered points; size may be a map."""
        r = np.random.default_rng(seed)
        size = np.broadcast_to(size, self.x.shape)
        low = float(size.min())
        pts = []
        x0, x1, y0, y1 = self.x.min(), self.x.max(), self.y.min(), self.y.max()
        row, y = 0, y0
        # rows like roof tiles, bent by the size
        g = nd.gaussian_filter(size, 8)
        while y < y1 + low:
            step = float(np.interp(y, self.y[:, 0], g.mean(1)))
            x = x0 + (row % 2) * step * 0.5
            while x < x1 + step:
                pts.append((x + r.uniform(-0.14, 0.14) * step, y + r.uniform(-0.14, 0.14) * step))
                x += step
            y += step * 0.80 * stretch
            row += 1
        pts = np.array(pts)
        tree = cKDTree(pts * [1, 1 / stretch])
        q = np.stack([self.x.ravel(), self.y.ravel() / stretch], 1)
        d, i = tree.query(q, k=2)
        edge = ((d[:, 1] - d[:, 0]) / 2).reshape(self.x.shape) / size
        cell = r.random(len(pts))[i[:, 0]].reshape(self.x.shape)
        up = ((self.y - pts[i[:, 0], 1].reshape(self.x.shape)) / size)
        dome = np.minimum(1, edge / 0.22) ** 0.7 + 0.55 * up
        where = np.broadcast_to(where, self.x.shape)
        self.z += dome * bump * where
        self.tone += ((cell - 0.5) * 0.30 - 0.38 * (1 - smooth(0.0, 0.12, edge))) * where
        return edge, cell

    def done(self, name, outline=2.6, power=1.0, inner=0.55, extra=None):
        """Turns the model into the maps of a part."""
        s = self.k
        mask = np.clip(self.on * s + 0.5, 0, 1)
        z = np.where(self.z > LOW + 1, self.z, np.nan)
        fill = nd.distance_transform_edt(np.isnan(z), return_distances=False, return_indices=True)
        z = z[fill[0], fill[1]]
        zz = nd.gaussian_filter(z, 0.6 * s)
        gy, gx = np.gradient(zz, 1 / s)
        gx, gy = gx * power, gy * power
        n = np.sqrt(gx * gx + gy * gy + 1)
        hollow = np.clip((nd.gaussian_filter(z, 5 * s) - z) / 11, 0, 1) * 0.7 + np.clip((nd.gaussian_filter(z, 1.6 * s) - z) / 4, 0, 1) * 0.5
        d = nd.distance_transform_edt(mask > 0.5) / s
        ink = 1 - smooth(outline - 0.7, outline + 0.7, d)
        # lines where the surface breaks off
        jump = np.hypot(*np.gradient(nd.gaussian_filter(z, 0.5 * s), 1 / s))
        ink = np.maximum(ink, inner * smooth(2.6, 5.5, jump))
        if extra is not None: ink = np.maximum(ink, extra)
        small = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((round(self.w * self.res), round(self.h * self.res)), Image.BOX))
        PARTS[name] = dict(alpha=small(mask), nx=small(-gx / n), ny=small(-gy / n), tone=small(np.clip(self.tone, 0, 1)), soft=small(np.clip(self.soft, 0, 1)), shade=small(1 - 0.75 * np.clip(hollow, 0, 1)),
                           ink=small(ink), glow=small(np.clip(self.glow, 0, 1) * (1 - ink)), fixed=None if self.fixed is None else np.stack([small(self.fixed[..., i]) for i in range(3)], -1),
                           z=small(z), res=self.res, ox=self.ox, oy=self.oy, w=self.w, h=self.h)
        return PARTS[name]


SKINS = {   # dark, middle, light, pale side, the light inside, second light
    "ember": ((52, 8, 20), (168, 26, 30), (240, 84, 40), (246, 196, 128), (255, 150, 40)),
    "frost": ((16, 30, 78), (44, 96, 178), (134, 200, 240), (226, 238, 250), (90, 220, 255)),
    "venom": ((14, 38, 34), (30, 112, 78), (138, 200, 84), (238, 226, 150), (170, 255, 70)),
}


def painted(p, skin):
    dark, mid, light, pale, lights = (np.array(c, float) for c in SKINS[skin])
    t = p["tone"][..., None]
    c = np.where(t < 0.5, dark + (mid - dark) * t * 2, mid + (light - mid) * (t * 2 - 1))
    q = pale * (0.62 + 0.55 * t)
    c = c + (q - c) * p["soft"][..., None]
    if p["fixed"] is not None: c = p["fixed"]
    c = c * p["shade"][..., None]
    c = c + (lights - c) * smooth(0.15, 0.7, p["glow"])[..., None]
    return np.clip(c + (INK - c) * p["ink"][..., None], 0, 255)


def lit(p, skin, light=(-0.45, -0.62, 0.64)):
    """How a part looks with a light, for looking at it."""
    c = painted(p, skin)
    n = np.dstack([p["nx"], p["ny"], np.sqrt(np.clip(1 - p["nx"] ** 2 - p["ny"] ** 2, 0, 1))])
    k = np.clip((n * light).sum(-1), 0, 1)[..., None]
    rim = np.clip((n * (0.8, -0.2, 0.1)).sum(-1), 0, 1)[..., None] ** 2
    c = c * (0.26 + 0.95 * k + 1.1 * p["glow"][..., None]) + 255 * k ** 24 * 0.30 + rim * np.array([255, 120, 60]) * 0.35 * (1 - p["ink"][..., None])
    return np.dstack([np.clip(c, 0, 255), p["alpha"] * 255])
