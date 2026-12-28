"""Builds Pak Bambang (Bapak Simulator 1.2) in Blender from an MPFB human.

Run headless (Blender 5.3 with the MPFB extension and the MakeHuman CC0
system asset pack installed):

    blender -b --python tools/character_builder/blender/build_pak_bambang.py -- [--preview DIR] [--quick] [--hide Obj,Obj] [--no-export]

Writes:
  assets/models/father/pak_bambang.glb              the character for Godot
  tools/character_builder/blender/pak_bambang.blend  the editable source

The base body, eyes, brows, lashes, teeth, tongue, hair and the T-shirt (the
top of "male_casualsuit06") come from MPFB / MakeHuman (CC0). The print decal,
sarung, sandals, glasses, mustache, goatee and props are made here. Rig: MPFB "game_engine" (pelvis, spine_01..03,
neck_01, head, clavicle_l, upperarm_l, lowerarm_l, hand_l, thigh_l, calf_l,
foot_l, ball_l, fingers), re-posed so the arms hang down at rest.
Faces use blend shapes (smile, laugh, surprised, confused, tired, blink,
jaw_open) combined from MPFB's FACS-style expression units.

Blender axes: Z up, he faces -Y, his left is +X. The glTF export turns this
into Godot's Y up, facing +Z.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

from bl_ext.blender_org.mpfb.services.humanservice import HumanService
from bl_ext.blender_org.mpfb.services.targetservice import TargetService

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
TEX = os.path.join(PROJECT, "assets", "textures", "father")
OUT_GLB = os.path.join(PROJECT, "assets", "models", "father", "pak_bambang.glb")
OUT_BLEND = os.path.join(HERE, "pak_bambang.blend")
MPFB_DATA = os.path.join(os.environ.get("APPDATA", ""), "Blender Foundation", "Blender", "5.3", "extensions",
                         ".user", "blender_org", "mpfb", "data")

# 34 years old (MakeHuman age 0.5 = 25 y, 1.0 = 90 y), ~1.70 m, a bit soft.
MACRO = {"gender": 1.0, "age": 0.6, "muscle": 0.56, "weight": 0.6, "height": 0.47,
         "proportions": 0.55, "cupsize": 0.5, "firmness": 0.5,
         "race": {"asian": 0.84, "caucasian": 0.04, "african": 0.12}}
# Extra MakeHuman targets: a fuller, squarer, more masculine face.
EXTRA_TARGETS = {
    "head-square": 0.45,
    "head-fat-incr": 0.2,
    "chin-width-incr": 0.45,
    "chin-prominent-incr": 0.25,
    "chin-bones-incr": 0.3,
    "l-cheek-bones-incr": 0.25,
    "r-cheek-bones-incr": 0.25,
    "neck-scale-horiz-incr": 0.4,
    "neck-scale-depth-incr": 0.3,
    "stomach-pregnant-incr": 0.15,
    "eyebrows-trans-down": 0.25,
}
SHIRT_ASSET = "male_casualsuit06"   # CC0 white T-shirt + jeans: the jeans are cut away
PARTS = [("clothes", SHIRT_ASSET), ("eyes", "low-poly"), ("eyebrows", "eyebrow008"), ("eyelashes", "eyelashes01"),
         ("teeth", "teeth_base"), ("tongue", "tongue01"), ("hair", "short02")]
SKIN = "young_asian_male"
# Multiplied into the (light) MakeHuman skin texture: a warm Indonesian tan.
SKIN_TINT = (0.86, 0.67, 0.53)
EYE_COLOR = "brown"

SHIRT_HEM_Z = 0.875     # T-shirt hem height (untucked, over the sarung)
SARUNG_TOP_Z_ABOVE_HEM = 0.07   # sarung top, inside the shirt
SARUNG_HEM_Z = 0.115
PLAID_TILE = 0.21       # metres per tartan repeat

# Blend shapes from MPFB expression units (asian set): name -> {unit: weight}.
EXPRESSIONS = {
    "smile": {"mouth-corner-puller": 0.75, "mouth-upward-retraction": 0.15,
              "eye-left-slit": 0.2, "eye-right-slit": 0.2},
    "laugh": {"mouth-open": 0.55, "mouth-corner-puller": 1.0, "mouth-upward-retraction": 0.3,
              "eye-left-slit": 0.55, "eye-right-slit": 0.55, "eyebrows-left-up": 0.15, "eyebrows-right-up": 0.15},
    "surprised": {"eyebrows-left-up": 1.0, "eyebrows-right-up": 1.0, "eye-left-opened-up": 0.7,
                  "eye-right-opened-up": 0.7, "mouth-open": 0.5, "mouth-pursing": 0.2},
    "confused": {"eyebrows-left-up": 0.75, "eyebrows-right-down": 0.6, "eyebrows-right-inner-up": 0.2,
                 "mouth-depression-retraction": 0.35, "mouth-part-later": 0.25},
    "tired": {"eye-left-closure": 0.5, "eye-right-closure": 0.5, "eyebrows-left-inner-up": 0.35,
              "eyebrows-right-inner-up": 0.35, "mouth-depression": 0.3},
    "blink": {"eye-left-closure": 1.0, "eye-right-closure": 1.0},
    "jaw_open": {"mouth-open": 1.0},
}


# ============================================================================ utils
def log(*a):
    print("[pak_bambang]", *a, flush=True)


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {"preview": None, "no_export": False, "hide": [], "quick": False}
    i = 0
    while i < len(argv):
        if argv[i] == "--preview":
            out["preview"] = argv[i + 1]
            i += 1
        elif argv[i] == "--no-export":
            out["no_export"] = True
        elif argv[i] == "--hide":
            out["hide"] = argv[i + 1].split(",")
            i += 1
        elif argv[i] == "--quick":
            out["quick"] = True
        i += 1
    return out


def activate(obj):
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def asset(subdir, name, ext=".mhclo"):
    path = os.path.join(MPFB_DATA, subdir, name, name + ext)
    if not os.path.exists(path):
        raise FileNotFoundError(path)
    return path


def mhmat_texture(mhmat_path, key="diffuseTexture"):
    with open(mhmat_path, encoding="utf-8", errors="ignore") as f:
        for line in f:
            parts = line.split()
            if len(parts) >= 2 and parts[0] == key:
                return os.path.join(os.path.dirname(mhmat_path), parts[1])
    return None


def rigged_meshes(rig):
    out = []
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        if any(m.type == "ARMATURE" and m.object == rig for m in o.modifiers):
            out.append(o)
    return out


def ss(a, b, x):
    """Smoothstep that also works with a > b."""
    if a == b:
        return 1.0 if x >= b else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def piecewise(x, table):
    if x <= table[0][0]:
        return table[0][1]
    for (x0, y0), (x1, y1) in zip(table, table[1:]):
        if x <= x1:
            return lerp(y0, y1, (x - x0) / max(1e-6, x1 - x0))
    return table[-1][1]


def new_object(name, mesh_data):
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# ============================================================================ materials
def material(name, color=(1, 1, 1, 1), image=None, roughness=0.7, alpha=None, normal=None,
             metallic=0.0, specular=0.5, double_sided=False, tint=None):
    """A plain Principled BSDF (what the glTF exporter understands). Alpha
    modes are finished in Godot by the import script."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if image:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image, check_existing=True)
        if tint:
            # glTF keeps a plain texture * factor: bake the tint into a copy of the image.
            tex.image = tinted_image(tex.image, tint)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha == "image":
            nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    if normal and os.path.exists(normal):
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = bpy.data.images.load(normal, check_existing=True)
        ntex.image.colorspace_settings.name = "Non-Color"
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    if isinstance(alpha, float):
        bsdf.inputs["Alpha"].default_value = alpha
    if alpha is not None:
        m.surface_render_method = "BLENDED"
    m.use_backface_culling = not double_sided
    return m


