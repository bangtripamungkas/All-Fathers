"""Builds the textured fish models from the reference photos (Blender 5.3).

  blender -b --python tools/fish_builder/blender/build_fish.py -- [ids...] [--preview DIR [--views side,hero]] [--no-export]

Ids: ikan_mujair ikan_lele ikan_sapu_sapu (default: all).
Writes:
  assets/textures/fish/<id>_{albedo,normal,orm}.png   the texture atlas
  tools/fish_builder/blender/<id>.glb and .blend      mesh source
Then run tools/fish_builder/convert_fish.gd in Godot, which makes
assets/models/fish/<id>.res from the glb. See tools/fish_builder/README.md.
"""
import os
import sys
import numpy as np
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from fish_core import *  # noqa: E402,F403

PROJECT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
TEX_DIR = os.path.join(PROJECT, "assets", "textures", "fish")

# The reference photo of the lele shows a catfish without the long back fin.
# A real Indonesian lele (Clarias) has one, so it is kept. False = like the photo.
LELE_LONG_DORSAL = True


def rgb(r, g, b):
    return np.array([r, g, b], float) / 255.0


# ------------------------------------------------------------ shared parts
class MouthLine:
    """A mouth seen from the side: a line from the snout tip to its corner."""

    def __init__(self, body, tip, corner, sides):
        self.tip, self.corner = np.array(tip, float), np.array(corner, float)   # (z, y)
        self.body, self.half = body, sides // 2
        d = self.corner - self.tip
        self.len = np.hypot(*d)
        self.d = d / self.len
        sc = float((corner[0] - body.base_z) / (body.head_z - body.base_z))
        self.s_corner = sc
        self.slot = int(round((1 - self.g_at(sc)) * self.half))

    def dist(self, z, y):
        """(signed distance, + above the line; 0..1 along it from the tip)."""
        rz, ry = z - self.tip[0], y - self.tip[1]
        t = (rz * self.d[0] + ry * self.d[1]) / self.len
        return ry * -self.d[0] + rz * self.d[1], t

    def g_at(self, s):
        b = self.body
        c = int(np.argmin(np.abs(b.s[0] - s)))
        half = ATLAS_H // 2
        z = b.z[0, c]
        t = np.clip((z - self.tip[0]) / (self.corner[0] - self.tip[0]), 0, 1.3)
        y = self.tip[1] + (self.corner[1] - self.tip[1]) * t
        r = int(np.argmin(np.abs(b.y[:half + 1, c] - y)))
        return float(np.clip(b.g[r, c], 0.08, 0.92))

    def __call__(self, s):
        return self.g_at(s), float(smooth(self.s_corner - 0.07, self.s_corner, s)), self.slot

    def jaw(self, P):
        d, t = self.dist(P[:, 2], P[:, 1])
        return smooth(1.25, 0.55, t) * smooth(0.0006, -0.0006, d)


def ring_positions(n, dense_head=0.62):
    t = np.linspace(0, 1, n)
    q = t * dense_head + (1 - (1 - t) ** 2) * (1 - dense_head)
    return 0.002 + 0.9955 * q / q[-1]


def eye_spot(body, s, y, side):
    p = body.at_height(s, y, side)
    e = 0.012
    a, b = body.at_height(s + e, y, side), body.at_height(s - e, y, side)
    c, d = body.at_height(s, y + 0.003, side), body.at_height(s, y - 0.003, side)
    n = np.cross(a - b, c - d)
    n /= np.linalg.norm(n)
    return p, n * (1 if n[0] * side > 0 else -1)


def paint_eye(atlas, iris, inner, rim, pupil=0.45, iris_size=0.86, pupil_color=(0.01, 0.01, 0.012)):
    a, b = Atlas.grid("eye")
    x, y = (a - 0.5) * 2, (b - 0.5) * 2
    r, ang = np.hypot(x, y), np.arctan2(y, x)
    streak = 0.88 + 0.12 * np.sin(ang * 31 + 3 * np.sin(ang * 5)) * smooth(pupil, 1, r)
    c = mix(inner, iris, smooth(pupil, iris_size * 0.9, r)) * streak[..., None]
    c = mix(c, iris * 1.2, gauss(r - pupil - 0.03, 0.03) * 0.6)
    c = mix(c, rim, smooth(iris_size - 0.03, iris_size + 0.05, r))
    c = mix(c, pupil_color, smooth(pupil + 0.02, pupil - 0.02, r))
    atlas.put("eye", c, 1.0, 0.06)


def swatch(atlas, rect, base, tip, rough=0.35, spots=None, seed=5):
    a, b = Atlas.grid(rect)
    c = mix(base, tip, smooth(0, 1, a))
    c = c * (1 + 0.08 * noise(a.shape, 14, 14, seed))[..., None]
    if spots is not None:
        c = mix(c, spots, smooth(0.2, 0.55, np.sin(a * 2 * np.pi * 13 + noise(a.shape, 30, 30, seed) * 2)))
    atlas.put(rect, c, 1.0, rough)


def rays(a, b, n, seed=0, split=0.45):
    """Fin rays: 1 on a ray, 0 on the skin between. They fork toward the edge."""
    w = a * n + 0.06 * np.sin(b * 5 + seed)
    r1 = np.abs(np.sin(np.pi * w)) ** 5
    r2 = np.abs(np.sin(np.pi * (w * 2 + 0.5))) ** 5
    return np.maximum(r1 * mix(1.0, 0.75, b), r2 * smooth(split, split + 0.25, b) * 0.8)


def ragged(a, b, n, depth, seed=0, limit=0.985):
    """Alpha of a fin with a slightly torn edge between its rays."""
    rng = np.random.default_rng(seed)
    cut = np.interp(a * n, np.arange(n + 3) - 1, rng.uniform(0.3, 1.0, n + 3)) * depth
    notch = np.abs(np.cos(np.pi * a * n)) ** 1.5
    return smooth(0.012, -0.012, b - (limit - cut * notch))


