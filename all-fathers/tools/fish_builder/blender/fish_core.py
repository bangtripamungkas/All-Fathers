"""Shared geometry, texture and export code for build_fish.py (Blender 5.3).

Coordinates are Godot's: head toward +Z, back toward +Y, metres at real scale.
They are turned into Blender's (x, -z, y) only when the mesh is created.

Every fish has one 2048 x 1024 texture atlas. The body skin is unwrapped into
its left part (u = tail to snout, v = around the body, seam on the belly), so
patterns can be painted from real 3D positions. Fins, eye and barbels have
their own rectangles on the right.

Per-vertex colour holds the swimming data read by fish_swim.gdshaderinc:
  r = flex, g = body part, b = lower jaw, a = side.
"""
import os
import numpy as np
import bpy

ATLAS_W, ATLAS_H = 2048, 1024
BODY_W = 1400          # texels used by the body skin (full height)
RECTS = {              # x, y (from the top), width, height
    "tail": (1416, 8, 308, 300), "pectoral": (1732, 8, 308, 300),
    "dorsal": (1416, 316, 624, 240), "anal": (1416, 564, 624, 180),
    "pelvic": (1416, 752, 300, 220), "eye": (1724, 752, 160, 160),
    "swatch_a": (1892, 752, 148, 76), "swatch_b": (1892, 836, 148, 76),
    "adipose": (1724, 920, 316, 96),
}
BODY, PECTORAL, PELVIC, DORSAL, TAIL, EYE = 0.0, 0.2, 0.4, 0.6, 0.8, 1.0
LEFT, CENTER, RIGHT = 0.0, 0.5, 1.0


# ------------------------------------------------------------------ maths
def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.asarray(t, float)
    if t.ndim and (a.ndim == 1 or a.ndim == t.ndim + 1):
        t = t[..., None]
    return a + (b - a) * t


def gauss(x, w):
    return np.exp(-(x / w) ** 2)