def tinted_image(img, tint):
    name = img.name + "_tinted"
    if name in bpy.data.images:
        return bpy.data.images[name]
    w, h = img.size
    px = list(img.pixels)
    for i in range(0, len(px), 4):
        px[i] *= tint[0]
        px[i + 1] *= tint[1]
        px[i + 2] *= tint[2]
    new = bpy.data.images.new(name, w, h, alpha=True)
    new.pixels = px
    new.pack()
    return new


def dark_iris_image(img):
    """A copy of an eye texture with the (saturated) iris turned a deep,
    near-black brown; the white of the eye stays."""
    import numpy as np
    name = img.name + "_dark"
    if name in bpy.data.images:
        return bpy.data.images[name]
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
    rgb = px[:, :3]
    sat = rgb.max(axis=1) - rgb.min(axis=1)
    k = np.clip((sat - 0.08) / 0.12, 0.0, 1.0)[:, None]
    lum = (rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32))[:, None]
    dark = lum * np.array([0.62, 0.46, 0.34], dtype=np.float32) * 0.8
    px[:, :3] = rgb * (1.0 - k) + dark * k
    new = bpy.data.images.new(name, w, h, alpha=True)
    new.pixels = px.ravel().tolist()
    new.pack()
    return new


def set_material(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


# ============================================================================ body
def build_body():
    bm = HumanService.create_human(macro_detail_dict=MACRO)
    bm.name = "Body"
    for stem, w in EXTRA_TARGETS.items():
        path = TargetService.target_full_path(stem)
        if path is None:
            log("missing target", stem)
            continue
        TargetService.load_target(bm, path, weight=w)
    # Rig first: parts added after it get weights interpolated from the body.
    rig = HumanService.add_builtin_rig(bm, "game_engine")
    rig.name = "Rig"
    rig.data.name = "Rig"
    for kind, name in PARTS:
        HumanService.add_mhclo_asset(asset(kind, name), bm, asset_type=kind, subdiv_levels=0,
                                     material_type="MAKESKIN")
    # Name the parts by kind.
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o != bm:
            for kind, name in PARTS:
                if name.lower() in o.name.lower():
                    o.name = kind.capitalize()
    return bm, rig


def bake_shape_keys(obj):
    """Freeze the current shape into the mesh and drop all shape keys."""
    if obj.data.shape_keys is None:
        return
    activate(obj)
    obj.shape_key_add(name="__mix", from_mix=True)
    mix = [v.co.copy() for v in obj.data.shape_keys.key_blocks["__mix"].data]
    bpy.ops.object.shape_key_remove(all=True)
    for v, co in zip(obj.data.vertices, mix):
        v.co = co


def remove_helpers(bm):
    """Delete the helper geometry the Mask modifier was hiding (keeps the blend shapes)."""
    activate(bm)
    for mod in list(bm.modifiers):
        if mod.type == "MASK":
            bm.modifiers.remove(mod)
    delete_verts(bm, lambda v, groups: groups.get("body", 0.0) < 0.5)
    for g in list(bm.vertex_groups):
        if g.name.startswith(("helper-", "joint-")) or g.name in ("HelperGeometry", "JointCubes", "body"):
            bm.vertex_groups.remove(g)


def delete_verts(obj, pred):
    """Deletes vertices where pred(bmesh vertex, {group name: weight}) is True (keeps shape keys)."""
    names = {g.index: g.name for g in obj.vertex_groups}
    me = obj.data
    b = bmesh.new()
    b.from_mesh(me)
    deform = b.verts.layers.deform.active
    kill = []
    for v in b.verts:
        groups = {names.get(i, ""): w for i, w in v[deform].items()} if deform else {}
        if pred(v, groups):
            kill.append(v)
    bmesh.ops.delete(b, geom=kill, context="VERTS")
    b.to_mesh(me)
    b.free()
    me.update()


def repose_rest(rig):
    """Arms hang at his sides, fingers relaxed; then that becomes the rest pose,
    so the Godot animator starts from a natural stance."""
    for obj in rigged_meshes(rig):
        bake_shape_keys(obj)
    activate(rig)
    bpy.ops.object.mode_set(mode="POSE")
    pose = rig.pose.bones

    def aim(name, direction):
        pb = pose[name]
        bpy.context.view_layer.update()
        head = pb.head.copy()
        cur = (pb.tail - pb.head).normalized()
        q = cur.rotation_difference(Vector(direction).normalized())
        pb.matrix = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head) @ pb.matrix
        bpy.context.view_layer.update()

    for s in (1.0, -1.0):
        sfx = "_l" if s > 0 else "_r"
        foot_dirs = {n: (pose[n + sfx].tail - pose[n + sfx].head).normalized() for n in ("foot", "ball")}
        aim("thigh" + sfx, (s * 0.03, 0.0, -1.0))
        aim("calf" + sfx, (s * 0.005, 0.03, -1.0))
        aim("foot" + sfx, foot_dirs["foot"])
        aim("ball" + sfx, foot_dirs["ball"])
        aim("upperarm" + sfx, (s * 0.15, 0.02, -1.0))
        aim("lowerarm" + sfx, (s * 0.07, -0.18, -1.0))
        aim("hand" + sfx, (s * 0.03, -0.12, -1.0))
    for s in ("_l", "_r"):
        for f in ("index", "middle", "ring", "pinky"):
            for k, ang in (("01", 0.2), ("02", 0.3), ("03", 0.22)):
                pb = pose.get(f + "_" + k + s)
                if pb:
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler.x += ang
    bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in rigged_meshes(rig):
        activate(obj)
        for mod in list(obj.modifiers):
            if mod.type == "ARMATURE":
                name = mod.name
                bpy.ops.object.modifier_apply(modifier=name)
                new = obj.modifiers.new("Armature", "ARMATURE")
                new.object = rig
    activate(rig)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="SELECT")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    body = bpy.data.objects["Body"]
    log("height after bake", round(max(v.co.z for v in body.data.vertices if v.co.z < 2.5), 3))