def paired(body, builder, rect, s0, s1, g0, g1, side, front, back, l_front, l_back, part, n=9, rows=5, inset=0.0012, mid=1.12, cup=0.10):
    """Pectoral / pelvic fin: a short base and a fan of rays, front to back."""
    t = np.linspace(0, 1, n)
    base = np.array([body.at(s0 + (s1 - s0) * k, g0 + (g1 - g0) * k, side, inset) for k in t])
    f, b = np.array(front, float), np.array(back, float)
    f, b = f / np.linalg.norm(f), b / np.linalg.norm(b)
    dirs = np.array([f + (b - f) * k for k in t])
    dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    lens = l_front + (l_back - l_front) * t
    lens = lens * (1 + (mid - 1) * np.sin(np.pi * t))
    m = np.array([side, 1, 1])
    normal = np.cross(f, b)
    normal /= np.linalg.norm(normal)
    if normal[0] < 0:
        normal = -normal
    builder.fin(rect, base, dirs * m, lens, part, RIGHT if side > 0 else LEFT, rows, cup=normal * m * cup)
    return base[0], dirs[0] * m, lens[0]


def median(body, builder, rect, s0, s1, table, up, n, rows=6, bend=0.25, inset=0.0015, part=DORSAL, wave=0.0008):
    """Dorsal / anal fin. table rows: [t, height, sweep degrees], t = 0 rear."""
    t = np.linspace(0, 1, n)
    tb = np.array(table, float)
    h, sw = pchip(tb[:, 0], tb[:, 1], t), np.radians(pchip(tb[:, 0], tb[:, 2], t))
    base = np.array([body.at(s0 + (s1 - s0) * k, 0.0 if up else 1.0, 1, inset) for k in t])
    base[:, 0] = 0
    y = 1.0 if up else -1.0
    d = np.stack([np.zeros(n), np.cos(sw) * y, -np.sin(sw)], -1)
    builder.fin(rect, base, d, h, part, CENTER, rows, bend=(0, -0.06 * y, -bend), wave=wave)


def tail(body, builder, base_half, tip_half, shape, n=17, rows=7, y_off=0.0, embed=0.03, bulge=0.0):
    """Tail fin. shape rows: [-1 bottom .. 1 top, share of the tail length]."""
    t = np.linspace(-1, 1, n)
    sh = np.array(shape, float)
    L = body.base_z - body.tail_z
    cy = (body.section(np.array([0.02]))[0][0] + body.section(np.array([0.02]))[1][0]) / 2
    base = np.stack([np.zeros(n), cy + t * base_half, np.full(n, body.base_z + L * embed)], -1)
    tip = np.stack([np.zeros(n), cy + y_off + np.sign(t) * np.abs(t) ** (1 - bulge) * tip_half,
                    body.base_z - L * pchip(sh[:, 0], sh[:, 1], t)], -1)
    d = tip - base
    ln = np.linalg.norm(d, axis=1)
    builder.fin("tail", base, d / ln[:, None], ln, TAIL, CENTER, rows)