def pchip(xs, ys, x):
    """Monotone cubic interpolation: smooth curves that never overshoot."""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    h, d = np.diff(xs), np.diff(ys) / np.diff(xs)
    m = np.zeros_like(ys)
    for i in range(1, len(xs) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    m[0], m[-1] = d[0], d[-1]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(xs) - 2)
    t = (np.clip(x, xs[0], xs[-1]) - xs[i]) / h[i]
    return ((2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h[i] * m[i]
            + (-2 * t**3 + 3 * t**2) * ys[i + 1] + (t**3 - t**2) * h[i] * m[i + 1])


def noise(shape, wx, wy, seed, octaves=1):
    """Tiling smooth noise, about -1..1, with blobs wx by wy texels."""
    out = np.zeros(shape)
    amp, total = 1.0, 0.0
    fy, fx = np.fft.fftfreq(shape[0])[:, None], np.fft.rfftfreq(shape[1])[None, :]
    for o in range(octaves):
        k = 2.0**o
        spec = np.fft.rfft2(np.random.default_rng(seed + o * 101).standard_normal(shape))
        spec *= np.exp(-((fx * wx / k) ** 2 + (fy * wy / k) ** 2) * 6.0)
        spec[0, 0] = 0
        n = np.fft.irfft2(spec, s=shape)
        out += amp * n / (n.std() * 2.0 + 1e-12)
        total += amp
        amp *= 0.5
    return out / total


def blur(a, sx, sy):
    fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.rfftfreq(a.shape[1])[None, :]
    g = np.exp(-2 * np.pi**2 * ((fx * sx) ** 2 + (fy * sy) ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape)


def bilinear(img, col, row):
    h, w = img.shape[:2]
    col, row = np.clip(col, 0, w - 1.0), np.clip(row, 0, h - 1.0)
    c0, r0 = np.floor(col).astype(int), np.floor(row).astype(int)
    c1, r1 = np.minimum(c0 + 1, w - 1), np.minimum(r0 + 1, h - 1)
    fc, fr = col - c0, row - r0
    if img.ndim == 3:
        fc, fr = fc[..., None], fr[..., None]
    return ((img[r0, c0] * (1 - fc) + img[r0, c1] * fc) * (1 - fr)
            + (img[r1, c0] * (1 - fc) + img[r1, c1] * fc) * fr)


# ------------------------------------------------------------------- body
class Body:
    """Skin surface sampled at every texel, from side/top profile curves.

    profile rows: [s, top_y, bottom_y, half_width], s = 0 tail base .. 1 snout.
    widest = height of the widest point inside the section (0 belly .. 1 back).
    """

    def __init__(self, head_z, tail_z, base_z, profile, cap, tip_y, widest=0.5,
                 e_top=2.2, e_bottom=2.2):
        self.head_z, self.tail_z, self.base_z = head_z, tail_z, base_z
        self.length = head_z - tail_z
        p = np.array(sorted(profile), float)
        fine = np.linspace(0, 1, 1601) ** 1.0
        fine = np.unique(np.concatenate([fine, 1 - (1 - np.linspace(cap, 1, 900)) ** 1.0,
                                         1 - np.geomspace(1e-7, 1 - cap, 400)]))
        fine[-1] = 1.0

        def section(s):
            c = np.sqrt(np.clip(1 - np.clip((s - cap) / (1 - cap), 0, 1) ** 2, 0, 1))
            top = tip_y + (pchip(p[:, 0], p[:, 1], s) - tip_y) * c
            bot = tip_y + (pchip(p[:, 0], p[:, 2], s) - tip_y) * c
            return top, bot, pchip(p[:, 0], p[:, 3], s) * c

        self.section = section
        # u runs along the skin (arc length), so the snout is not stretched.
        top, bot, wid = section(fine)
        z = base_z + (head_z - base_z) * fine
        steps = np.sqrt(np.diff(z) ** 2 + (np.diff(top) ** 2 + np.diff(bot) ** 2 + np.diff(wid) ** 2) / 3)
        q = np.concatenate([[0], np.cumsum(steps)])
        q /= q[-1]
        self.s_of_q = lambda v: np.interp(v, q, fine)
        W, H = BODY_W, ATLAS_H
        s = self.s_of_q((np.arange(W) + 0.0) / (W - 1))
        top, bot, wid = section(s)
        yc = bot + (top - bot) * widest
        half = H // 2
        th = np.linspace(0, np.pi, 1441)       # 0 = belly .. pi = back
        c, sn = -np.cos(th)[:, None], np.sin(th)[:, None]
        yy = np.where(c > 0, yc + np.abs(c) ** (2 / e_top) * (top - yc), yc - np.abs(c) ** (2 / e_bottom) * (yc - bot))
        xx = np.where(c > 0, np.abs(sn) ** (2 / e_top), np.abs(sn) ** (2 / e_bottom)) * wid
        ds = np.sqrt(np.diff(xx, axis=0) ** 2 + np.diff(yy, axis=0) ** 2)
        arc = np.vstack([np.zeros(W), np.cumsum(ds, axis=0)])
        self.half_girth = arc[-1].copy()
        arc = arc / np.maximum(arc[-1], 1e-12)
        frac = np.arange(half + 1) / half
        X, Y = np.zeros((H + 1, W)), np.zeros((H + 1, W))
        for i in range(W):
            hx, hy = np.interp(frac, arc[:, i], xx[:, i]), np.interp(frac, arc[:, i], yy[:, i])
            X[:half + 1, i], Y[:half + 1, i] = hx, hy
            X[half:, i], Y[half:, i] = -hx[::-1], hy[::-1]
        Z = np.broadcast_to(base_z + (head_z - base_z) * s, X.shape)
        self.P = np.stack([X, Y, Z], -1)       # H+1 rows: the last repeats the first
        self.x, self.y, self.z = X, Y, Z
        self.s = np.broadcast_to(s, X.shape)
        v = np.arange(H + 1) / H
        self.g = np.broadcast_to((1 - np.minimum(v, 1 - v) * 2)[:, None], X.shape)  # 0 back .. 1 belly
        self.side = np.broadcast_to(np.where(v < 0.5, 1.0, -1.0)[:, None], X.shape)
        self.N, self.lu, self.lv = self._frame(self.P)
        self.macro = np.zeros(X.shape)         # relief carried by the mesh (m)
        self.micro = np.zeros(X.shape)         # relief only in the normal map (m)

    @staticmethod
    def _frame(P):
        du = np.gradient(P, axis=1)
        ring = P[:-1]
        dv = (np.roll(ring, -1, 0) - np.roll(ring, 1, 0)) * 0.5
        dv = np.concatenate([dv, dv[:1]], 0)
        n = np.cross(dv, du)
        ln = np.linalg.norm(n, axis=-1, keepdims=True)
        n = np.where(ln > 1e-14, n / np.maximum(ln, 1e-14), [0, 0, 1.0])
        out = P.copy()
        out[..., 1] -= P[..., 1].mean(0)
        out[..., 2] = 0
        flip = np.sign((n * out).sum(-1).mean()) or 1.0
        return n * flip, np.linalg.norm(du, axis=-1), np.linalg.norm(dv, axis=-1)

    def finish(self):
        self.D = self.P + self.N * self.macro[..., None]

    def at(self, s, g, side=1.0, inset=0.0):
        """Point on the skin: s along the body, g 0 back .. 1 belly."""
        col = np.interp(s, self.s[0], np.arange(BODY_W))
        v = (1 - g) * 0.5
        row = (v if side > 0 else 1 - v) * ATLAS_H
        return bilinear(self.D, np.array(col), np.array(row)) - bilinear(self.N, np.array(col), np.array(row)) * inset

    def at_height(self, s, y, side=1.0, inset=0.0):
        gs = np.linspace(0.02, 0.98, 200)
        ys = [self.at(s, g, side)[1] for g in gs]
        return self.at(s, gs[int(np.argmin(np.abs(np.array(ys) - y)))], side, inset)

    def shingles(self, n_along, n_rows, seed=1, jitter=0.0, squash=1.0):
        """Overlapping scales. Returns (height 0..1, dx, dy): the relief and the
        position inside each scale (dx: -1 front .. 1 free rear edge)."""
        u = (1 - self.s) * n_along             # grows toward the tail
        v = self.g * n_rows
        best = np.full(u.shape, np.inf)
        dx_b, dy_b = np.zeros(u.shape), np.zeros(u.shape)
        r = 0.80
        j0 = np.round(v)
        for dj in (-1, 0, 1):
            j = j0 + dj
            off = np.where(np.mod(j, 2) == 0, 0.0, 0.5)
            i0 = np.round(u - off)
            for di in (-1, 0, 1):
                cu = i0 + di + off
                x, y = (u - cu) / r, (v - j) / 1.12 * squash
                ok = (x * x + y * y < 1.0) & (cu < best)
                best = np.where(ok, cu, best)
                dx_b, dy_b = np.where(ok, x, dx_b), np.where(ok, y, dy_b)
        return np.clip(0.5 + 0.5 * dx_b, 0, 1), dx_b, dy_b


# ------------------------------------------------------------------ atlas
class Atlas:
    def __init__(self):
        self.rgb = np.full((ATLAS_H, ATLAS_W, 3), 0.3)
        self.alpha = np.ones((ATLAS_H, ATLAS_W))
        self.normal = np.zeros((ATLAS_H, ATLAS_W, 3))
        self.normal[..., 2] = 1
        self.rough = np.full((ATLAS_H, ATLAS_W), 0.5)
        self.ao = np.ones((ATLAS_H, ATLAS_W))
        self.metal = np.zeros((ATLAS_H, ATLAS_W))

    @staticmethod
    def slopes(h, lu, lv, wrap):
        if wrap:
            hv = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
        else:
            hv = np.gradient(h, axis=0)
        su = np.gradient(h, axis=1) / np.maximum(lu, 1e-6)
        sv = hv / np.maximum(lv, 1e-6)
        n = np.stack([-su, sv, np.ones_like(su)], -1)   # +Y = up in the image
        return n / np.linalg.norm(n, axis=-1, keepdims=True)

    def put_body(self, body, rgb, rough, metal, ao, residual):
        H = ATLAS_H
        lim = body.length * 1e-4
        n = self.slopes((body.micro + residual)[:H], np.maximum(body.lu[:H], lim * 0.4), np.maximum(body.lv[:H], lim * 0.4), True)
        pad = 1416 - BODY_W
        for dst, src in ((self.rgb, rgb), (self.rough, rough), (self.metal, metal), (self.ao, ao), (self.normal, n)):
            if np.ndim(src) == 0:
                src = np.full(body.x.shape, float(src))
            dst[:, :BODY_W] = src[:H]
            dst[:, BODY_W:BODY_W + pad // 2] = src[:H, -1:]
        self.normal[:, BODY_W - 6:BODY_W + pad // 2] = (0, 0, 1)

    @staticmethod
    def grid(rect):
        """(a, b) of every texel of a rectangle plus a 4 px margin."""
        x, y, w, h = RECTS[rect]
        px, py = np.arange(-4, w + 4), np.arange(-4, h + 4)
        a = np.broadcast_to((px + 0.5) / w, (h + 8, w + 8))
        b = np.broadcast_to(1 - (py + 0.5)[:, None] / h, (h + 8, w + 8))
        return a, b

    def put(self, rect, rgb, alpha=1.0, rough=0.5, height=None, size=(0.05, 0.05), metal=0.0):
        x, y, w, h = RECTS[rect]
        sl = (slice(y - 4, y + h + 4), slice(x - 4, x + w + 4))
        self.rgb[sl], self.alpha[sl], self.rough[sl], self.metal[sl] = rgb, alpha, rough, metal
        if height is not None:
            self.normal[sl] = self.slopes(height, size[0] / w, size[1] / h, False)

    @staticmethod
    def uv(rect, a, b):
        x, y, w, h = RECTS[rect]
        return np.stack([(x + a * w) / ATLAS_W, 1 - (y + (1 - b) * h) / ATLAS_H], -1)

    def save(self, folder, name):
        os.makedirs(folder, exist_ok=True)
        paths = {}
        rgba = np.dstack([np.clip(self.rgb, 0, 1), np.clip(self.alpha, 0, 1)])
        nrm = np.dstack([self.normal * 0.5 + 0.5, np.ones_like(self.rough)])
        orm = np.dstack([self.ao, self.rough, self.metal, np.ones_like(self.rough)])
        orm = orm.reshape(ATLAS_H // 2, 2, ATLAS_W // 2, 2, 4).mean((1, 3))
        for key, img in (("albedo", rgba), ("normal", nrm), ("orm", orm)):
            h, w = img.shape[:2]
            im = bpy.data.images.new(f"{name}_{key}", w, h, alpha=True)
            im.colorspace_settings.name = "sRGB" if key == "albedo" else "Non-Color"
            im.alpha_mode = "CHANNEL_PACKED"
            im.pixels.foreach_set(np.clip(img, 0, 1)[::-1].astype(np.float32).ravel())
            path = os.path.join(folder, f"{name}_{key}.png")
            im.filepath_raw, im.file_format = path, "PNG"
            im.save()
            paths[key] = path
        return paths


# ------------------------------------------------------------------- mesh
class MeshBuilder:
    """Collects vertices, faces, uvs and swim data for one fish mesh."""

    def __init__(self):
        self.v, self.col, self.f, self.uv, self.mat = [], [], [], [], []

    def grid(self, P, UV, C, mat, wrap=False, outward=None):
        """P: rows x cols x 3, UV: rows x cols(+1 when wrapped) x 2."""
        rows, cols = P.shape[:2]
        base = len(self.v)
        self.v += [tuple(p) for p in P.reshape(-1, 3)]
        self.col += [tuple(c) for c in C.reshape(-1, 4)]
        n = cols if wrap else cols - 1
        flip = False
        if outward is not None:
            i, j = rows // 2, cols // 4
            nrm = np.cross(P[i, (j + 1) % cols] - P[i, j], P[min(i + 1, rows - 1), j] - P[i, j])
            flip = np.dot(nrm, outward(P[i, j])) < 0
        for i in range(rows - 1):
            for j in range(n):
                k = (j + 1) % cols
                q = [base + i * cols + j, base + i * cols + k, base + (i + 1) * cols + k, base + (i + 1) * cols + j]
                t = [UV[i, j], UV[i, j + 1], UV[i + 1, j + 1], UV[i + 1, j]]
                if flip:
                    q, t = q[::-1], t[::-1]
                self.f.append(q)
                self.uv.append(t)
                self.mat.append(mat)

    @staticmethod
    def f_flipped(P):
        i, j = P.shape[0] // 2, P.shape[1] // 4
        nrm = np.cross(P[i, j + 1] - P[i, j], P[i + 1, j] - P[i, j])
        return np.dot(nrm, P[i, j] * [1, 1, 0]) < 0

    def fan(self, center, uvc, ring, uvs, color, mat):
        """Closes the ring (indices) with one centre point."""
        self.v.append(tuple(center))
        self.col.append(tuple(color))
        c, n = len(self.v) - 1, len(ring)
        for j in range(n):
            self.f.append([ring[j], ring[(j + 1) % n], c])
            self.uv.append([uvs[j], uvs[j + 1], (uvs[j] + uvs[j + 1]) * 0.5 * [0, 1] + np.array([uvc, 0])])
            self.mat.append(mat)

    def body(self, body, rings, sides, mouth=None, jaw=None):
        """Skin mesh. mouth(s)->g: keeps one row of vertices on the mouth line."""
        cols = np.asarray(rings) * (BODY_W - 1)
        half = sides // 2
        base_v = np.arange(half + 1) / half           # 0 belly .. 1 back
        P, UV, C = [], [], []
        for c in cols:
            v = base_v.copy()
            s = float(np.interp(c, np.arange(BODY_W), body.s[0]))
            if mouth is not None:
                g_m, weight, slot = mouth(s)
                if weight > 0:
                    w = np.interp(base_v, [0, slot / half, 1], [0, 1 - g_m, 1])
                    v = base_v + (w - base_v) * weight
            full = np.concatenate([v * 0.5, 1 - v[1:-1][::-1] * 0.5])
            row = full * ATLAS_H
            P.append(bilinear(body.D, np.full(len(full), c), row))
            vv = np.append(full, 1.0)
            UV.append(np.stack([np.full(len(vv), (c + 0.5) / ATLAS_W), 1 - (vv * ATLAS_H + 0.5) / ATLAS_H], -1))
            g = 1 - np.minimum(full, 1 - full) * 2
            j = np.zeros(len(full)) if jaw is None else jaw(P[-1])
            C.append(np.stack([np.zeros_like(g), np.full_like(g, BODY), j, np.full_like(g, CENTER)], -1))
        P, UV, C = np.array(P), np.array(UV), np.array(C)
        first = len(self.v)
        self.grid(P, UV, C, 0, True, lambda p: p * [1, 1, 0])
        n = P.shape[1]
        for row, dz in ((0, -0.004), (len(P) - 1, 0.0006)):
            ring = [first + row * n + j for j in range(n)]
            uvs = [UV[row, j] for j in range(n + 1)]
            flip = row == 0
            if self.f_flipped(P):
                flip = not flip
            if flip:
                ring, uvs = [ring[0]] + ring[1:][::-1], uvs[::-1]
            center = P[row].mean(0) + [0, 0, dz * body.length]
            self.fan(center, UV[row, 0, 0], ring, uvs, C[row].mean(0), 0)
        self.body_grid = (cols, UV[:, :-1, 1], P)
        return self

    def residual(self, body):
        """Relief the coarse mesh cannot show; it goes into the normal map."""
        cols = self.body_grid[0]
        rows = (1 - self.body_grid[1]) * ATLAS_H - 0.5
        full = np.zeros_like(body.macro)
        coarse = np.zeros((len(cols), ATLAS_H + 1))
        grid = np.arange(ATLAS_H + 1.0)
        for i, c in enumerate(cols):
            r = np.append(rows[i], ATLAS_H)
            h = bilinear(body.macro, np.full(len(r), c), r)
            coarse[i] = np.interp(grid, r, h)
        x = np.arange(BODY_W)
        for r in range(ATLAS_H + 1):
            full[r] = np.interp(x, cols, coarse[:, r])
        return body.macro - full

    def tube(self, points, radii, rect, part, side, flex=(0, 1), segs=6, mat=0, jaw=0.0, flat=1.0):
        pts = np.asarray(points, float)
        n = len(pts)
        rows, uvs, cols = [], [], []
        for i in range(n):
            d = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            d /= np.linalg.norm(d) + 1e-12
            ref = np.array([0, 1.0, 0]) if abs(d[1]) < 0.9 else np.array([1.0, 0, 0])
            u = np.cross(d, ref)
            u /= np.linalg.norm(u)
            w = np.cross(d, u)
            ang = np.arange(segs) / segs * 2 * np.pi
            rows.append(pts[i] + (np.cos(ang)[:, None] * u + np.sin(ang)[:, None] * w * flat) * radii[i])
            t = i / (n - 1)
            uvs.append(Atlas.uv(rect, np.full(segs + 1, 0.03 + 0.94 * t), 0.05 + 0.9 * np.arange(segs + 1) / segs))
            cols.append(np.tile([flex[0] + (flex[1] - flex[0]) * t, part, jaw, side], (segs, 1)))
        mid = pts[n // 2]
        self.grid(np.array(rows), np.array(uvs), np.array(cols), mat, True, lambda p: p - mid)

    def eye(self, center, axis, radius, side, flat=0.62):
        axis = np.asarray(axis, float) / np.linalg.norm(axis)
        up = np.array([0, 1.0, 0]) - axis * axis[1]
        up /= np.linalg.norm(up)
        fwd = np.cross(axis, up)
        rows, uvs, cols = [], [], []
        for i in range(7):
            a = np.pi * 0.62 * (1 - i / 6) + 0.0004
            b = np.arange(16) / 16 * 2 * np.pi
            y, x = np.sin(a) * np.cos(b), np.sin(a) * np.sin(b)
            rows.append(center + (axis * np.cos(a) * flat + up * y[:, None] + fwd * x[:, None]) * radius)
            b2 = np.append(b, 2 * np.pi)
            k = 0.5 * min(a / (np.pi * 0.5), 1.0) * 0.98
            uvs.append(Atlas.uv("eye", 0.5 + np.sin(b2) * k, 0.5 + np.cos(b2) * k))
            cols.append(np.tile([0, EYE, 0, side], (16, 1)))
        self.grid(np.array(rows), np.array(uvs), np.array(cols), 0, True, lambda p: p - center)

    def fin(self, rect, base, tip_dir, lengths, part, side, rows=6, bend=None, cup=None, wave=0.0, flex=(0, 1), power=1.0):
        """base: n x 3 points, tip_dir: n x 3 unit rays, lengths: n.
        bend: direction the ray tips curve to; cup: offset of the middle."""
        base, tip_dir, lengths = map(lambda q: np.asarray(q, float), (base, tip_dir, lengths))
        n = len(base)
        a = np.linspace(0, 1, n)
        P, UV, C = [], [], []
        for i in range(rows + 1):
            b = (i / rows) ** power
            p = base + tip_dir * (lengths * b)[:, None]
            if bend is not None:
                p = p + np.asarray(bend) * (lengths * b * b)[:, None]
            if cup is not None:
                p = p + np.asarray(cup) * (np.sin(np.pi * a) * b * lengths)[:, None]
            if wave:
                p[:, 0] += np.sin(a * 9.0 + b * 2.0) * wave * b
            P.append(p)
            UV.append(Atlas.uv(rect, a, np.full(n, b)))
            C.append(np.tile([flex[0] + (flex[1] - flex[0]) * b, part, 0, side], (n, 1)))
        self.grid(np.array(P), np.array(UV), np.array(C), 1)

    def create(self, name):
        me = bpy.data.meshes.new(name)
        V = np.array(self.v)
        me.from_pydata([(p[0], -p[2], p[1]) for p in V], [], self.f)
        uv = me.uv_layers.new(name="UVMap")
        uv.data.foreach_set("uv", np.concatenate([np.array(t, float) for t in self.uv]).astype(np.float32).ravel())
        ca = me.color_attributes.new("SwimData", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", np.array(self.col, np.float32).ravel())
        me.color_attributes.active_color = ca
        me.polygons.foreach_set("material_index", self.mat)
        me.polygons.foreach_set("use_smooth", [True] * len(self.f))
        me.update()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def make_materials(ob, paths):
    for kind in ("body", "fin"):
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

        def tex(key):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(paths[key], check_existing=True)
            t.image.colorspace_settings.name = "sRGB" if key == "albedo" else "Non-Color"
            t.image.alpha_mode = "CHANNEL_PACKED"
            return t
        alb, nor, orm = tex("albedo"), tex("normal"), tex("orm")
        nt.links.new(alb.outputs["Color"], bsdf.inputs["Base Color"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nor.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
        if kind == "fin":
            gt = nt.nodes.new("ShaderNodeMath")
            gt.operation = "GREATER_THAN"
            gt.inputs[1].default_value = 0.5
            nt.links.new(alb.outputs["Alpha"], gt.inputs[0])
            nt.links.new(gt.outputs[0], bsdf.inputs["Alpha"])
        ob.data.materials.append(m)


def export_glb(ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True,
        export_materials="PLACEHOLDER", export_normals=True, export_texcoords=True,
        export_vertex_color="ACTIVE", export_animations=False)


def render_views(ob, length, folder, name, views):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.75, 0.8, 0.85, 1), 0.6
    from mathutils import Vector
    lights = []
    for rot, power in (((0.6, 0.35, 0.0), 2.6), ((1.2, -0.5, 2.6), 0.8)):
        li = bpy.data.lights.new("Sun", "SUN")
        li.energy, li.angle = power, 0.2
        lo = bpy.data.objects.new("Sun", li)
        lo.rotation_euler = rot
        sc.collection.objects.link(lo)
        lights.append(lo)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.clip_start = 0.001
    presets = {  # camera direction (Godot axes), target z (fraction), width (fraction), height ratio
        "side": ((-1, 0, 0), 0.0, 1.06, 0.5), "top": ((-0.05, 1, 0), 0.0, 1.06, 0.45),
        "hero": ((-1, 0.55, 0.75), 0.0, 0.95, 0.6), "head": ((-1, 0.12, 0.35), 0.33, 0.42, 0.7),
        "front": ((-0.35, 0.1, 1), 0.3, 0.5, 0.8), "below": ((-0.6, -1, 0.5), 0.15, 0.75, 0.6),
    }
    for key in views:
        d, tz, w, ratio = presets[key]
        gd = Vector((d[0], -d[2], d[1])).normalized()
        cam.location = Vector((0, -tz * length, 0)) + gd * length * 4
        cam.rotation_euler = gd.to_track_quat("Z", "Y").to_euler()
        cam.data.ortho_scale = length * w
        sc.render.resolution_x, sc.render.resolution_y = 1000, int(1000 * ratio)
        sc.render.filepath = os.path.join(folder, f"{name}_{key}.png")
        bpy.ops.render.render(write_still=True)
    for o in lights + [cam]:
        bpy.data.objects.remove(o)
