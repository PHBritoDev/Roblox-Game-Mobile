"""Build RPG-specific Sakura 3D assets in local Blender 5.3.

Run headless via:
  blender --background --python tools/blender/build_rpg_assets.py

Produces:
  1. assets/blender/SakuraRPGAssets.blend
  2. assets/blender/exports/SakuraRPGAssets.{fbx,glb}
  3. artifacts/blender-renders/rpg_assets_proof.png (EEVEE verification)
  4. src/shared/SakuraMeshes/RpgData.luau (quantized pos+normal+color+UV)
"""
import base64
import math
import struct
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector, noise

ROOT = Path(__file__).resolve().parents[2]
BLENDER_DIR = ROOT / "assets" / "blender"
EXPORT_DIR = BLENDER_DIR / "exports"
RENDER_DIR = ROOT / "artifacts" / "blender-renders"
LUAU_DIR = ROOT / "src" / "shared" / "SakuraMeshes"


def clamp01(v):
    return max(0.0, min(1.0, v))


def lerp(a, b, t):
    return a * (1.0 - t) + b * t


def cubic_bezier(p0, p1, p2, p3, t):
    u = 1.0 - t
    return p0 * (u ** 3) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t ** 3)


def make_mat(name, base_col, rough=0.65, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        vcol = nt.nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        if emission > 0:
            nt.links.new(vcol.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def finalize_bmesh(name, bm, mat):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def build_spawn_plaza(mat):
    """Concentric carved Japanese stone plaza with radial slabs and central rune ring."""
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")

    rings_r = [0.0, 6.0, 13.0, 21.0, 30.0, 39.0, 42.5]
    rings_z = [0.55, 0.52, 0.46, 0.40, 0.34, 0.28, -0.35]
    segs = 32

    c_rune = Vector((0.36, 0.66, 0.56))
    c_stone_lt = Vector((0.76, 0.77, 0.78))
    c_stone_dk = Vector((0.52, 0.54, 0.58))
    c_trim = Vector((0.40, 0.42, 0.48))

    center_v = bm.verts.new(Vector((0.0, 0.0, rings_z[0])))
    ring_verts = []
    for r_idx in range(1, len(rings_r)):
        r = rings_r[r_idx]
        z = rings_z[r_idx]
        row = []
        for s in range(segs):
            a = s * math.tau / segs
            jitter = 0.025 * math.sin(s * 5.0 + r_idx * 1.7)
            row.append(bm.verts.new(Vector((math.cos(a) * r, math.sin(a) * r, z + jitter))))
        ring_verts.append(row)

    # Center fan (emerald-moss stone rune medallion)
    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((center_v, ring_verts[0][s], ring_verts[0][sn]))
        f.smooth = True
        for k, loop in enumerate(f.loops):
            col = c_rune if (s % 2 == 0 or k == 0) else c_stone_lt
            loop[cl] = (col.x, col.y, col.z, 1.0)
            loop[uv].uv = (0.5, 0.5)

    # Concentric stone slab rings
    for r_idx in range(len(ring_verts) - 1):
        r0 = ring_verts[r_idx]
        r1 = ring_verts[r_idx + 1]
        is_rim = (r_idx == len(ring_verts) - 2)
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
            f.smooth = not is_rim
            checker = ((r_idx + s) % 2 == 0)
            if is_rim:
                col = c_trim
            elif r_idx == 1 and s % 4 == 0:
                col = lerp(c_stone_lt, c_rune, 0.55)
            else:
                col = c_stone_lt if checker else c_stone_dk
            for loop in f.loops:
                loop[cl] = (col.x, col.y, col.z, 1.0)
                loop[uv].uv = ((s / segs) % 1.0, (r_idx / len(ring_verts)) % 1.0)

    return finalize_bmesh("SpawnPlaza3D", bm, mat)


def build_miniboss_tail(mat):
    """Articulated twisting sakura root-tail with blossoms for Mini Boss No. 4."""
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")

    pts = (Vector((0, 0, 0)), Vector((0, -3.5, -0.4)), Vector((1.6, -7.8, 0.8)), Vector((-0.6, -12.2, 2.2)))
    rings, sides = 12, 7
    c_wood_dk = Vector((0.24, 0.12, 0.18))
    c_wood_glow = Vector((0.76, 0.24, 0.56))
    c_petal = Vector((1.0, 0.62, 0.86))

    ring_verts = []
    for i in range(rings):
        t = i / (rings - 1)
        pos = cubic_bezier(*pts, t)
        r = lerp(0.95, 0.18, t ** 0.8)
        row = []
        for s in range(sides):
            ang = s * math.tau / sides + t * 2.2
            flute = 1.0 + 0.16 * math.sin(s * 3 + t * 6.0)
            v = bm.verts.new(pos + Vector((math.cos(ang) * r * flute, 0.0, math.sin(ang) * r * flute)))
            row.append(v)
        ring_verts.append((row, t))

    for i in range(rings - 1):
        r0, t0 = ring_verts[i]
        r1, t1 = ring_verts[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.smooth = True
            for k, loop in enumerate(f.loops):
                tv = t0 if k < 2 else t1
                vein = clamp01(0.5 + 0.5 * math.sin(s * 3.0 + tv * 9.0))
                col = lerp(c_wood_dk, c_wood_glow, vein * 0.65)
                loop[cl] = (col.x, col.y, col.z, 1.0)
                loop[uv].uv = (s / sides, tv)

    # Blossom clusters along the tail
    for b_idx, t_b in enumerate((0.28, 0.52, 0.74, 0.92)):
        center = cubic_bezier(*pts, t_b) + Vector((0.35 * (1 if b_idx % 2 == 0 else -1), 0.0, 0.45))
        temp = bmesh.new()
        bmesh.ops.create_icosphere(temp, subdivisions=1, radius=0.68 - b_idx * 0.08)
        vmap = {}
        for v in temp.verts:
            vmap[v.index] = bm.verts.new(v.co + center)
        for tf in temp.faces:
            try:
                nf = bm.faces.new([vmap[v.index] for v in tf.verts])
                nf.smooth = True
                for loop in nf.loops:
                    loop[cl] = (c_petal.x, c_petal.y, c_petal.z, 1.0)
                    loop[uv].uv = (0.5, 0.5)
            except ValueError:
                pass
        temp.free()

    return finalize_bmesh("MiniBossTail", bm, mat)


def build_finalboss_wing(mat):
    """Single sculpted sakura branch + luminous petal-feather wing (right side; clone mirrored for left)."""
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")

    c_wood = Vector((0.28, 0.14, 0.20))
    c_inner = Vector((0.92, 0.28, 0.68))
    c_outer = Vector((1.0, 0.76, 0.92))
    c_tip = Vector((1.0, 0.94, 0.98))

    # Main upper branch bone of the wing (extending +X, arcing up in +Z)
    pts = (Vector((0, 0, 0)), Vector((3.2, -0.8, 3.8)), Vector((8.2, -1.6, 5.2)), Vector((12.4, -2.0, 7.6)))
    rings, sides = 10, 6
    ring_verts = []
    for i in range(rings):
        t = i / (rings - 1)
        pos = cubic_bezier(*pts, t)
        r = lerp(0.72, 0.16, t ** 0.75)
        row = []
        for s in range(sides):
            a = s * math.tau / sides
            row.append(bm.verts.new(pos + Vector((0.0, math.cos(a) * r, math.sin(a) * r))))
        ring_verts.append((row, t))
    for i in range(rings - 1):
        r0, t0 = ring_verts[i]
        r1, t1 = ring_verts[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.smooth = True
            for loop in f.loops:
                loop[cl] = (c_wood.x, c_wood.y, c_wood.z, 1.0)
                loop[uv].uv = (0.2, t0)

    # 11 layered sculpted sakura petal-feathers fanning out along the wing
    for idx in range(11):
        t = 0.12 + (idx / 10.0) * 0.86
        anchor = cubic_bezier(*pts, t)
        length = lerp(5.2, 8.6, math.sin(t * math.pi * 0.85))
        width = lerp(0.95, 1.35, 1.0 - abs(t - 0.55))
        fan_angle = lerp(-0.85, 0.22, t)
        dx = math.cos(fan_angle) * length * 0.55 + length * 0.45
        dz = math.sin(fan_angle) * length - (1.0 - t) * 2.4
        dy = -0.35 * math.sin(idx * 0.8)

        v0 = bm.verts.new(anchor)
        v1 = bm.verts.new(anchor + Vector((dx * 0.45, dy + 0.15, dz * 0.45 + width * 0.55)))
        v2 = bm.verts.new(anchor + Vector((dx, dy - 0.18, dz)))
        v3 = bm.verts.new(anchor + Vector((dx * 0.45, dy - 0.15, dz * 0.45 - width * 0.55)))
        f = bm.faces.new((v0, v1, v2, v3))
        f.smooth = True
        cols = (c_inner, c_outer, c_tip, c_outer)
        for k, loop in enumerate(f.loops):
            c = cols[k]
            loop[cl] = (c.x, c.y, c.z, 1.0)
            loop[uv].uv = (k * 0.25, t)

    return finalize_bmesh("FinalBossWing", bm, mat)


def build_slash_arc_vfx(mat):
    """Crisp crescent blade slash arc mesh for layered anime RPG combat VFX."""
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")

    segs = 18
    c_core = Vector((1.0, 0.96, 1.0))
    c_edge = Vector((1.0, 0.46, 0.80))

    inner_v, mid_v, outer_v = [], [], []
    for i in range(segs + 1):
        t = i / segs
        ang = lerp(-math.pi * 0.62, math.pi * 0.62, t)
        taper = math.sin(t * math.pi)
        r_out = 5.4
        r_mid = 5.4 - 1.15 * taper
        r_in = 5.4 - 2.35 * taper
        z_arch = 0.28 * taper
        ca, sa = math.cos(ang), math.sin(ang)
        outer_v.append(bm.verts.new(Vector((ca * r_out, sa * r_out, 0.0))))
        mid_v.append(bm.verts.new(Vector((ca * r_mid, sa * r_mid, z_arch))))
        inner_v.append(bm.verts.new(Vector((ca * r_in, sa * r_in, 0.0))))

    for i in range(segs):
        for r0, r1, col0, col1 in (
            (outer_v, mid_v, c_core, c_core),
            (mid_v, inner_v, c_core, c_edge),
        ):
            f = bm.faces.new((r0[i], r0[i + 1], r1[i + 1], r1[i]))
            f.smooth = True
            for k, loop in enumerate(f.loops):
                c = col0 if k < 2 else col1
                loop[cl] = (c.x, c.y, c.z, 1.0)
                loop[uv].uv = (i / segs, 0.0 if k < 2 else 1.0)

    return finalize_bmesh("SlashArc3D", bm, mat)


def build_shockwave_ring_vfx(mat):
    """Layered ground shockwave energy ring mesh for impact/jump/boss slam VFX."""
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")

    segs = 24
    c_core = Vector((1.0, 0.94, 0.98))
    c_rim = Vector((1.0, 0.45, 0.82))

    in_v, top_v, out_v = [], [], []
    for i in range(segs):
        a = i * math.tau / segs
        ca, sa = math.cos(a), math.sin(a)
        wave = 1.0 + 0.08 * math.sin(i * 4.0)
        in_v.append(bm.verts.new(Vector((ca * 2.4 * wave, sa * 2.4 * wave, 0.0))))
        top_v.append(bm.verts.new(Vector((ca * 3.8 * wave, sa * 3.8 * wave, 0.85))))
        out_v.append(bm.verts.new(Vector((ca * 5.2 * wave, sa * 5.2 * wave, 0.12))))

    for i in range(segs):
        inext = (i + 1) % segs
        for r0, r1, c0, c1 in ((in_v, top_v, c_rim, c_core), (top_v, out_v, c_core, c_rim)):
            f = bm.faces.new((r0[i], r0[inext], r1[inext], r1[i]))
            f.smooth = True
            for k, loop in enumerate(f.loops):
                c = c0 if k < 2 else c1
                loop[cl] = (c.x, c.y, c.z, 1.0)
                loop[uv].uv = (i / segs, 0.0 if k < 2 else 1.0)

    return finalize_bmesh("ShockwaveRing3D", bm, mat)


def encode_mesh_to_b64(obj):
    mesh = obj.data
    color_attr = mesh.color_attributes.get("Col") or mesh.color_attributes[0]
    uv_layer = mesh.uv_layers.active.data if mesh.uv_layers.active else None

    rbx_verts = []
    min_v = [1e9, 1e9, 1e9]
    max_v = [-1e9, -1e9, -1e9]

    for v in mesh.vertices:
        rx, ry, rz = v.co.x, v.co.z, -v.co.y
        rbx_verts.append((rx, ry, rz, v.normal.x, v.normal.z, -v.normal.y))
        for axis, val in enumerate((rx, ry, rz)):
            min_v[axis] = min(min_v[axis], val)
            max_v[axis] = max(max_v[axis], val)

    center = [(min_v[a] + max_v[a]) * 0.5 for a in range(3)]
    span = [max(1e-4, max_v[a] - min_v[a]) for a in range(3)]

    v_col_sum = [[0.0, 0.0, 0.0, 0] for _ in range(len(mesh.vertices))]
    v_uv_sum = [[0.0, 0.0, 0] for _ in range(len(mesh.vertices))]
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            c = color_attr.data[li].color
            v_col_sum[vi][0] += c[0]
            v_col_sum[vi][1] += c[1]
            v_col_sum[vi][2] += c[2]
            v_col_sum[vi][3] += 1
            if uv_layer is not None:
                uv = uv_layer[li].uv
                v_uv_sum[vi][0] += uv.x % 1.0
                v_uv_sum[vi][1] += uv.y % 1.0
                v_uv_sum[vi][2] += 1

    tris = []
    for poly in mesh.polygons:
        vi = poly.vertices
        if len(vi) == 3:
            tris.append((vi[0], vi[1], vi[2]))
        elif len(vi) == 4:
            tris.append((vi[0], vi[1], vi[2]))
            tris.append((vi[0], vi[2], vi[3]))

    buf = bytearray()
    buf.extend(struct.pack("<HH6f", len(rbx_verts), len(tris), center[0], center[1], center[2], span[0], span[1], span[2]))
    for idx, (rx, ry, rz, nx, ny, nz) in enumerate(rbx_verts):
        qx = int(round(clamp01((rx - min_v[0]) / span[0]) * 65535.0))
        qy = int(round(clamp01((ry - min_v[1]) / span[1]) * 65535.0))
        qz = int(round(clamp01((rz - min_v[2]) / span[2]) * 65535.0))
        qnx = max(-127, min(127, int(round(nx * 127.0))))
        qny = max(-127, min(127, int(round(ny * 127.0))))
        qnz = max(-127, min(127, int(round(nz * 127.0))))
        cnt = max(1, v_col_sum[idx][3])
        cr = int(round(clamp01(v_col_sum[idx][0] / cnt) * 255.0))
        cg = int(round(clamp01(v_col_sum[idx][1] / cnt) * 255.0))
        cb = int(round(clamp01(v_col_sum[idx][2] / cnt) * 255.0))
        ucnt = max(1, v_uv_sum[idx][2])
        qu = int(round(clamp01(v_uv_sum[idx][0] / ucnt) * 255.0))
        qv = int(round(clamp01(v_uv_sum[idx][1] / ucnt) * 255.0))
        buf.extend(struct.pack("<HHHbbbBBBBB", qx, qy, qz, qnx, qny, qnz, cr, cg, cb, qu, qv))
    for a, b, c in tris:
        buf.extend(struct.pack("<HHH", a, b, c))

    return {
        "name": obj.name,
        "verts": len(rbx_verts),
        "tris": len(tris),
        "center": center,
        "span": span,
        "b64": base64.b64encode(bytes(buf)).decode("ascii"),
    }


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    BLENDER_DIR.mkdir(parents=True, exist_ok=True)
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    LUAU_DIR.mkdir(parents=True, exist_ok=True)

    m_plaza = make_mat("PlazaStoneMat", (0.7, 0.7, 0.72), rough=0.82)
    m_org = make_mat("SakuraOrganicMat", (0.8, 0.4, 0.6), rough=0.58)
    m_vfx = make_mat("SakuraVFXMat", (1.0, 0.7, 0.9), rough=0.25, emission=1.8)

    plaza = build_spawn_plaza(m_plaza)
    tail = build_miniboss_tail(m_org)
    wing = build_finalboss_wing(m_org)
    slash = build_slash_arc_vfx(m_vfx)
    ring = build_shockwave_ring_vfx(m_vfx)
    objs = [plaza, tail, wing, slash, ring]

    entries = [encode_mesh_to_b64(o) for o in objs]

    # Export FBX & GLB at origin
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(EXPORT_DIR / "SakuraRPGAssets.glb"), export_format="GLB", use_selection=True)
    bpy.ops.export_scene.fbx(filepath=str(EXPORT_DIR / "SakuraRPGAssets.fbx"), use_selection=True, axis_forward="-Z", axis_up="Y")

    # Write RpgData.luau
    lines = [
        "-- Auto-generated by tools/blender/build_rpg_assets.py (Blender 5.3).",
        "return {",
    ]
    for e in entries:
        lines.append(f'  ["{e["name"]}"] = {{')
        lines.append(f'    verts = {e["verts"]},')
        lines.append(f'    tris = {e["tris"]},')
        lines.append(f'    center = Vector3.new({e["center"][0]:.4f}, {e["center"][1]:.4f}, {e["center"][2]:.4f}),')
        lines.append(f'    size = Vector3.new({e["span"][0]:.4f}, {e["span"][1]:.4f}, {e["span"][2]:.4f}),')
        lines.append('    data = [[')
        lines.append(e["b64"])
        lines.append('    ]],')
        lines.append("  },")
    lines.append("}")
    out_luau = LUAU_DIR / "RpgData.luau"
    out_luau.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"WROTE RpgData.luau ({len(out_luau.read_text())} bytes)")

    # Layout for showcase & save .blend + EEVEE proof
    plaza.location = Vector((0, 0, 0))
    tail.location = Vector((-16, -24, 3))
    wing.location = Vector((6, -24, 3))
    slash.location = Vector((-4, -36, 4))
    ring.location = Vector((12, -36, 2))

    world = bpy.data.worlds.new("RpgWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.34, 0.30, 0.56, 1.0)
        bg.inputs["Strength"].default_value = 1.1

    sun = bpy.data.lights.new("Sun", type="SUN")
    sun.energy = 3.0
    sun_o = bpy.data.objects.new("Sun", sun)
    sun_o.rotation_euler = Euler((math.radians(48), 0, math.radians(-30)), "XYZ")
    bpy.context.collection.objects.link(sun_o)

    cam_d = bpy.data.cameras.new("Cam")
    cam_o = bpy.data.objects.new("Cam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    bpy.context.scene.camera = cam_o
    cam_o.location = Vector((0, -82, 42))
    cam_o.rotation_euler = (Vector((0, -8, 2)) - cam_o.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.wm.save_as_mainfile(filepath=str(BLENDER_DIR / "SakuraRPGAssets.blend"))
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 800
    scene.render.resolution_y = 450
    scene.render.filepath = str(RENDER_DIR / "rpg_assets_proof.png")
    bpy.ops.render.render(write_still=True)
    print("DONE RPG BLENDER ASSETS")


if __name__ == "__main__":
    main()