# ================================================================== mujair
def ikan_mujair():
    """Photo 1: deep pale silver-olive body with rows of dark scale spots,
    finely striped tail, spotted fins, a red pectoral base and pink lips."""
    B = Body(0.125, -0.125, -0.072, [
        [0.00, 0.0140, -0.0140, 0.0050], [0.05, 0.0155, -0.0150, 0.0060], [0.12, 0.0205, -0.0195, 0.0080],
        [0.24, 0.0335, -0.0320, 0.0125], [0.36, 0.0445, -0.0420, 0.0165], [0.48, 0.0500, -0.0468, 0.0192],
        [0.60, 0.0495, -0.0472, 0.0205], [0.72, 0.0430, -0.0445, 0.0205], [0.82, 0.0310, -0.0385, 0.0188],
        [0.90, 0.0175, -0.0305, 0.0158], [0.955, 0.0070, -0.0235, 0.0125], [1.00, -0.0010, -0.0180, 0.0098]],
        cap=0.955, tip_y=-0.0095, widest=0.48, e_top=1.95, e_bottom=2.1)
    sides = 40
    mouth = MouthLine(B, (0.1262, -0.0088), (0.1065, -0.0185), sides)
    z, y, g, s = B.z, B.y, B.g, B.s
    # Gill cover: the head is smooth, the rest carries scales.
    cz, cy, R = 0.0790, -0.0085, 0.0300
    ang = np.arctan2(y - cy, cz - z)                       # 0 = straight back
    rr = np.hypot((z - cz), (y - cy) * 0.93) * (1 - 0.055 * np.cos(ang * 2 - 0.5) + 0.03 * np.sin(ang * 3))
    ahead = smooth(cz - 0.006, cz + 0.010, z - (y - 0.018) * 0.55)
    cover = np.maximum(smooth(R + 0.0006, R - 0.0006, rr), ahead)
    behind = smooth(cz + 0.004, cz - 0.004, z)
    edge = gauss(rr - R, 0.0011) * behind * smooth(0.027, 0.018, y - cy)
    pre = gauss(rr - R * 0.62, 0.0012) * behind * smooth(0.012, 0.004, y - cy)
    eye_c = (0.0850, 0.0050)
    er = np.hypot(z - eye_c[0], y - eye_c[1])
    d, t = mouth.dist(z, y)
    along = smooth(1.12, 0.80, t)
    lip = (gauss(d - 0.0015, 0.0013) + gauss(d + 0.0017, 0.0014)) * along
    line = gauss(d, 0.00045) * along
    B.macro += 0.0008 * cover * behind + 0.0014 * lip - 0.0011 * line
    B.macro += 0.0010 * gauss(er - 0.0068, 0.0016) - 0.0006 * smooth(0.0052, 0.003, er)
    B.macro -= 0.0009 * gauss(d - 0.0048, 0.0014) * along                       # crease above the lip
    B.finish()

    h, dx, dy = B.shingles(35, 17)
    scaled = 1 - cover
    fade = scaled * smooth(0.0, 0.05, s)
    n1, n2, n3 = (noise(z.shape, w, w, i, 3) for i, w in ((1, 260), (2, 60), (3, 14)))
    B.micro += fade * (h * 0.00030 - 0.00012 * smooth(0.55, 1.0, np.hypot(dx, dy)))
    B.micro += fade * np.sin(np.hypot(dx - 0.6, dy) * 38) * 0.000006             # growth rings
    B.micro += cover * (n2 * 0.00010 + n3 * 0.00003) - 0.00025 * edge
    nostril = np.hypot(z - 0.1025, y - 0.0030)
    B.micro -= 0.0004 * smooth(0.0011, 0.0005, nostril)
    lateral = np.where(z > 0.0, g - 0.27, g - 0.50)
    lat = gauss(lateral, 0.010) * gauss(dy, 0.5) * scaled * smooth(0.05, -0.02, np.abs(z - 0.0) - 0.075)

    back, flank, belly = rgb(134, 137, 92), rgb(188, 190, 160), rgb(216, 212, 194)
    c = mix(back, flank, smooth(0.05, 0.42, g + 0.05 * n1))
    c = mix(c, rgb(206, 206, 140), 0.35 * gauss(g - 0.22, 0.16) * scaled)        # yellow-olive shoulder
    c = mix(c, belly, smooth(0.62, 0.92, g + 0.04 * n1))
    bars = smooth(0.2, 0.9, np.sin((s * 8.6 + 0.12 * n1) * 2 * np.pi)) * smooth(0.02, 0.12, s) * smooth(0.8, 0.45, g)
    c = mix(c, rgb(112, 116, 92), 0.20 * bars * scaled)
    # Every scale has a dark spot on its front half and a pale free edge.
    spot = np.exp(-(((dx + 0.05) / 0.50) ** 2 + (dy / 0.42) ** 2))
    amount = smooth(0.86, 0.55, g) * mix(0.95, 0.55, smooth(0.45, 0.75, s)) * (0.85 + 0.35 * n2)
    c = mix(c, rgb(48, 48, 40), np.clip(0.98 * spot * amount * fade, 0, 1))
    c = mix(c, rgb(222, 224, 202), 0.55 * smooth(0.40, 0.9, dx) * fade * smooth(0.95, 0.6, g))
    c = c * (1 - 0.30 * fade * smooth(0.78, 1.0, np.hypot(dx, dy)))[..., None]
    c = mix(c, c * 0.62, lat * 0.7)
    # Smooth grey-rose head with a pearly cheek.
    head = mix(rgb(138, 140, 106), rgb(178, 178, 166), smooth(0.10, 0.42, g + 0.05 * n1))
    head = mix(head, rgb(202, 186, 174), smooth(0.55, 0.85, g))
    head = mix(head, rgb(170, 182, 190), 0.40 * smooth(0.1, 0.9, n1 + 0.4) * gauss(rr - 0.017, 0.012))
    head = mix(head, rgb(214, 168, 156), 0.35 * gauss(er - 0.009, 0.004))
    head = head * (1 + 0.05 * n2 + 0.03 * n3)[..., None]
    c = mix(c, head, cover)
    c = mix(c, rgb(120, 122, 118), 0.55 * gauss(rr - R * 0.93, 0.0032) * behind * smooth(0.024, 0.014, np.abs(y - cy - 0.004)))
    c = mix(c, rgb(84, 78, 70), 0.60 * edge * smooth(-0.034, -0.012, y + 0.012))
    c = mix(c, rgb(150, 142, 132), 0.30 * pre)
    c = mix(c, rgb(204, 150, 140), np.clip(lip * 0.85, 0, 0.9))
    c = mix(c, rgb(66, 34, 32), np.clip(line * 1.0, 0, 1))
    c = mix(c, rgb(40, 34, 30), smooth(0.0012, 0.0006, nostril))
    red = np.hypot((z - 0.0470) * 1.1, y + 0.0135)
    c = mix(c, rgb(206, 74, 54), 0.75 * smooth(0.0075, 0.002, red + 0.001 * n2) * (1 - 0.85 * cover))
    c = mix(c, rgb(120, 112, 100), 0.5 * gauss(er - 0.0062, 0.0008))
    c = c * (1 + 0.04 * n2 + 0.02 * n3)[..., None]

    m = MeshBuilder().body(B, ring_positions(58), sides, mouth, mouth.jaw)
    A = Atlas()
    rough = 0.36 + 0.12 * (1 - h) * fade + 0.06 * cover + 0.03 * n3
    ao = 1 - 0.35 * np.clip(edge + line, 0, 1)
    A.put_body(B, c, rough, 0.12 * smooth(0.95, 0.5, g), ao, m.residual(B))

    # Tail: narrow pale and dark curved bars crossing dark rays.
    a, b = Atlas.grid("tail")
    r = rays(a, b, 15)
    ph = b * 10.5 + 0.55 * (np.abs(a - 0.5) * 2) ** 2 + 0.10 * noise(a.shape, 60, 60, 4)
    stripe = smooth(-0.25, 0.45, np.sin(ph * 2 * np.pi)) * smooth(0.05, 0.16, b)
    col = mix(rgb(206, 202, 178), rgb(84, 74, 62), stripe * 0.88)
    col = mix(col, rgb(74, 66, 54), 0.35 * (1 - r) * smooth(0.0, 0.2, b))
    col = mix(col, rgb(220, 214, 192), 0.35 * r)
    A.put("tail", col, ragged(a, b, 15, 0.022, 1), 0.45, r * 0.00035, (0.05, 0.053))
    tail(B, m, 0.0128, 0.0385, [[-1, 0.90], [-0.7, 0.985], [0, 0.955], [0.7, 0.985], [1, 0.90]], 19, 7, bulge=0.12)

    # Dorsal: hard spines in front (a = 1), a tall soft lobe behind.
    a, b = Atlas.grid("dorsal")
    r = rays(a, b, 27)
    soft = smooth(0.46, 0.34, a)
    wob = noise(a.shape, 40, 40, 6)
    sp = smooth(0.0, 0.55, np.cos(a * 27 * 2 * np.pi) * 0.62 + np.sin((b * 6.5 + a * 9) * 2 * np.pi) - 0.25 + 0.3 * wob)
    col = mix(rgb(120, 116, 92), rgb(78, 76, 64), smooth(0.2, 0.9, b))
    col = mix(col, rgb(214, 208, 168), 0.85 * sp * mix(0.45, 1.0, soft))
    col = mix(col, rgb(196, 194, 168), 0.6 * r * (1 - soft))
    col = mix(col, rgb(60, 56, 48), 0.6 * smooth(0.90, 0.97, b))
    spiny = smooth(0.012, -0.012, b - (0.98 - 0.16 * np.abs(np.cos(np.pi * a * 17)) ** 1.2))
    alpha = spiny * (1 - soft) + ragged(a, b, 27, 0.05, 2) * soft
    A.put("dorsal", col, alpha, 0.48, r * 0.0004, (0.12, 0.03))
    median(B, m, "dorsal", 0.135, 0.735, [[0, 0.024, 66], [0.07, 0.043, 63], [0.17, 0.038, 52], [0.32, 0.026, 42],
           [0.5, 0.0205, 38], [0.85, 0.0170, 40], [1, 0.008, 48]], True, 30, 5)

    a, b = Atlas.grid("anal")
    r = rays(a, b, 13)
    sp = smooth(0.1, 0.6, np.sin((b * 6.2 + a * 4) * 2 * np.pi) + 0.35 * noise(a.shape, 30, 30, 8))
    col = mix(rgb(196, 192, 172), rgb(112, 104, 88), 0.75 * sp * smooth(0.1, 0.4, b))
    col = mix(col, rgb(222, 216, 196), 0.4 * r)
    A.put("anal", col, ragged(a, b, 13, 0.06, 3), 0.48, r * 0.0004, (0.045, 0.028))
    median(B, m, "anal", 0.135, 0.385, [[0, 0.020, 66], [0.15, 0.036, 62], [0.45, 0.028, 50], [0.8, 0.019, 42], [1, 0.010, 40]], False, 13, 5)

    # Pectorals: long, clear, red at the base.
    a, b = Atlas.grid("pectoral")
    r = rays(a, b, 13)
    col = mix(rgb(214, 92, 70), rgb(222, 178, 158), smooth(0.02, 0.45, b))
    col = mix(col, rgb(206, 196, 178), smooth(0.4, 0.9, b))
    col = mix(col, rgb(160, 120, 104), 0.45 * (1 - r))
    A.put("pectoral", col, ragged(a, b, 13, 0.05, 4), 0.42, r * 0.0003, (0.02, 0.065))
    a, b = Atlas.grid("pelvic")
    r = rays(a, b, 7)
    col = mix(rgb(222, 212, 194), rgb(170, 164, 148), smooth(0.2, 1.0, b))
    col = mix(col, rgb(140, 132, 116), 0.40 * (1 - r))
    A.put("pelvic", col, ragged(a, b, 7, 0.07, 5), 0.45, r * 0.0004, (0.02, 0.045))
    for sd in (1, -1):
        paired(B, m, "pectoral", 0.615, 0.600, 0.565, 0.665, sd, (0.42, 0.10, -1), (0.30, -0.42, -1), 0.064, 0.026, PECTORAL, 9, 5, mid=1.08)
        paired(B, m, "pelvic", 0.620, 0.575, 0.945, 0.955, sd, (0.22, -0.62, -1), (0.10, -0.25, -1), 0.050, 0.020, PELVIC, 7, 4)
        p, n = eye_spot(B, (eye_c[0] - B.base_z) / (B.head_z - B.base_z), eye_c[1], sd)
        m.eye(p - n * 0.0004, n + [0, 0.02, 0.06], 0.0056, RIGHT if sd > 0 else LEFT)
    paint_eye(A, rgb(172, 164, 134), rgb(112, 102, 76), rgb(66, 60, 50), pupil=0.33, iris_size=0.66)
    return B, m, A, (0.0, -0.0105, 0.1225)