def assign_materials(bm):
    skin_mat = asset("skins", SKIN, ".mhmat")
    set_material(bm, material("Skin", image=mhmat_texture(skin_mat), roughness=0.55, specular=0.35, tint=SKIN_TINT))
    for kind, name in PARTS:
        obj = bpy.data.objects.get(kind.capitalize())
        if obj is None:
            log("part missing", kind)
            continue
        folder = os.path.join(MPFB_DATA, kind, name)
        if kind == "eyes":
            eye_tex = mhmat_texture(os.path.join(MPFB_DATA, "eyes", "materials", EYE_COLOR + ".mhmat"))
            mat = material("Eyes", image=eye_tex, roughness=0.12, specular=0.8)
            tex = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE")
            tex.image = dark_iris_image(tex.image)
            set_material(obj, mat)
        elif kind == "hair":
            set_material(obj, material("Hair", image=os.path.join(folder, name + "_diffuse.png"), alpha="image",
                                       roughness=0.6, normal=os.path.join(folder, name + "_normal.png"),
                                       double_sided=True, tint=(0.3, 0.27, 0.25)))
        elif kind in ("eyebrows", "eyelashes"):
            tex = mhmat_texture(os.path.join(folder, name + ".mhmat"))
            set_material(obj, material(kind.capitalize(), image=tex, alpha="image", roughness=0.8,
                                       double_sided=True, tint=(0.22, 0.19, 0.17)))
        elif kind == "clothes":
            # Plain white (the suit texture carries a logo); its normal map keeps the folds.
            set_material(obj, material("Shirt", color=(0.9, 0.89, 0.86, 1), roughness=0.92, specular=0.25,
                                       normal=os.path.join(folder, name + "_normal.png")))
        elif kind == "teeth":
            set_material(obj, material("Teeth", color=(0.86, 0.83, 0.76, 1), roughness=0.3))
        elif kind == "tongue":
            set_material(obj, material("Tongue", color=(0.55, 0.22, 0.22, 1), roughness=0.45))


# ============================================================================ landmarks
def group_verts(obj, group_name, min_w=0.5):
    g = obj.vertex_groups.get(group_name)
    if g is None:
        return []
    out = []
    for v in obj.data.vertices:
        for e in v.groups:
            if e.group == g.index and e.weight >= min_w:
                out.append(obj.matrix_world @ v.co)
    return out


def landmarks(bm, rig):
    L = {}
    lips = group_verts(bm, "lips", 0.3)
    xs = [p.x for p in lips]
    zs = [p.z for p in lips]
    L["mouth_l"] = max(lips, key=lambda p: p.x)
    L["mouth_r"] = min(lips, key=lambda p: p.x)
    L["lips_top"] = max(zs)
    L["lips_bottom"] = min(zs)
    L["mouth_c"] = Vector((0.0, min(p.y for p in lips), (L["mouth_l"].z + L["mouth_r"].z) * 0.5))
    eyes = bpy.data.objects["Eyes"]
    ev = [eyes.matrix_world @ v.co for v in eyes.data.vertices]
    for s, sfx in ((1, "_l"), (-1, "_r")):
        side = [p for p in ev if p.x * s > 0]
        c = sum(side, Vector()) / len(side)
        L["eye" + sfx] = c
        L["eye_r" + sfx] = max((p - c).length for p in side)
    head_top = max((bm.matrix_world @ v.co).z for v in bm.data.vertices)
    L["head_top"] = head_top
    ears = group_verts(bm, "ears", 0.3)
    for s, sfx in ((1, "_l"), (-1, "_r")):
        side = [p for p in ears if p.x * s > 0]
        L["ear" + sfx] = sum(side, Vector()) / len(side)
    bones = rig.data.bones
    L["bones"] = {b.name: (rig.matrix_world @ b.head_local, rig.matrix_world @ b.tail_local) for b in bones}
    log("landmarks: mouth", tuple(round(x, 3) for x in L["mouth_c"]), "eye_l", tuple(round(x, 3) for x in L["eye_l"]),
        "eye radius", round(L["eye_r_l"], 4), "head top", round(head_top, 3))
    return L


FINGERS = ("thumb", "index", "middle", "ring", "pinky")


def arm_low_names(obj):
    """Forearm, hand and finger groups."""
    return {g.name for g in obj.vertex_groups
            if g.name.startswith(("lowerarm", "hand")) or g.name.startswith(FINGERS)}


def weight_of(obj, v, names):
    total = 0.0
    for e in v.groups:
        if obj.vertex_groups[e.group].name in names:
            total += e.weight
    return total


# ============================================================================ shirt
def build_shirt_from_suit():
    """The T-shirt half of the casual suit: faces in the top of the UV map."""
    obj = bpy.data.objects["Clothes"]
    obj.name = "Shirt"
    me = obj.data
    b = bmesh.new()
    b.from_mesh(me)
    uv = b.loops.layers.uv.active
    # Split into connected pieces; the jeans pieces sit in the bottom of the UV map.
    seen = set()
    jeans = []
    for f in b.faces:
        if f in seen:
            continue
        piece, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            piece.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        v_mean = sum(l[uv].uv.y for g in piece for l in g.loops) / sum(len(g.loops) for g in piece)
        if v_mean < 0.55:
            jeans += piece
    bmesh.ops.delete(b, geom=jeans, context="FACES")
    bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context="VERTS")
    # The suit hem was made to tuck behind the jeans: trim it level.
    bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.z < SHIRT_HEM_Z - 0.012], context="VERTS")
    for v in b.verts:
        if v.is_boundary and v.co.z < SHIRT_HEM_Z + 0.035:
            v.co.z = SHIRT_HEM_Z
    b.to_mesh(me)
    b.free()
    me.update()
    hem = min(v.co.z for v in me.vertices)
    log("shirt hem", round(hem, 3))
    return obj, hem