# ==================================================================== lele
def ikan_lele():
    """Photo 2: slippery black-brown back breaking up into a marbled cream
    flank, a broad flat head with a pink-lipped mouth and long pale barbels."""
    B = Body(0.175, -0.175, -0.138, [
        [0.00, 0.0115, -0.0110, 0.0036], [0.10, 0.0150, -0.0145, 0.0064], [0.25, 0.0185, -0.0180, 0.0100],
        [0.40, 0.0203, -0.0203, 0.0138], [0.55, 0.0212, -0.0238, 0.0180], [0.68, 0.0208, -0.0250, 0.0215],
        [0.78, 0.0185, -0.0225, 0.0232], [0.86, 0.0150, -0.0188, 0.0245], [0.92, 0.0112, -0.0155, 0.0240],
        [0.97, 0.0072, -0.0118, 0.0212], [1.00, 0.0050, -0.0092, 0.0185]],
        cap=0.955, tip_y=-0.0030, widest=0.46, e_top=2.15, e_bottom=2.5)
    sides = 36
    mouth = MouthLine(B, (0.1765, -0.0030), (0.1520, -0.0088), sides)
    z, y, x, g, s = B.z, B.y, np.abs(B.x), B.g, B.s
    d, t = mouth.dist(z, y)
    along = smooth(1.10, 0.92, t)
    lip = (gauss(d - 0.0013, 0.0011) + 1.15 * gauss(d + 0.0015, 0.0013)) * along
    line = gauss(d, 0.00055) * along
    # Gill opening: a soft fold running down behind the head.
    fold = z - (0.1130 - 0.010 * np.cos((g - 0.62) * 5.0))
    gill = gauss(fold, 0.0011) * smooth(0.30, 0.42, g) * smooth(1.0, 0.9, g)
    head = smooth(-0.002, 0.002, fold)
    eye_c = (0.1470, 0.0052)
    er = np.hypot(z - eye_c[0], y - eye_c[1])
    B.macro += 0.0013 * lip - 0.0013 * line
    B.macro += 0.0010 * smooth(0.0, 0.006, fold) * smooth(0.012, 0.004, fold) * smooth(0.3, 0.5, g) - 0.0009 * gill
    B.macro += 0.0007 * gauss(er - 0.0042, 0.0014)
    B.macro += 0.0011 * gauss(g - 0.30, 0.10) * head * smooth(0.160, 0.140, z)    # jaw muscles
    B.macro -= 0.0008 * gauss(g, 0.045) * head * smooth(0.158, 0.146, z)          # groove on the skull
    B.finish()

    shp = z.shape
    n0, n1, n2, n3, n4 = (noise(shp, w, w * 1.5, i, 3) for i, w in ((11, 300), (12, 110), (13, 46), (14, 20), (15, 7)))
    B.micro += n3 * 0.00005 + n4 * 0.000018
    B.micro += 0.00010 * head * smooth(0.45, 0.2, g) * np.abs(noise(shp, 26, 40, 16, 2))
    body = 1 - head
    B.micro -= 0.00007 * body * np.abs(np.sin(s * 90 + g * 2 + n1 * 0.6)) ** 10 * smooth(0.1, 0.4, g)  # muscle folds
    lat_g = 0.44 + 0.02 * smooth(0.5, 0.8, s)
    lat = gauss(g - lat_g, 0.006) * body
    B.micro += lat * 0.00012

    dark, brown = rgb(34, 29, 27), rgb(66, 55, 47)
    cream, pale = rgb(188, 176, 156), rgb(222, 210, 194)
    # The dark back gives way to a pale flank; patches of each invade the other.
    level = g + 0.085 * n1 + 0.045 * n2 - 0.03 * n0
    cut = mix(0.60, 0.66, smooth(0.70, 0.95, s))
    pale_m = smooth(cut - 0.17, cut + 0.06, level)
    c = mix(mix(dark, brown, smooth(-0.3, 0.9, n0 + 0.4 * n2 + (g - 0.25))), cream, pale_m)
    c = mix(c, pale, smooth(0.76, 0.95, g + 0.02 * n1))
    marble = smooth(0.12, 0.42, n2 + 0.35 * n3) * smooth(0.40, 0.52, g) * smooth(0.97, 0.76, g + 0.10 * smooth(0.45, 0.75, s))
    c = mix(c, rgb(60, 52, 46), 0.80 * marble)
    freckle = smooth(0.42, 0.62, n3 + 0.3 * n4) * smooth(0.45, 0.6, g) * smooth(1.0, 0.85, g)
    c = mix(c, rgb(74, 64, 56), 0.60 * freckle)
    lights = smooth(0.35, 0.75, n2 - 0.2 * n3) * gauss(g - 0.40, 0.13) * body
    c = mix(c, rgb(132, 118, 100), 0.42 * lights)
    c = mix(c, rgb(178, 132, 116), 0.18 * gauss(g - 0.62, 0.12) * smooth(0.0, 0.8, n0 + 0.2))   # blood tint
    c = mix(c, rgb(150, 136, 116), 0.35 * lat)
    # Head: darker on top, olive cheek, cream throat, pink lips.
    c = mix(c, mix(rgb(38, 32, 29), rgb(94, 78, 62), smooth(0.28, 0.52, g + 0.04 * n1)), 0.75 * head * smooth(0.66, 0.50, g + 0.04 * n2))
    c = mix(c, rgb(226, 206, 188), 0.6 * head * smooth(0.66, 0.84, g))
    c = mix(c, rgb(196, 128, 104), np.clip(lip * 0.80, 0, 0.85) * mix(0.65, 1.0, smooth(0.001, -0.001, d)))
    c = mix(c, rgb(120, 48, 40), np.clip(line * 1.0, 0, 1))
    c = mix(c, rgb(48, 34, 30), 0.60 * gill)
    c = mix(c, rgb(96, 84, 72), 0.6 * gauss(er - 0.0036, 0.0007))
    nostril = np.hypot(z - 0.1610, y - 0.0040)
    c = mix(c, rgb(20, 16, 15), smooth(0.0010, 0.0005, nostril))
    c = c * (1 + 0.06 * n3 + 0.04 * n4)[..., None]

    m = MeshBuilder().body(B, ring_positions(64, 0.7), sides, mouth, mouth.jaw)
    A = Atlas()
    rough = 0.22 + 0.05 * n2 + 0.05 * np.abs(n4) + 0.08 * smooth(0.6, 0.9, g)
    A.put_body(B, c, rough, 0.0, 1 - 0.4 * np.clip(gill + line, 0, 1), m.residual(B))

    def skin_fin(rect, n, seed, size, light=0.25, edge=0.05, tip=rgb(92, 76, 70)):
        a, b = Atlas.grid(rect)
        r = rays(a, b, n, seed)
        nn = noise(a.shape, 60, 40, seed, 3)
        col = mix(rgb(52, 44, 40), rgb(38, 33, 34), smooth(0.2, 0.8, b))
        col = mix(col, rgb(128, 112, 94), light * smooth(0.1, 0.7, nn))
        col = mix(col, tip, 0.55 * smooth(0.82, 1.0, b))
        col = mix(col, rgb(86, 74, 66), 0.35 * r)
        A.put(rect, col, ragged(a, b, n, edge * 0.6, seed), 0.32, r * 0.00022, size)
    skin_fin("dorsal", 62, 21, (0.18, 0.014))
    skin_fin("anal", 48, 22, (0.13, 0.012), 0.45)
    skin_fin("tail", 18, 23, (0.03, 0.036), 0.35)
    skin_fin("pectoral", 9, 24, (0.012, 0.03), 0.30, 0.07, rgb(134, 104, 92))
    skin_fin("pelvic", 6, 25, (0.01, 0.018), 0.55, 0.07, rgb(150, 124, 110))
    tail(B, m, 0.0100, 0.0195, [[-1, 0.72], [-0.6, 0.92], [0, 1.0], [0.6, 0.92], [1, 0.72]], 15, 6, embed=0.12)
    if LELE_LONG_DORSAL:
        median(B, m, "dorsal", 0.035, 0.700, [[0, 0.0085, 58], [0.06, 0.0125, 48], [0.5, 0.0145, 40], [0.92, 0.0125, 42], [1, 0.006, 52]], True, 34, 3, wave=0.0010)
    else:
        median(B, m, "dorsal", 0.640, 0.680, [[0, 0.010, 55], [0.6, 0.017, 45], [1, 0.012, 45]], True, 6, 4)
    median(B, m, "anal", 0.030, 0.500, [[0, 0.0080, 58], [0.06, 0.0115, 48], [0.5, 0.0125, 42], [0.92, 0.0105, 44], [1, 0.005, 52]], False, 26, 3, wave=0.0010)

    swatch(A, "swatch_a", rgb(196, 142, 122), rgb(226, 182, 162), 0.30)            # pale upper barbels
    swatch(A, "swatch_b", rgb(150, 116, 100), rgb(206, 170, 150), 0.32)
    for sd in (1, -1):
        tag = RIGHT if sd > 0 else LEFT
        o, dr, ln = paired(B, m, "pectoral", 0.800, 0.775, 0.700, 0.760, sd, (0.85, -0.42, -0.80), (0.32, -0.18, -1), 0.030, 0.018, PECTORAL, 8, 4)
        k = np.linspace(0, 0.86, 5)
        m.tube([o + dr * ln * q for q in k], [0.0014, 0.0013, 0.0011, 0.0008, 0.0003], "swatch_b", PECTORAL, tag, (0, 0.86), 6)
        paired(B, m, "pelvic", 0.500, 0.480, 0.900, 0.920, sd, (0.55, -0.62, -1), (0.2, -0.3, -1), 0.018, 0.011, PELVIC, 6, 3)
        p, n = eye_spot(B, (eye_c[0] - B.base_z) / (B.head_z - B.base_z), eye_c[1], sd)
        m.eye(p - n * 0.0008, n + [0, 0.1, 0.1], 0.0030, tag)

        def barbel(sq, y0, direction, length, radius, curl, rect, segs=6, n=9):
            root = B.at_height(sq, y0, sd, 0.0022)
            dv = np.array(direction, float)
            dv = dv / np.linalg.norm(dv) * [sd, 1, 1]
            cv = np.array(curl, float) * [sd, 1, 1]
            q = np.linspace(0, 1, n)
            m.tube([root + dv * length * i + cv * length * i * i for i in q],
                   [radius * (1 - 0.72 * i ** 0.8) for i in q], rect, PELVIC, tag, (0, 1), segs)
        barbel(0.955, -0.0035, (0.95, 0.05, 0.10), 0.078, 0.00125, (-0.42, -0.10, -0.62), "swatch_a")   # maxillary, longest
        barbel(0.962, 0.0045, (0.65, 0.55, 0.45), 0.036, 0.00080, (0.05, -0.20, -0.55), "swatch_a", 5, 7)
        barbel(0.950, -0.0100, (0.60, -0.65, 0.10), 0.044, 0.00090, (0.0, 0.15, -0.60), "swatch_b", 5, 7)
        barbel(0.935, -0.0128, (0.25, -0.85, 0.10), 0.032, 0.00085, (0.05, 0.20, -0.55), "swatch_b", 5, 7)
    paint_eye(A, rgb(112, 104, 88), rgb(70, 62, 50), rgb(34, 29, 26), pupil=0.34, iris_size=0.66)
    return B, m, A, (0.0, -0.0045, 0.1715)


# =============================================================== sapu-sapu
def worm_pattern(shape, lam_x, lam_y, force, seed, steps=60):
    """Turing (reaction-diffusion like) labyrinth. lam_*: three stripe
    spacings in texels; force: list of (weight map per spacing), bias map."""
    weights, bias = force
    u = noise(shape, lam_x[1], lam_y[1], seed)
    for _ in range(steps):
        nxt = np.zeros(shape)
        for lx, ly, w in zip(lam_x, lam_y, weights):
            nxt += w * (blur(u, lx * 0.16, ly * 0.16) - blur(u, lx * 0.34, ly * 0.34))
        u = np.tanh(6.0 * nxt + bias)
    return u


def ikan_sapu_sapu():
    """Photo 3: armoured pleco. A fine maze on the head grows into rows of
    bold tan blotches on the plates; striped sail fins, sucker mouth below."""
    B = Body(0.170, -0.170, -0.072, [
        [0.00, 0.0120, -0.0085, 0.0058], [0.10, 0.0128, -0.0095, 0.0082], [0.24, 0.0158, -0.0120, 0.0135],
        [0.40, 0.0215, -0.0155, 0.0205], [0.55, 0.0275, -0.0180, 0.0272], [0.66, 0.0295, -0.0190, 0.0315],
        [0.76, 0.0262, -0.0190, 0.0335], [0.85, 0.0190, -0.0180, 0.0318], [0.92, 0.0112, -0.0168, 0.0280],
        [0.97, 0.0040, -0.0158, 0.0238], [1.00, 0.0000, -0.0150, 0.0205]],
        cap=0.915, tip_y=-0.0108, widest=0.27, e_top=1.85, e_bottom=3.2)
    sides = 40
    z, y, g, s, x = B.z, B.y, B.g, B.s, B.x
    shp = z.shape
    H = ATLAS_H
    under = smooth(0.60, 0.70, g)
    hs = 0.715 + 0.045 * np.cos(np.clip(g / 0.6, 0, 1) * np.pi)       # rear edge of the head shield
    head = smooth(hs - 0.004, hs + 0.004, s)
    n1, n2, n3, n4 = (noise(shp, w, w, i, 3) for i, w in ((31, 200), (32, 60), (33, 18), (34, 6)))

    # Armour plates: 4 rows on each side, about 26 along the body.
    rows4 = np.array([0.0, 0.17, 0.33, 0.47, 0.60])
    k = np.clip(np.searchsorted(rows4, g[:, 0], side="right") - 1, 0, 3)
    pv = ((g[:, 0] - rows4[k]) / (rows4[k + 1] - rows4[k]))[:, None] * np.ones(shp)
    kk = k[:, None] * np.ones(shp)
    chevron = np.where(kk % 2 == 0, pv, 1 - pv) * 0.55
    pu = s * 34 - chevron
    pf = pu - np.floor(pu)                                             # 0 rear edge .. 1 front
    plates = (1 - head) * (1 - under) * smooth(0.0, 0.03, s)
    seam = np.maximum(smooth(0.16, 0.0, pf), smooth(0.10, 0.0, np.minimum(pv, 1 - pv)) * 0.8)
    eye_c = (0.1190, 0.0165)
    er = np.hypot(z - eye_c[0], (y - eye_c[1]) * 1.1)
    mz, mr = 0.1430, np.hypot(z - 0.1430, x * 0.92)                    # sucker mouth disc
    down = smooth(0.72, 0.80, g)
    B.macro += 0.0011 * plates * gauss(pv - 0.5, 0.28) * smooth(0.15, 0.7, 1 - pf * 0.6)
    B.macro += 0.0020 * gauss(er - 0.0050, 0.0020) * smooth(0.55, 0.35, g)
    B.macro -= 0.0012 * smooth(0.0045, 0.003, er)
    B.macro += (0.0022 * gauss(mr - 0.0118, 0.0030) - 0.0028 * smooth(0.0085, 0.004, mr)) * down
    B.finish()

    B.micro += plates * (0.00050 * (1 - pf) - 0.00035 * seam)
    B.micro += (1 - under) * (np.abs(n4) * 0.00007 + np.maximum(n3, 0) * 0.00005)   # tiny bristles
    B.micro += under * n3 * 0.00006 + down * gauss(mr - 0.0118, 0.004) * n4 * 0.00010
    suture = np.abs(noise(shp, 150, 150, 35, 2))
    B.micro -= head * (1 - under) * smooth(0.05, 0.0, suture) * 0.00020

    # The maze is grown at half size and enlarged: small on the snout, large behind.
    half = (slice(0, H, 2), slice(0, None, 2))
    sh = s[half]
    fine = smooth(0.80, 0.90, sh)
    big = smooth(0.755, 0.70, sh)
    mid = np.clip(1 - fine - big, 0, 1)
    tip = smooth(0.955, 0.985, sh)
    bias = -1.05 * (seam * plates)[half] + 0.55 * (gauss(pf - 0.55, 0.3) * gauss(pv - 0.5, 0.35) * plates)[half] + 0.02
    u = worm_pattern(sh.shape, (8.5, 11.5, 17, 8.5), (12, 14, 30, 24), ((fine * (1 - tip), mid, big, fine * tip), bias), 77)
    rr, cc = np.meshgrid(np.arange(H + 1) / 2 % (H // 2), np.arange(BODY_W) / 2, indexing="ij")
    maze = bilinear(np.vstack([u, u[:1]]), cc, rr)
    maze = smooth(-0.40, 0.40, maze + 0.08 * n3)

    tan = mix(rgb(158, 144, 104), rgb(184, 168, 126), smooth(-0.5, 0.8, n1))
    tan = mix(tan, rgb(140, 128, 92), smooth(0.35, 0.0, g))
    ink = rgb(34, 31, 25)
    c = mix(ink, tan, maze)
    # Underside: dusty tan with softer, broken spots.
    uc = mix(rgb(186, 170, 136), rgb(92, 82, 62), 0.60 * (1 - maze))
    c = mix(c, uc, under)
    c = c * (1 - 0.22 * seam * plates)[..., None]
    c = mix(c, rgb(196, 162, 136), 0.80 * down * smooth(0.0175, 0.0145, mr))
    c = mix(c, rgb(122, 70, 58), 0.80 * down * smooth(0.0080, 0.0050, mr))
    c = mix(c, rgb(26, 22, 18), 0.6 * gauss(er - 0.0042, 0.0009) * smooth(0.55, 0.35, g))
    nostril = np.hypot(z - 0.1370, y - 0.0085)
    c = mix(c, rgb(18, 15, 12), smooth(0.0016, 0.0009, nostril) * (1 - under))
    B.micro -= 0.0004 * smooth(0.0016, 0.0009, nostril) * (1 - under)
    c = c * (1 + 0.05 * n2 + 0.06 * n4)[..., None]

    m = MeshBuilder().body(B, ring_positions(60, 0.75), sides)
    A = Atlas()
    rough = 0.52 + 0.06 * n2 + 0.10 * np.abs(n4) - 0.06 * (1 - maze)
    A.put_body(B, c, rough, 0.0, 1 - 0.30 * seam * plates, m.residual(B))

    def striped(rect, n, seed, size, warp=0.5, edge=0.03, breaks=0.0, along=False):
        """Tan rays with ink lines between them, broken into dashes."""
        a, b = Atlas.grid(rect)
        wob = noise(a.shape, 26, 90, seed, 2)
        ph = a * n + warp * 0.35 * wob
        ray = 0.5 - 0.5 * np.cos(2 * np.pi * ph)
        dash = 0.5 + 0.5 * np.sin(2 * np.pi * (b * 7 + 0.5 * np.floor(ph) + 0.5 * wob))
        ink_m = smooth(0.62, 0.38, ray + breaks * (dash - 0.35))
        ink_m = np.maximum(ink_m, breaks * 0.9 * smooth(0.30, 0.12, dash))
        col = mix(rgb(176, 152, 116), rgb(190, 156, 118), smooth(0.4, 1, b))
        col = mix(col, rgb(40, 34, 28), 0.92 * ink_m * smooth(-0.02, 0.06, b))
        col = mix(col, rgb(196, 140, 104), 0.5 * smooth(0.93, 1.0, b))
        col = col * (1 + 0.05 * noise(a.shape, 8, 8, seed + 1))[..., None]
        A.put(rect, col, ragged(a, b, n, edge, seed), 0.5, ray * 0.0004, size)
    striped("dorsal", 13, 41, (0.075, 0.06), 0.5, 0.045)
    striped("tail", 15, 42, (0.04, 0.08), 0.6, 0.03, 0.35)
    striped("pectoral", 8, 43, (0.02, 0.07), 0.5, 0.05, 0.10)
    striped("pelvic", 6, 44, (0.018, 0.05), 0.5, 0.05, 0.10)
    striped("anal", 6, 45, (0.015, 0.025), 0.4, 0.05, 0.10)
    striped("adipose", 4, 46, (0.02, 0.012), 0.4, 0.05)
    # Barred spines: tan with dark rings, as on the photo's fin edges.
    swatch(A, "swatch_a", rgb(150, 128, 88), rgb(196, 150, 108), 0.5, spots=rgb(84, 70, 48), seed=47)
    swatch(A, "swatch_b", rgb(196, 162, 136), rgb(210, 180, 150), 0.45, seed=48)

    # Lower tail lobe longer than the upper one.
    tail(B, m, 0.0088, 0.0400, [[-1, 1.0], [-0.72, 0.88], [-0.3, 0.60], [0.1, 0.53], [0.5, 0.63], [0.8, 0.80], [1, 0.90]], 19, 7, embed=0.05)
    median(B, m, "dorsal", 0.355, 0.655, [[0, 0.020, 62], [0.25, 0.034, 54], [0.55, 0.049, 44], [0.85, 0.060, 36], [1, 0.062, 34]], True, 17, 6, bend=0.14)
    o = B.at(0.655, 0.0, 1, 0.0015) * [0, 1, 1]
    sw = np.radians(34)
    q = np.linspace(0, 1, 7)
    m.tube([o + 0.0605 * i * np.array([0, np.cos(sw), -np.sin(sw)]) + 0.0620 * i * i * np.array([0, -0.06, -0.14]) for i in q],
           [0.0016 * (1 - 0.75 * i) for i in q], "swatch_a", DORSAL, CENTER, (0, 0.97), 6)
    median(B, m, "adipose", 0.105, 0.165, [[0, 0.004, 70], [0.6, 0.011, 58], [1, 0.013, 52]], True, 5, 2)
    median(B, m, "anal", 0.225, 0.290, [[0, 0.011, 60], [0.5, 0.020, 52], [1, 0.022, 46]], False, 7, 3)
    for sd in (1, -1):
        tag = RIGHT if sd > 0 else LEFT
        for args in (("pectoral", 0.755, 0.700, 0.585, 0.600, sd, (1.0, -0.10, -0.78), (0.42, -0.04, -1), 0.074, 0.036, PECTORAL, 11, 5, 0.002),
                     ("pelvic", 0.500, 0.455, 0.620, 0.660, sd, (0.85, -0.12, -0.90), (0.32, -0.05, -1), 0.048, 0.026, PELVIC, 8, 4, 0.002)):
            o, dr, ln = paired(B, m, *args)
            r0 = 0.0030 if args[0] == "pectoral" else 0.0020
            m.tube([o + dr * ln * i for i in np.linspace(0, 0.985, 7)], [r0 * (1 - 0.6 * i ** 1.5) for i in np.linspace(0, 1, 7)],
                   "swatch_a", args[10], tag, (0, 0.985), 7)
        p, n = eye_spot(B, (eye_c[0] - B.base_z) / (B.head_z - B.base_z), eye_c[1], sd)
        m.eye(p - n * 0.0006, n, 0.0036, tag)
        root = B.at(0.915, 0.80, sd, 0.0)                              # short mouth barbels
        m.tube([root + np.array([sd * 0.8, -0.30, -0.35]) * 0.016 * i for i in np.linspace(0, 1, 4)],
               [0.0011, 0.0009, 0.0006, 0.0002], "swatch_b", PELVIC, tag, (0, 0.6), 5)
    paint_eye(A, rgb(150, 128, 82), rgb(92, 74, 44), rgb(38, 32, 24), pupil=0.38, iris_size=0.68)
    return B, m, A, (0.0, -0.0190, 0.1450)


SPECIES = {"ikan_mujair": ikan_mujair, "ikan_lele": ikan_lele, "ikan_sapu_sapu": ikan_sapu_sapu}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    preview = os.path.abspath(argv[argv.index("--preview") + 1]) if "--preview" in argv else None
    views = argv[argv.index("--views") + 1].split(",") if "--views" in argv else ["side", "hero", "top", "head", "front", "below"]
    ids = [a for a in argv if a in SPECIES] or list(SPECIES)
    for name in ids:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        body, builder, atlas, mouth = SPECIES[name]()
        tex_dir = preview if "--no-export" in argv and preview else TEX_DIR
        paths = atlas.save(tex_dir, name)
        ob = builder.create(name)
        make_materials(ob, paths)
        ob["mouth"] = [float(v) for v in mouth]
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        lo, hi = np.array(builder.v).min(0), np.array(builder.v).max(0)
        print(f"FISH {name}: {len(builder.v)} vertices, {tris} triangles, z {lo[2]:.4f}..{hi[2]:.4f}, y {lo[1]:.4f}..{hi[1]:.4f}, x {hi[0]:.4f}")
        if "--no-export" not in argv:
            export_glb(ob, os.path.join(HERE, name + ".glb"))
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, name + ".blend"), relative_remap=True)
        if preview:
            render_views(ob, body.length, preview, name, views)


main()