def build_print(shirt):
    """The "I <heart> Istri" print: a decal 1.5 mm off the shirt front, UV by
    a front projection."""
    me = shirt.data
    zs = [v.co.z for v in me.vertices if abs(v.co.x) < 0.05]
    chest_top = max(zs) - 0.06
    size = 0.25
    z0, z1 = chest_top - size - 0.02, chest_top - 0.02
    b = bmesh.new()
    b.from_mesh(me)
    b.normal_update()
    faces = [f for f in b.faces
             if f.normal.y < -0.35 and all(abs(v.co.x) < size * 0.5 + 0.02 and z0 - 0.02 < v.co.z < z1 + 0.02 for v in f.verts)]
    keep = set(faces)
    bmesh.ops.delete(b, geom=[f for f in b.faces if f not in keep], context="FACES")
    for v in b.verts:
        v.co += v.normal * 0.0015
    uv = b.loops.layers.uv.verify()
    for f in b.faces:
        for loop in f.loops:
            p = loop.vert.co
            loop[uv].uv = ((p.x + size * 0.5) / size, (p.z - z0) / size)
    pm = bpy.data.meshes.new("Print")
    b.to_mesh(pm)
    b.free()
    pr = new_object("Print", pm)
    for g in shirt.vertex_groups:
        pr.vertex_groups.new(name=g.name)
    # weights came along with the mesh copy (deform layer)
    set_material(pr, material("Print", image=os.path.join(TEX, "shirt_print.png"), alpha="image", roughness=0.85))
    return pr


# ============================================================================ sarung
def ring_point(hw, df, db, yc, e, a):
    """Superellipse ring; a = 0 is the front (-Y)."""
    sn, cs = math.sin(a), math.cos(a)
    x = hw * math.copysign(abs(sn) ** (2.0 / e), sn)
    d = df if cs >= 0 else db
    y = yc - d * math.copysign(abs(cs) ** (2.0 / e), cs)
    return x, y


def build_sarung(bm, L, top_z):
    # Measure the hips and legs per height.
    pts = []
    for v in bm.data.vertices:
        p = bm.matrix_world @ v.co
        if SARUNG_HEM_Z - 0.05 < p.z < top_z + 0.05 and abs(p.x) < 0.3:
            if weight_of(bm, v, arm_low_names(bm) | {"upperarm_l", "upperarm_r"}) < 0.05:
                pts.append(p)
    rows = 28
    cols = 56
    zs = [lerp(top_z, SARUNG_HEM_Z, i / rows) for i in range(rows + 1)]
    params = []
    for z in zs:
        near = [p for p in pts if abs(p.z - z) < 0.03]
        hw = max(abs(p.x) for p in near) if near else 0.17
        ymin = min(p.y for p in near) if near else -0.12
        ymax = max(p.y for p in near) if near else 0.12
        params.append([hw, ymin, ymax])
    # The cloth hangs from the widest hip down: never narrower below it.
    widest = 0.0
    front = 0.0
    back = 0.0
    out = []
    for i, z in enumerate(zs):
        hw, ymin, ymax = params[i]
        if z < 0.95:
            widest = max(widest, hw)
            front = min(front, ymin)
            back = max(back, ymax)
            hw, ymin, ymax = widest, front, back
        flare = ss(0.8, SARUNG_HEM_Z, z) * 0.018
        m = lerp(0.005, 0.022, ss(0.9, 0.8, z))
        yc = (ymin + ymax) * 0.5
        out.append((z, hw + m + flare, (yc - ymin) + m + 0.004 + flare, (ymax - yc) + m + flare, yc))
    repeats = round(2.0 * math.pi * 0.17 / PLAID_TILE)
    b = bmesh.new()
    uv = b.loops.layers.uv.new()
    grid = []
    for i, (z, hw, df, db, yc) in enumerate(out):
        row = []
        for j in range(cols + 1):
            a = 2.0 * math.pi * j / cols
            x, y = ring_point(hw, df, db, yc, 2.3, a)
            hem_k = ss(0.9, SARUNG_HEM_Z, z)
            aw = (a + math.pi) % (2 * math.pi) - math.pi
            fold = math.exp(-((aw - 0.42) / 0.09) ** 2) * lerp(0.002, 0.01, hem_k)
            fold += (math.sin(a * 6.0 + 0.7) * 0.004 + math.sin(a * 11.0 + 2.1) * 0.0018) * hem_k
            r = Vector((x, y - yc, 0)).normalized()
            row.append(b.verts.new((x + r.x * fold, y + r.y * fold, z)))
        grid.append(row)
    # Hem turned inward (thickness).
    z, hw, df, db, yc = out[-1]
    row = []
    for j in range(cols + 1):
        p = grid[-1][j].co
        r = Vector((p.x, p.y - yc, 0)).normalized()
        row.append(b.verts.new((p.x - r.x * 0.006, p.y - r.y * 0.006, p.z + 0.012)))
    grid.append(row)
    for i in range(len(grid) - 1):
        for j in range(cols):
            f = b.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
            for k, (ii, jj) in enumerate(((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                zz = grid[min(ii, len(out) - 1)][jj].co.z
                f.loops[k][uv].uv = (jj / cols * repeats, (top_z - zz) / PLAID_TILE)
    shirt = bpy.data.objects.get("Shirt")
    if shirt:
        sp = [shirt.matrix_world @ v.co for v in shirt.data.vertices if v.co.z < top_z + 0.03]
        hem = min(p.z for p in sp)
        for v in b.verts:
            k = ss(hem - 0.03, hem + 0.005, v.co.z)
            if k <= 0.0:
                continue
            yc = out[0][4]
            d = Vector((v.co.x, v.co.y - yc))
            a = math.atan2(d.x, d.y)
            near = [Vector((p.x, p.y - yc)) for p in sp if abs(p.z - v.co.z) < 0.02]
            near = [q.length for q in near if abs(math.atan2(q.x, q.y) - a) < 0.12 or abs(abs(math.atan2(q.x, q.y) - a) - 2 * math.pi) < 0.12]
            if not near:
                continue
            limit = min(near) - 0.007
            if d.length > limit:
                d2 = d * lerp(1.0, limit / d.length, k)
                v.co.x, v.co.y = d2.x, d2.y + yc
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new("Sarung")
    b.to_mesh(me)
    b.free()
    obj = new_object("Sarung", me)
    groups = {n: obj.vertex_groups.new(name=n) for n in ("pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r")}
    for v in me.vertices:
        p = v.co
        hw = piecewise(p.z, [(o[0], o[1]) for o in reversed(out)])
        leg = ss(0.92, 0.45, p.z)
        left = max(0.0, min(1.0, 0.5 + 0.5 * (p.x / hw) * 1.6))
        shin = ss(0.5, 0.15, p.z) * 0.6
        w = {"pelvis": 1.0 - leg, "thigh_l": leg * left * (1 - shin), "thigh_r": leg * (1 - left) * (1 - shin),
             "calf_l": leg * left * shin, "calf_r": leg * (1 - left) * shin}
        for n, wt in w.items():
            if wt > 0.001:
                groups[n].add([v.index], wt, "REPLACE")
    set_material(obj, material("Sarung", image=os.path.join(TEX, "sarung_plaid.png"), roughness=0.86,
                               double_sided=True))
    return obj


# ============================================================================ tube helper
def tube(b, centers, radii, ref, segs=8, cap0=True, cap1=True, expo=2.0, closed=False):
    """Adds a tube to bmesh b. radii[k] = (along normal, along binormal)."""
    n = len(centers)
    rings = []
    for k in range(n):
        if closed:
            prev, nxt = centers[(k - 1) % n], centers[(k + 1) % n]
        else:
            prev, nxt = centers[max(k - 1, 0)], centers[min(k + 1, n - 1)]
        t = (Vector(nxt) - Vector(prev)).normalized()
        r = Vector(ref)
        nrm = (r - t * r.dot(t))
        if nrm.length < 1e-6:
            nrm = Vector((0, 0, 1)).cross(t)
        nrm.normalize()
        bn = t.cross(nrm).normalized()
        ring = []
        for j in range(segs):
            a = 2 * math.pi * j / segs
            cs, sn = math.cos(a), math.sin(a)
            ce = math.copysign(abs(cs) ** (2 / expo), cs)
            se = math.copysign(abs(sn) ** (2 / expo), sn)
            ring.append(b.verts.new(Vector(centers[k]) + nrm * ce * radii[k][0] + bn * se * radii[k][1]))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for r0, r1 in pairs:
        for j in range(segs):
            b.faces.new((r0[j], r0[(j + 1) % segs], r1[(j + 1) % segs], r1[j]))
    if not closed:
        if cap0:
            b.faces.new(list(reversed(rings[0])))
        if cap1:
            b.faces.new(rings[-1])
    return [v for r in rings for v in r]


def mesh_from_bmesh(name, b, groups_weights, mat):
    """groups_weights: callable(co) -> {bone: weight}."""
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    obj = new_object(name, me)
    groups = {}
    for v in me.vertices:
        for bone, w in groups_weights(v.co).items():
            if bone not in groups:
                groups[bone] = obj.vertex_groups.new(name=bone)
            groups[bone].add([v.index], w, "REPLACE")
    for p in me.polygons:
        p.use_smooth = True
    set_material(obj, mat)
    return obj


# ============================================================================ sandals
def build_sandals(bm):
    b = bmesh.new()
    for s in (1.0, -1.0):
        sfx = "_l" if s > 0 else "_r"
        foot = [bm.matrix_world @ v.co for v in bm.data.vertices
                if weight_of(bm, v, {"foot" + sfx, "ball" + sfx}) > 0.5 and (bm.matrix_world @ v.co).z < 0.05]
        ys = [p.y for p in foot]
        y_toe, y_heel = min(ys), max(ys)
        length = y_heel - y_toe
        prof = []
        for k in range(12):
            t = k / 11
            y = lerp(y_heel + 0.01, y_toe - 0.012, t)
            band = [p for p in foot if abs(p.y - y) < length * 0.06]
            if band:
                x0 = min(p.x for p in band) - 0.008
                x1 = max(p.x for p in band) + 0.008
            else:
                x0 = x1 = sum(p.x for p in foot) / len(foot)
            taper = math.sin(max(0.05, min(1.0, t * 1.05)) * math.pi) ** 0.35 if t > 0.85 or t < 0.08 else 1.0
            c = (x0 + x1) * 0.5
            prof.append(((c, y, 0.0065), (0.0065, (x1 - x0) * 0.5 * taper)))
        tube(b, [p for p, _ in prof], [r for _, r in prof], (0, 0, 1), segs=16, expo=6.0)
        # Thong straps from the toe post to both sides of the foot.
        xs = [p.x for p in foot]
        xc = sum(xs) / len(xs)
        inner = xc - s * 0.018
        post = Vector((inner, y_toe + length * 0.2, 0.015))
        top_z = max(p.z for p in foot if abs(p.y - (y_toe + length * 0.45)) < 0.02) if foot else 0.05
        for side in (1.0, -1.0):
            ox = s * side
            band = [p for p in foot if abs(p.y - (y_toe + length * 0.5)) < 0.015]
            edge_x = (max(p.x for p in band) if ox > 0 else min(p.x for p in band)) if band else xc + ox * 0.045
            pts = [post, Vector((inner + ox * 0.006, y_toe + length * 0.3, top_z * 0.75)),
                   Vector((lerp(xc, edge_x, 0.55), y_toe + length * 0.45, top_z + 0.004)),
                   Vector((edge_x + ox * 0.004, y_toe + length * 0.55, top_z * 0.5)),
                   Vector((edge_x + ox * 0.004, y_toe + length * 0.58, 0.012))]
            tube(b, pts, [(0.0035, 0.0035)] * len(pts), (0, 0, 1), segs=6)

    def weights(co):
        sfx = "_l" if co.x > 0 else "_r"
        return {"foot" + sfx: 1.0}
    return mesh_from_bmesh("Sandals", b, weights, material("Sandal", color=(0.06, 0.06, 0.07, 1), roughness=0.75))


# ============================================================================ glasses
def rounded_rect(a, half):
    c, s = math.cos(a), math.sin(a)
    e = 2.0 / 7.0
    return Vector((math.copysign(abs(c) ** e, c) * half[0], math.copysign(abs(s) ** e, s) * half[1]))


def head_half_width(bm, z, y_min, y_max):
    xs = [abs((bm.matrix_world @ v.co).x) for v in bm.data.vertices
          if abs((bm.matrix_world @ v.co).z - z) < 0.01 and y_min < (bm.matrix_world @ v.co).y < y_max]
    return max(xs) if xs else 0.075


def build_glasses(bm, L):
    b = bmesh.new()
    eye_l = L["eye_l"]
    er = L["eye_r_l"]
    plane_y = eye_l.y - er - 0.011
    cz = eye_l.z + 0.001
    half = (0.0232, 0.0162)
    lens_faces = []
    hinge = {}
    for s in (1.0, -1.0):
        sfx = "_l" if s > 0 else "_r"
        cx = L["eye" + sfx].x
        yaw = Matrix.Rotation(-s * 0.09, 3, "Z")
        centre = Vector((cx, plane_y, cz))
        pts, rad = [], []
        for k in range(32):
            a = 2 * math.pi * k / 32
            q = rounded_rect(a, half)
            pts.append(centre + yaw @ Vector((q.x, 0, q.y)))
            rad.append((0.0017, lerp(0.0019, 0.0028, ss(0.0, 0.8, math.sin(a)))))
        tube(b, pts, rad, yaw @ Vector((0, -1, 0)), segs=6, expo=3.0, closed=True)
        ring = []
        for k in range(24):
            a = 2 * math.pi * k / 24
            q = rounded_rect(a, (half[0] - 0.0015, half[1] - 0.0015))
            ring.append(centre + yaw @ Vector((q.x, 0.0005, q.y)))
        lens_faces.append(ring)
        hinge[s] = centre + yaw @ Vector((s * (half[0] + 0.001), 0.002, half[1] - 0.004))
    # Bridge.
    inner = L["eye_l"].x - half[0] + 0.001
    bridge = [Vector((lerp(inner, -inner, t / 4), plane_y - 0.001, cz + half[1] - 0.0045 + 0.003 * math.sin(t / 4 * math.pi)))
              for t in range(5)]
    tube(b, bridge, [(0.0019, 0.0022)] * 5, (0, -1, 0), segs=6, expo=3.0)
    # Temple arms back over the ears.
    for s in (1.0, -1.0):
        sfx = "_l" if s > 0 else "_r"
        ear = L["ear" + sfx]
        w_eye = head_half_width(bm, cz, plane_y, ear.y)
        pts = [hinge[s],
               Vector((s * (w_eye + 0.006), plane_y + 0.02, cz + 0.008)),
               Vector((s * (abs(ear.x) + 0.004), lerp(plane_y, ear.y, 0.7), cz + 0.006)),
               Vector((s * (abs(ear.x) + 0.002), ear.y + 0.006, cz - 0.002)),
               Vector((s * (abs(ear.x) - 0.002), ear.y + 0.022, cz - 0.022))]
        tube(b, pts, [(0.0017, 0.0034)] * 3 + [(0.0017, 0.0024)] * 2, (s, 0, 0), segs=6, expo=3.0)
    frame = mesh_from_bmesh("Glasses", b, lambda co: {"head": 1.0},
                            material("Frame", color=(0.025, 0.025, 0.027, 1), roughness=0.28, specular=0.6))
    lb = bmesh.new()
    for ring in lens_faces:
        lb.faces.new([lb.verts.new(p) for p in ring])
    lens = mesh_from_bmesh("Lenses", lb, lambda co: {"head": 1.0},
                           material("Lens", color=(0.85, 0.92, 1.0, 1), alpha=0.06, roughness=0.05, specular=0.5,
                                    double_sided=True))
    return frame, lens


# ============================================================================ expressions
def build_expressions(bm):
    """Loads the expression units, mixes them into game blend shapes, removes the units."""
    activate(bm)
    if bm.data.shape_keys is None:
        bm.shape_key_add(name="Basis")
    units = sorted({u for mix in EXPRESSIONS.values() for u in mix})
    folder = os.path.join(os.path.dirname(os.path.dirname(TargetService.target_full_path("head-square"))),
                          "expression", "units", "asian")
    for u in units:
        TargetService.load_target(bm, os.path.join(folder, u + ".target.gz"), weight=0.0, name="unit_" + u)
    keys = bm.data.shape_keys.key_blocks
    for name, mix in EXPRESSIONS.items():
        for k in keys:
            k.value = 0.0
        for u, w in mix.items():
            keys["unit_" + u].value = w
        k = bm.shape_key_add(name=name, from_mix=True)
        k.value = 0.0
    for u in units:
        bm.active_shape_key_index = list(keys.keys()).index("unit_" + u)
        bpy.ops.object.shape_key_remove()
    for k in bm.data.shape_keys.key_blocks:
        k.value = 0.0
    log("blend shapes", [k.name for k in bm.data.shape_keys.key_blocks])


def fit_proxy_expressions(bm, proxies):
    """Brows, lashes, eyes, teeth and tongue get the same blend shapes, by
    re-fitting them (MPFB's own proxy fitting) to each expression shape.
    Needs the helper geometry still in the body."""
    from bl_ext.blender_org.mpfb.services.clothesservice import ClothesService
    keys = bm.data.shape_keys.key_blocks
    captured = {}
    for name in list(EXPRESSIONS.keys()) + [None]:
        for k in keys:
            k.value = 1.0 if k.name == name else 0.0
        for obj in proxies:
            ClothesService.fit_clothes_to_human(obj, bm, set_parent=False)
            if name:
                captured[(obj.name, name)] = [v.co.copy() for v in obj.data.vertices]
    for k in keys:
        k.value = 0.0
    for obj in proxies:
        activate(obj)
        obj.shape_key_add(name="Basis")
        for name in EXPRESSIONS:
            kb = obj.shape_key_add(name=name)
            for d, co in zip(kb.data, captured[(obj.name, name)]):
                d.co = co
            kb.value = 0.0


# ============================================================================ facial hair
BEARD_STRANDS_PER_M = 40.0   # strand texture repeats per metre


def beard_texture(mask, x0, x1, z0, z1, front_y):
    """Strand texture times the beard mask, over the front projection
    (x0..x1, z0..z1). Transparent texels keep the dark hair colour, so
    filtering never bleeds a light fringe."""
    import numpy as np
    src = bpy.data.images.load(os.path.join(TEX, "beard_strands.png"), check_existing=True)
    sw, sh = src.size
    strands = np.array(src.pixels[:], dtype=np.float32).reshape(sh, sw, 4)
    w = 512
    h = int(round(w * (z1 - z0) / (x1 - x0)))
    out = np.zeros((h, w, 4), dtype=np.float32)
    hair_rgb = np.array([0.035, 0.03, 0.027], dtype=np.float32)
    for r in range(h):
        z = z0 + (r + 0.5) / h * (z1 - z0)
        sr = int(z * BEARD_STRANDS_PER_M * sh) % sh
        for c in range(w):
            x = x0 + (c + 0.5) / w * (x1 - x0)
            m = mask(Vector((x, front_y, z)))
            if m <= 0.0:
                continue
            sc = int((x - x0) * BEARD_STRANDS_PER_M * sw) % sw
            a = strands[sr, sc, 3]
            out[r, c, 3] = min(1.0, m * 1.25) * (0.35 + 0.65 * a)
    out[:, :, :3] = hair_rgb
    img = bpy.data.images.new("beard_baked", w, h, alpha=True)
    img.pixels = out.ravel().tolist()
    img.pack()
    return img


def build_facial_hair(bm, L):
    """Mustache and goatee: a copy of the face skin there (with the blend
    shapes, so a smile moves them), lifted off the skin, edge faded through
    alpha in its baked texture."""
    mx = L["mouth_l"].x
    lt, lb = L["lips_top"], L["lips_bottom"]
    mouth_z = L["mouth_c"].z
    front_y = L["mouth_c"].y

    def mask(p):
        if p.y > front_y + 0.035:
            return 0.0
        ax = abs(p.x) / (mx + 0.004)
        # Mustache: above the upper lip, drooping a little at the corners.
        top = lt + 0.014 - 0.004 * ax * ax
        bot = lt - 0.002 - 0.008 * ax ** 3
        m1 = ss(1.05, 0.85, ax) * ss(bot - 0.002, bot + 0.002, p.z) * ss(top + 0.002, top - 0.002, p.z)
        # Goatee: under the lower lip, round over the chin.
        gz0 = lb - 0.006
        gz1 = lb - 0.05
        hw = piecewise((gz0 - p.z) / (gz0 - gz1), [(0, 0.008), (0.25, 0.017), (0.65, 0.021), (1.0, 0.012)])
        m2 = ss(hw + 0.003, hw - 0.002, abs(p.x)) * ss(gz0 + 0.002, gz0 - 0.002, p.z) * ss(gz1 - 0.004, gz1 + 0.004, p.z)
        return max(m1, m2)

    me = bm.data.copy()
    obj = new_object("Beard", me)
    for g in bm.vertex_groups:
        obj.vertex_groups.new(name=g.name)
    m = {v.index: mask(v.co) for v in me.vertices}
    delete_verts(obj, lambda v, g: max([m.get(v.index, 0)] + [m.get(e.other_vert(v).index, 0) for e in v.link_edges]) < 0.02)
    # Grow the patch by one ring of neighbours, subdivide twice, cut again: a
    # finer outline than the face polygons give.
    for _ in range(2):
        activate(obj)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.subdivide(number_cuts=1, smoothness=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")
    delete_verts(obj, lambda v, g: mask(v.co) < 0.02)
    # Re-evaluate on the kept verts (indices changed).
    me = obj.data
    me.update()
    vals = [mask(v.co) for v in me.vertices]
    normals = [v.normal.copy() for v in me.vertices]
    lift = [0.0008 + 0.0022 * x for x in vals]
    if me.shape_keys:
        for kb in me.shape_keys.key_blocks:
            for i, d in enumerate(kb.data):
                d.co = d.co + normals[i] * lift[i]
    for i, v in enumerate(me.vertices):
        v.co = v.co + normals[i] * lift[i]
    for ca in list(me.color_attributes):
        me.color_attributes.remove(ca)
    # One front projection over the beard area; the soft edge is baked into the texture.
    xs = [v.co.x for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    x0, x1 = min(xs) - 0.003, max(xs) + 0.003
    z0, z1 = min(zs) - 0.003, max(zs) + 0.003
    uv = me.uv_layers.active or me.uv_layers.new()
    for poly in me.polygons:
        for li in poly.loop_indices:
            p = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = ((p.x - x0) / (x1 - x0), (p.z - z0) / (z1 - z0))
    img = beard_texture(mask, x0, x1, z0, z1, front_y)
    for mod in list(obj.modifiers):
        if mod.type != "ARMATURE":
            obj.modifiers.remove(mod)
    mat = material("Beard", image=os.path.join(TEX, "beard_strands.png"), alpha="image",
                   roughness=0.9, double_sided=False)
    next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE").image = img
    set_material(obj, mat)
    return obj


# ============================================================================ cleanup
def hide_covered_body(bm, L, shirt_hem):
    """Delete body skin that is always under the shirt or the sarung."""
    neck = {"neck_01", "head"}
    arms_low = arm_low_names(bm)

    stats = {"suit": 0, "sarung": 0, "under_shirt": 0}
    from mathutils.kdtree import KDTree
    shirt = bpy.data.objects["Shirt"]
    sv = shirt.data.vertices
    tree = KDTree(len(sv))
    for i, v in enumerate(sv):
        tree.insert(v.co, i)
    tree.balance()
    # Rings from the shirt's open edges (collar, sleeves, hem): skin seen through them stays.
    sb = bmesh.new()
    sb.from_mesh(shirt.data)
    sb.verts.ensure_lookup_table()
    ring = {v.index: 0 for v in sb.verts if v.is_boundary}
    front = [sb.verts[i] for i in ring]
    for r in range(1, 4):
        nxt = []
        for v in front:
            for e in v.link_edges:
                o = e.other_vert(v)
                if o.index not in ring:
                    ring[o.index] = r
                    nxt.append(o)
        front = nxt
    sb.free()

    def under_shirt(p, poke=0.006):
        co, i, dist = tree.find(p)
        if dist > 0.04 or i in ring:
            return False
        n = sv[i].normal
        d = p - co
        along = d.dot(n)
        lateral = (d - n * along).length
        return along < poke and lateral < 0.01

    def covered(v, g):
        p = v.co
        if sum(g.get(n, 0.0) for n in arms_low) > 0.05:
            return False
        upper = g.get("upperarm_l", 0.0) + g.get("upperarm_r", 0.0)
        if p.z > shirt_hem and under_shirt(p, 0.018 if upper > 0.3 else 0.006):
            stats["under_shirt"] += 1
            return True
        if p.z > 0.24 and any(w > 0.5 for n, w in g.items() if n.startswith("Delete")):
            stats["suit"] += 1
            return True          # the suit's own "covered" group (shirt + jeans)
        if sum(g.get(n, 0.0) for n in neck) > 0.05:
            return False
        if 0.24 < p.z < shirt_hem + 0.04 and abs(p.x) < 0.2:
            stats["sarung"] += 1
            return True          # under the sarung
        return False
    before = len(bm.data.vertices)
    delete_verts(bm, covered)
    log("covered body deleted", stats, before, "->", len(bm.data.vertices))


# ============================================================================ props
def build_props(rig, L):
    hand_head, hand_tail = L["bones"]["hand_r"]
    hand_dir = (hand_tail - hand_head).normalized()
    grip = hand_head + hand_dir * 0.075 + Vector((0.012, 0, 0))
    # Spoon: through the fist, pointing forward.
    b = bmesh.new()
    pts = [grip + Vector((0, 0.03, 0)), grip + Vector((0, -0.04, 0.002)), grip + Vector((0, -0.1, 0.01))]
    tube(b, pts, [(0.003, 0.0045), (0.0025, 0.004), (0.002, 0.003)], (0, 0, 1), segs=6)
    bmesh.ops.create_uvsphere(b, u_segments=10, v_segments=6, radius=1.0,
                              matrix=Matrix.Translation(grip + Vector((0, -0.125, 0.012))) @ Matrix.Diagonal((0.016, 0.024, 0.004, 1)))
    spoon = mesh_from_bmesh("Spoon", b, lambda co: {}, material("Steel", color=(0.75, 0.75, 0.77, 1), metallic=0.9, roughness=0.3))
    # Rod: forward and down at rest, so it points forward and up in the fishing pose.
    b = bmesh.new()
    d = Vector((0, -0.62, -0.78)).normalized()
    base = grip - d * 0.35
    pts = [base + d * (2.1 * t / 5) for t in range(6)]
    rads = [(lerp(0.012, 0.002, (t / 5) ** 0.7),) * 2 for t in range(6)]
    tube(b, pts, rads, (1, 0, 0), segs=8)
    bmesh.ops.create_uvsphere(b, u_segments=10, v_segments=6, radius=1.0,
                              matrix=Matrix.Translation(base + d * 0.3 + Vector((0, 0.02, -0.03))) @ Matrix.Diagonal((0.018, 0.025, 0.025, 1)))
    rod = mesh_from_bmesh("Rod", b, lambda co: {}, material("RodMat", color=(0.12, 0.1, 0.09, 1), roughness=0.4))
    # Caping (conical straw hat) on the head.
    top = L["head_top"]
    hx = L["bones"]["head"][0]
    b = bmesh.new()
    c = Vector((0, hx.y + 0.005, 0))
    pts = [c + Vector((0, 0, top + 0.1)), c + Vector((0, 0, top + 0.065)), c + Vector((0, 0, top)), c + Vector((0, 0, top - 0.045))]
    tube(b, pts, [(0.004, 0.004), (0.06, 0.06), (0.17, 0.17), (0.235, 0.235)], (0, -1, 0), segs=28, cap0=False, cap1=False)
    hat = mesh_from_bmesh("Hat", b, lambda co: {}, material("Straw", color=(0.74, 0.6, 0.37, 1), roughness=0.9,
                                                              double_sided=True))
    for obj, bone in ((spoon, "hand_r"), (rod, "hand_r"), (hat, "head")):
        mw = obj.matrix_world.copy()
        obj.parent = rig
        obj.parent_type = "BONE"
        obj.parent_bone = bone
        obj.matrix_world = mw
    return spoon, rod, hat


def rig_object(obj, rig):
    mw = obj.matrix_world.copy()
    obj.parent = rig
    obj.matrix_world = mw
    if not any(m.type == "ARMATURE" for m in obj.modifiers):
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = rig


# ============================================================================ preview
def preview(out_dir, hide=(), quick=False):
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.13, 0.15, 0.19, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.2
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam

    def shot(name, loc, target, lens, w=600, h=800):
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        cam.location = loc
        cam.data.lens = lens
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out_dir, name + ".png")
        bpy.ops.render.render(write_still=True)

    for n in ("Spoon", "Rod", "Hat", *hide):
        if n in bpy.data.objects:
            bpy.data.objects[n].hide_render = True
    ez = bpy.data.objects["Eyes"].location.z + sum(v.co.z for v in bpy.data.objects["Eyes"].data.vertices) / len(bpy.data.objects["Eyes"].data.vertices)
    for name, ang in (("front", 0), ("back", 180), ("left", 90)):
        a = math.radians(ang)
        shot("b_torso_" + name, (math.sin(a) * 2.4, -math.cos(a) * 2.4, 1.1), (0, 0, 1.08), 70, 600, 600)
    if quick:
        return
    c = (0, 0, 0.88)
    for name, ang in (("front", 0), ("34", 35), ("side", 90), ("back", 180)):
        a = math.radians(ang)
        shot("b_" + name, (math.sin(a) * 5.0, -math.cos(a) * 5.0, 0.95), c, 70)
    shot("b_face", (0.12, -0.75, ez + 0.02), (0, 0, ez - 0.04), 85, 600, 600)
    shot("b_face34", (0.45, -0.6, ez + 0.04), (0, 0, ez - 0.04), 85, 600, 600)
    body = bpy.data.objects.get("Body")
    if body and body.data.shape_keys:
        for k in ("smile", "laugh", "surprised", "tired"):
            for kb in body.data.shape_keys.key_blocks:
                kb.value = 0.0
            for o in bpy.data.objects:
                if o.type == "MESH" and o.data.shape_keys and k in o.data.shape_keys.key_blocks:
                    for kb in o.data.shape_keys.key_blocks:
                        kb.value = 1.0 if kb.name == k else 0.0
            shot("b_ex_" + k, (0.1, -0.6, ez), (0, 0, ez - 0.03), 85, 500, 500)
        for o in bpy.data.objects:
            if o.type == "MESH" and o.data.shape_keys:
                for kb in o.data.shape_keys.key_blocks:
                    kb.value = 0.0


# ============================================================================ export
def export(rig):
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True,
                              export_skins=True, export_morph=True, export_morph_normal=True,
                              export_apply=True, export_animations=False, export_yup=True,
                              export_image_format="AUTO", export_texcoords=True, export_normals=True,
                              export_vertex_color="NONE")
    log("exported", OUT_GLB)


# ============================================================================ main
def main():
    opts = args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm, rig = build_body()
    repose_rest(rig)
    build_expressions(bm)
    fit_proxy_expressions(bm, [bpy.data.objects[n] for n in ("Eyebrows", "Eyelashes", "Eyes", "Teeth", "Tongue", "Hair")])
    # The suit follows the re-posed body surface (bone deformation alone pinches the armpits).
    from bl_ext.blender_org.mpfb.services.clothesservice import ClothesService
    ClothesService.fit_clothes_to_human(bpy.data.objects["Clothes"], bm, set_parent=False)
    remove_helpers(bm)
    assign_materials(bm)
    L = landmarks(bm, rig)
    shirt, shirt_hem = build_shirt_from_suit()
    prnt = build_print(shirt)
    beard = build_facial_hair(bm, L)
    sarung = build_sarung(bm, L, shirt_hem + SARUNG_TOP_Z_ABOVE_HEM)
    sandals = build_sandals(bm)
    hide_covered_body(bm, L, shirt_hem)
    frame, lens = build_glasses(bm, L)
    for o in (prnt, beard, sarung, sandals, frame, lens):
        rig_object(o, rig)
    build_props(rig, L)
    log("objects", [(o.name, len(o.data.vertices)) for o in bpy.data.objects if o.type == "MESH"])
    if opts["preview"]:
        preview(opts["preview"], opts["hide"], opts["quick"])
    if not opts["no_export"]:
        bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, compress=True)
        export(rig)


if __name__ == "__main__":
    main()
