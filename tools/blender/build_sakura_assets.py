"""Build full PBR 3D Sakura Forest assets in local Blender 5.3.

Run headless via:
  blender --background --python tools/blender/build_sakura_assets.py

Produces:
  1. Seamless PBR textures (albedo, normal, roughness PNGs) in assets/blender/textures/
  2. Packed Blender project in assets/blender/SakuraForestV35.blend
  3. EEVEE verification renders in artifacts/blender-renders/
  4. Optimized .fbx and .glb exports in assets/blender/exports/
  5. Compact quantized Luau EditableMesh modules (pos + normal + color + UV) in src/shared/SakuraMeshes/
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
TEX_DIR = BLENDER_DIR / "textures"
EXPORT_DIR = BLENDER_DIR / "exports"
RENDER_DIR = ROOT / "artifacts" / "blender-renders"
LUAU_DIR = ROOT / "src" / "shared" / "SakuraMeshes"


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def clamp01(v):
    return max(0.0, min(1.0, v))


def lerp(a, b, t):
    return a * (1.0 - t) + b * t


def cubic_bezier(p0, p1, p2, p3, t):
    u = 1.0 - t
    return (
        p0 * (u * u * u)
        + p1 * (3.0 * u * u * t)
        + p2 * (3.0 * u * t * t)
        + p3 * (t * t * t)
    )


# ---------------------------------------------------------------------------
# Procedural Seamless PBR Texture Generators (saved as PNG & packed in .blend)
# ---------------------------------------------------------------------------

def _tile_noise(u, v, freq, z_off):
    """Periodic 2D noise via torus mapping in 3D noise space (100% seamless)."""
    a = u * math.tau
    b = v * math.tau
    r1, r2 = 1.6, 0.7
    nx = (r1 + r2 * math.cos(b)) * math.cos(a) * freq * 0.25
    ny = (r1 + r2 * math.cos(b)) * math.sin(a) * freq * 0.25
    nz = r2 * math.sin(b) * freq * 0.25 + z_off
    return noise.noise(Vector((nx, ny, nz)))


def _write_png(name, size, rgba_list):
    img = bpy.data.images.new(name, width=size, height=size, alpha=True)
    img.pixels.foreach_set(rgba_list)
    out_path = TEX_DIR / name
    img.filepath_raw = str(out_path)
    img.file_format = "PNG"
    img.save()
    return img


def _height_to_normal_png(name, size, heights, strength=2.2):
    rgba = [0.0] * (size * size * 4)
    for y in range(size):
        ym = (y - 1) % size
        yp = (y + 1) % size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (heights[y * size + xp] - heights[y * size + xm]) * strength
            dy = (heights[yp * size + x] - heights[ym * size + x]) * strength
            n = Vector((-dx, -dy, 1.0)).normalized()
            idx = (y * size + x) * 4
            rgba[idx] = n.x * 0.5 + 0.5
            rgba[idx + 1] = n.y * 0.5 + 0.5
            rgba[idx + 2] = n.z * 0.5 + 0.5
            rgba[idx + 3] = 1.0
    img = _write_png(name, size, rgba)
    img.colorspace_settings.name = "Non-Color"
    return img


def _scalar_to_gray_png(name, size, values):
    rgba = [0.0] * (size * size * 4)
    for i, val in enumerate(values):
        c = clamp01(val)
        idx = i * 4
        rgba[idx] = c
        rgba[idx + 1] = c
        rgba[idx + 2] = c
        rgba[idx + 3] = 1.0
    img = _write_png(name, size, rgba)
    img.colorspace_settings.name = "Non-Color"
    return img


def generate_pbr_textures(size=256):
    """Create seamless PBR Albedo, Normal, and Roughness PNG textures."""
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    textures = {}

    # 1. Sakura Cherry Bark (vertical ridges + horizontal cherry lenticels)
    bark_alb = [0.0] * (size * size * 4)
    bark_h = [0.0] * (size * size)
    bark_r = [0.0] * (size * size)
    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            ridge = _tile_noise(u, v * 0.25, 9.0, 1.1)
            grain = _tile_noise(u * 2.0, v * 0.5, 22.0, 4.7) * 0.35
            lenticel = math.exp(-((math.sin(v * math.tau * 7.0 + ridge * 2.5)) ** 2) * 18.0) * max(0.0, _tile_noise(u, v, 14.0, 8.2))
            h = clamp01(0.5 + ridge * 0.38 + grain * 0.25 + lenticel * 0.22)
            idx = y * size + x
            bark_h[idx] = h
            bark_r[idx] = clamp01(0.84 - h * 0.16)
            base_r = lerp(0.18, 0.36, h) + lenticel * 0.12
            base_g = lerp(0.12, 0.24, h) + lenticel * 0.08
            base_b = lerp(0.22, 0.38, h) + lenticel * 0.10
            p = idx * 4
            bark_alb[p] = clamp01(base_r)
            bark_alb[p + 1] = clamp01(base_g)
            bark_alb[p + 2] = clamp01(base_b)
            bark_alb[p + 3] = 1.0
    textures["bark_albedo"] = _write_png("sakura_bark_albedo.png", size, bark_alb)
    textures["bark_normal"] = _height_to_normal_png("sakura_bark_normal.png", size, bark_h, strength=2.6)
    textures["bark_rough"] = _scalar_to_gray_png("sakura_bark_roughness.png", size, bark_r)

    # 2. Sakura Blossom Cluster (painterly petal cluster albedo + soft normal + matte roughness)
    blos_alb = [0.0] * (size * size * 4)
    blos_h = [0.0] * (size * size)
    blos_r = [0.0] * (size * size)
    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            cluster = _tile_noise(u, v, 10.0, 2.5)
            petal = _tile_noise(u, v, 24.0, 6.9)
            micro = _tile_noise(u, v, 44.0, 11.2)
            h = clamp01(0.54 + cluster * 0.28 + petal * 0.22 + micro * 0.10)
            idx = y * size + x
            blos_h[idx] = h
            blos_r[idx] = clamp01(0.68 - h * 0.14)
            p = idx * 4
            blos_alb[p] = clamp01(lerp(0.84, 1.00, h))
            blos_alb[p + 1] = clamp01(lerp(0.46, 0.88, h))
            blos_alb[p + 2] = clamp01(lerp(0.76, 0.96, h))
            blos_alb[p + 3] = 1.0
    textures["blossom_albedo"] = _write_png("sakura_blossom_albedo.png", size, blos_alb)
    textures["blossom_normal"] = _height_to_normal_png("sakura_blossom_normal.png", size, blos_h, strength=1.8)
    textures["blossom_rough"] = _scalar_to_gray_png("sakura_blossom_roughness.png", size, blos_r)

    # 3. Mossy Slate Rock
    rock_alb = [0.0] * (size * size * 4)
    rock_h = [0.0] * (size * size)
    rock_r = [0.0] * (size * size)
    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            macro = _tile_noise(u, v, 7.0, 3.3)
            cracks = abs(_tile_noise(u, v, 16.0, 9.4))
            moss = clamp01((macro + 0.12) * 1.4)
            h = clamp01(0.5 + macro * 0.35 - (1.0 - cracks) * 0.18)
            idx = y * size + x
            rock_h[idx] = h
            rock_r[idx] = clamp01(lerp(0.65, 0.88, moss))
            sr = lerp(0.32, 0.48, h)
            sg = lerp(0.34, 0.50, h)
            sb = lerp(0.42, 0.58, h)
            mr, mg, mb = 0.24, 0.52, 0.44
            p = idx * 4
            rock_alb[p] = clamp01(lerp(sr, mr, moss * 0.55))
            rock_alb[p + 1] = clamp01(lerp(sg, mg, moss * 0.55))
            rock_alb[p + 2] = clamp01(lerp(sb, mb, moss * 0.55))
            rock_alb[p + 3] = 1.0
    textures["rock_albedo"] = _write_png("mossy_rock_albedo.png", size, rock_alb)
    textures["rock_normal"] = _height_to_normal_png("mossy_rock_normal.png", size, rock_h, strength=2.4)
    textures["rock_rough"] = _scalar_to_gray_png("mossy_rock_roughness.png", size, rock_r)

    # 4. Woodland Fern & Glow Bloom Albedos
    fern_alb = [0.0] * (size * size * 4)
    glow_alb = [0.0] * (size * size * 4)
    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            vein = 0.5 + 0.5 * math.sin(v * math.tau * 10.0 + abs(u - 0.5) * 14.0)
            n = _tile_noise(u, v, 12.0, 5.5) * 0.25
            t = clamp01(0.5 + vein * 0.3 + n)
            idx = (y * size + x) * 4
            fern_alb[idx] = clamp01(lerp(0.16, 0.36, t))
            fern_alb[idx + 1] = clamp01(lerp(0.42, 0.72, t))
            fern_alb[idx + 2] = clamp01(lerp(0.36, 0.54, t))
            fern_alb[idx + 3] = 1.0

            g = clamp01(0.6 + n * 0.6 + (1.0 - abs(v - 0.5) * 1.4) * 0.3)
            glow_alb[idx] = clamp01(lerp(0.18, 0.62, g))
            glow_alb[idx + 1] = clamp01(lerp(0.84, 1.00, g))
            glow_alb[idx + 2] = clamp01(lerp(0.86, 0.98, g))
            glow_alb[idx + 3] = 1.0
    textures["fern_albedo"] = _write_png("woodland_fern_albedo.png", size, fern_alb)
    textures["glow_albedo"] = _write_png("glow_bloom_albedo.png", size, glow_alb)

    return textures


def create_pbr_material(name, albedo_img, normal_img=None, rough_img=None, emission_strength=0.0, use_vcol=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (520, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_alb = nodes.new("ShaderNodeTexImage")
    tex_alb.image = albedo_img
    tex_alb.location = (-340, 220)

    if use_vcol:
        vcol = nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        vcol.location = (-340, -20)
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 0.75
        mix.location = (-60, 140)
        links.new(tex_alb.outputs["Color"], mix.inputs["A"])
        links.new(vcol.outputs["Color"], mix.inputs["B"])
        links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    if rough_img is not None:
        tex_r = nodes.new("ShaderNodeTexImage")
        tex_r.image = rough_img
        tex_r.location = (-340, -240)
        links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = 0.65

    if normal_img is not None:
        tex_n = nodes.new("ShaderNodeTexImage")
        tex_n.image = normal_img
        tex_n.location = (-340, -480)
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.85
        nmap.location = (-60, -340)
        links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_strength > 0.0:
        links.new(tex_alb.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


# ---------------------------------------------------------------------------
# Sculpted 3D Geometry Builders (with UVs + Smooth Normals + Baked AO Colors)
# ---------------------------------------------------------------------------

def add_organic_branch(
    bm,
    color_layer,
    uv_layer,
    points,
    radii,
    rings=9,
    sides=7,
    flute_amp=0.14,
    flute_freq=3,
    twist_rate=0.6,
    seed=1.0,
    bark_dark=(0.24, 0.16, 0.28),
    bark_mid=(0.44, 0.34, 0.48),
    moss_tint=(0.24, 0.50, 0.42),
):
    p0, p1, p2, p3 = [Vector(p) for p in points]
    r_start, r_end = radii
    ring_verts = []

    prev_tangent = None
    normal = Vector((1.0, 0.0, 0.0))

    for i in range(rings):
        t = i / (rings - 1)
        pos = cubic_bezier(p0, p1, p2, p3, t)
        eps = 0.02
        pos_next = cubic_bezier(p0, p1, p2, p3, min(1.0, t + eps))
        pos_prev = cubic_bezier(p0, p1, p2, p3, max(0.0, t - eps))
        tangent = pos_next - pos_prev
        if tangent.length < 1e-5:
            tangent = Vector((0.0, 0.0, 1.0))
        tangent.normalize()

        if prev_tangent is None:
            ref = Vector((0.0, 1.0, 0.0)) if abs(tangent.y) < 0.9 else Vector((1.0, 0.0, 0.0))
            normal = tangent.cross(ref).normalized()
        else:
            rot = prev_tangent.rotation_difference(tangent)
            normal = (rot @ normal).normalized()
        prev_tangent = tangent
        binormal = tangent.cross(normal).normalized()

        base_r = r_start * ((1.0 - t) ** 0.72) + r_end * (t ** 0.72)
        if i == rings - 1:
            base_r = max(0.08, r_end * 0.78)

        verts_this_ring = []
        for s in range(sides):
            theta = (s / sides) * math.tau + t * twist_rate
            dir_vec = normal * math.cos(theta) + binormal * math.sin(theta)
            n_val = noise.noise(pos * 0.18 + Vector((seed, seed * 0.7, 0.0)))
            flute = 1.0 + flute_amp * math.sin(s * flute_freq + t * 4.5 + seed) + 0.10 * n_val
            v_pos = pos + dir_vec * (base_r * flute)
            v = bm.verts.new(v_pos)
            verts_this_ring.append((v, s / sides, t * 2.5))
        ring_verts.append(verts_this_ring)

    for i in range(rings - 1):
        r0 = ring_verts[i]
        r1 = ring_verts[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            v00, u0, v0 = r0[s]
            v01, u1, _ = r0[sn]
            v11, _, v1 = r1[sn]
            v10, _, _ = r1[s]
            if sn == 0:
                u1 = 1.0
            try:
                f = bm.faces.new((v00, v01, v11, v10))
                f.smooth = True
                uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                for k, loop in enumerate(f.loops):
                    lv = loop.vert
                    vz = lv.co.z
                    ln = noise.noise(lv.co * 0.22 + Vector((seed, 2.3, 4.1)))
                    t_tone = clamp01(0.5 + ln * 0.75)
                    col = lerp(Vector(bark_dark), Vector(bark_mid), t_tone)
                    if vz < 2.6:
                        moss_w = clamp01((2.6 - vz) / 2.8) * clamp01(0.45 + ln)
                        col = lerp(col, Vector(moss_tint), moss_w * 0.55)
                    loop[color_layer] = (col.x, col.y, col.z, 1.0)
                    loop[uv_layer].uv = uvs[k]
            except ValueError:
                pass

    tip_center = cubic_bezier(p0, p1, p2, p3, 1.0) + prev_tangent * max(0.1, r_end * 0.5)
    v_tip = bm.verts.new(tip_center)
    last_ring = ring_verts[-1]
    for s in range(sides):
        sn = (s + 1) % sides
        try:
            f = bm.faces.new((last_ring[s][0], last_ring[sn][0], v_tip))
            f.smooth = True
            for loop in f.loops:
                loop[color_layer] = (*bark_mid, 1.0)
                loop[uv_layer].uv = (0.5, 1.0)
        except ValueError:
            pass


def add_blossom_cluster(
    bm,
    color_layer,
    uv_layer,
    center,
    radii,
    subdivisions=2,
    noise_scale=0.14,
    noise_amp=0.38,
    seed=1.0,
    tilt_euler=(0.0, 0.0, 0.0),
    c_deep=(0.56, 0.18, 0.56),
    c_mid=(0.90, 0.38, 0.72),
    c_bright=(1.0, 0.74, 0.88),
    c_pale=(1.0, 0.91, 0.97),
):
    temp = bmesh.new()
    bmesh.ops.create_icosphere(temp, subdivisions=subdivisions, radius=1.0)

    rot_mat = Euler(tilt_euler, "XYZ").to_matrix().to_4x4()
    c_vec = Vector(center)
    rx, ry, rz = radii

    for v in temp.verts:
        p = v.co.copy()
        turb = noise.turbulence_vector(p * 1.65 + Vector((seed, seed * 1.3, seed * 0.7)), 3, False)
        p += turb * noise_amp
        if p.z < 0.0:
            p.z *= 0.62
        p.x *= rx
        p.y *= ry
        p.z *= rz
        v.co = (rot_mat @ p) + c_vec

    temp.normal_update()
    vert_map = {v: bm.verts.new(v.co) for v in temp.verts}

    for f in temp.faces:
        try:
            nf = bm.faces.new([vert_map[v] for v in f.verts])
            nf.smooth = True
            for loop in nf.loops:
                lv = loop.vert
                rel = lv.co - c_vec
                rel_norm = Vector((rel.x / max(rx, 0.1), rel.y / max(ry, 0.1), rel.z / max(rz, 0.1)))
                nz = clamp01((rel_norm.z + 0.85) / 1.75)
                n_jit = noise.noise(lv.co * noise_scale + Vector((seed, 1.7, 3.1))) * 0.16
                shade = clamp01(nz + n_jit)
                if shade < 0.36:
                    col = lerp(Vector(c_deep), Vector(c_mid), shade / 0.36)
                elif shade < 0.74:
                    col = lerp(Vector(c_mid), Vector(c_bright), (shade - 0.36) / 0.38)
                else:
                    col = lerp(Vector(c_bright), Vector(c_pale), (shade - 0.74) / 0.26)
                loop[color_layer] = (col.x, col.y, col.z, 1.0)
                u = (lv.co.x * 0.14 + lv.co.z * 0.08) % 1.0
                v_uv = (lv.co.y * 0.14 + lv.co.z * 0.10) % 1.0
                loop[uv_layer].uv = (u, v_uv)
        except ValueError:
            pass
    temp.free()


def add_weeping_tendril(
    bm,
    color_layer,
    uv_layer,
    top_pos,
    length=6.0,
    width=1.4,
    seed=1.0,
    c_deep=(0.60, 0.20, 0.60),
    c_mid=(0.94, 0.46, 0.78),
    c_pale=(1.0, 0.86, 0.95),
):
    """Create a soft organic cascading chain of drooping Sakura blossom clusters (no sharp cones)."""
    top = Vector(top_pos)
    steps = 3
    yaw = (seed * 2.39996) % math.tau
    ca, sa = math.cos(yaw), math.sin(yaw)
    for i in range(steps):
        t = (i + 0.35) / steps
        sway = math.sin(t * 2.2 + seed) * 0.55
        pos = Vector((top.x + ca * sway, top.y + sa * sway, top.z - t * length * 0.78))
        r = width * (1.15 - t * 0.42)
        add_blossom_cluster(
            bm, color_layer, uv_layer,
            pos, (r * 1.1, r * 1.05, r * 1.25),
            subdivisions=1, noise_amp=0.34, seed=seed + i * 3.7,
            tilt_euler=(0.15, -0.1, yaw + i * 0.8),
            c_deep=c_deep, c_mid=c_mid, c_bright=c_pale, c_pale=c_pale,
        )


def finalize_bmesh(name, bm, mat):
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# 5 Sakura Tree Archetypes + 6 Props
# ---------------------------------------------------------------------------

def build_hero_sakura(mats):
    bm_t = bmesh.new()
    cl_t = bm_t.loops.layers.color.new("Col")
    uv_t = bm_t.loops.layers.uv.new("UVMap")

    bm_c = bmesh.new()
    cl_c = bm_c.loops.layers.color.new("Col")
    uv_c = bm_c.loops.layers.uv.new("UVMap")

    add_organic_branch(
        bm_t, cl_t, uv_t,
        ((0, 0, -0.8), (1.3, -0.7, 11.0), (-1.5, 0.9, 22.0), (0.4, 0.2, 34.0)),
        (5.5, 2.7), rings=11, sides=10, flute_amp=0.22, flute_freq=5, twist_rate=1.4, seed=1.1
    )
    for r_idx in range(6):
        ang = r_idx * math.tau / 6 + 0.22
        ca, sa = math.cos(ang), math.sin(ang)
        add_organic_branch(
            bm_t, cl_t, uv_t,
            ((ca * 2.2, sa * 2.2, 9.2), (ca * 6.8, sa * 6.8, 5.4), (ca * 12.6, sa * 12.6, 1.8), (ca * 17.5, sa * 17.5, -0.7)),
            (2.05, 0.55), rings=7, sides=6, flute_amp=0.16, flute_freq=3, twist_rate=0.5, seed=2.0 + r_idx
        )

    for b_idx in range(7):
        a = b_idx * math.tau / 7 + 0.16
        ca, sa = math.cos(a), math.sin(a)
        side_a = a + 0.48
        cs, ss = math.cos(side_a), math.sin(side_a)
        alt = (b_idx % 3) * 2.2

        p0 = (ca * 1.4, sa * 1.4, 25.0 + alt * 0.6)
        p1 = (ca * 13.5 + cs * 2.2, sa * 13.5 + ss * 2.2, 33.0 + alt)
        p2 = (ca * 24.0, sa * 24.0, 41.0 + alt)
        p3 = (ca * 27.5, sa * 27.5, 53.5 + alt * 0.8)
        add_organic_branch(
            bm_t, cl_t, uv_t, (p0, p1, p2, p3),
            (2.15, 0.65), rings=9, sides=7, flute_amp=0.14, flute_freq=3, twist_rate=0.9, seed=10.0 + b_idx
        )
        for sub in (-1, 1):
            sub_ang = a + sub * 0.56
            sc, ssin = math.cos(sub_ang), math.sin(sub_ang)
            sp0 = lerp(Vector(p1), Vector(p2), 0.55)
            sp1 = sp0 + Vector((sc * 7.5, ssin * 7.5, 4.5))
            sp2 = sp0 + Vector((sc * 13.0, ssin * 13.0, 8.8))
            sp3 = sp0 + Vector((sc * 15.5, ssin * 15.5, 13.5))
            add_organic_branch(
                bm_t, cl_t, uv_t, (sp0, sp1, sp2, sp3),
                (0.98, 0.32), rings=6, sides=5, flute_amp=0.10, flute_freq=2, twist_rate=0.4, seed=20.0 + b_idx * 2 + sub
            )
            add_blossom_cluster(
                bm_c, cl_c, uv_c, sp3 + Vector((0, 0, 1.8)),
                (9.2, 8.6, 4.8), subdivisions=2, noise_amp=0.38, seed=30.0 + b_idx * 3 + sub,
                tilt_euler=(0.12 * sub, -0.1, sub_ang)
            )
            add_weeping_tendril(
                bm_c, cl_c, uv_c, sp3 - Vector((0, 0, 1.5)), length=7.8, width=1.65, seed=40.0 + b_idx * 3 + sub
            )

        tip = Vector(p3)
        add_blossom_cluster(
            bm_c, cl_c, uv_c, tip + Vector((0, 0, 2.2)),
            (11.5, 10.5, 5.6), subdivisions=2, noise_amp=0.38, seed=50.0 + b_idx,
            tilt_euler=(0.08, 0.08, a)
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, tip + Vector((ca * 3.5, sa * 3.5, 5.0)),
            (8.2, 7.6, 4.2), subdivisions=2, noise_amp=0.34, seed=60.0 + b_idx,
            tilt_euler=(-0.08, 0.05, a + 0.7)
        )
        add_weeping_tendril(
            bm_c, cl_c, uv_c, tip - Vector((ca * 1.2, sa * 1.2, 1.2)), length=9.5, width=1.9, seed=70.0 + b_idx
        )

    add_blossom_cluster(
        bm_c, cl_c, uv_c, (0.0, 0.0, 56.5), (15.5, 14.5, 6.8), subdivisions=2, noise_amp=0.36, seed=88.0,
        c_deep=(0.64, 0.22, 0.62), c_mid=(0.95, 0.50, 0.82), c_bright=(1.0, 0.80, 0.93), c_pale=(1.0, 0.94, 0.98)
    )
    add_blossom_cluster(
        bm_c, cl_c, uv_c, (1.5, -1.0, 61.5), (10.5, 10.0, 5.0), subdivisions=2, noise_amp=0.32, seed=91.0,
        c_deep=(0.72, 0.30, 0.70), c_mid=(0.98, 0.64, 0.88), c_bright=(1.0, 0.86, 0.96), c_pale=(1.0, 0.97, 0.99)
    )

    return [finalize_bmesh("HeroTrunk", bm_t, mats["bark"]), finalize_bmesh("HeroCanopy", bm_c, mats["blossom"])]


def build_arching_sakura(mats):
    bm_t = bmesh.new()
    cl_t = bm_t.loops.layers.color.new("Col")
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new()
    cl_c = bm_c.loops.layers.color.new("Col")
    uv_c = bm_c.loops.layers.uv.new("UVMap")

    add_organic_branch(
        bm_t, cl_t, uv_t,
        ((0, 0, -0.6), (1.4, -0.4, 7.5), (4.6, 0.5, 14.8), (8.2, 0.2, 20.5)),
        (1.45, 0.55), rings=9, sides=7, flute_amp=0.16, flute_freq=4, twist_rate=0.9, seed=3.1
    )
    for r_idx in range(3):
        ang = r_idx * math.tau / 3 + 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        add_organic_branch(
            bm_t, cl_t, uv_t,
            ((ca * 0.8, sa * 0.8, 3.2), (ca * 2.0, sa * 2.0, 1.5), (ca * 3.2, sa * 3.2, 0.3), (ca * 4.2, sa * 4.2, -0.6)),
            (0.55, 0.18), rings=5, sides=5, flute_amp=0.10, flute_freq=2, twist_rate=0.3, seed=4.0 + r_idx
        )

    boughs = [
        ((4.2, 0.3, 13.8), (8.8, -3.5, 17.6), (13.4, -5.8, 19.6), (16.5, -6.2, 22.0), (6.6, 6.0, 3.2)),
        ((4.8, 0.4, 14.8), (10.5, 3.8, 18.8), (15.2, 6.2, 20.4), (18.0, 6.5, 22.8), (7.0, 6.4, 3.4)),
        ((3.4, 0.0, 12.6), (1.0, 4.6, 17.2), (-2.2, 7.8, 19.8), (-4.0, 9.2, 22.2), (6.0, 5.6, 3.0)),
    ]
    for idx, (p0, p1, p2, p3, c_rad) in enumerate(boughs):
        add_organic_branch(
            bm_t, cl_t, uv_t, (p0, p1, p2, p3),
            (0.68, 0.24), rings=7, sides=5, flute_amp=0.10, flute_freq=2, twist_rate=0.5, seed=12.0 + idx
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, Vector(p3) + Vector((0, 0, 1.1)), c_rad,
            subdivisions=2, noise_amp=0.36, seed=22.0 + idx, tilt_euler=(0.08, -0.06, idx * 1.1)
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, Vector(p2) + Vector((0, 0, 1.8)), (c_rad[0] * 0.72, c_rad[1] * 0.72, c_rad[2] * 0.8),
            subdivisions=2, noise_amp=0.34, seed=26.0 + idx, tilt_euler=(-0.06, 0.08, idx * 1.4)
        )
        add_weeping_tendril(
            bm_c, cl_c, uv_c, Vector(p3) - Vector((0, 0, 0.6)), length=4.8, width=1.05, seed=32.0 + idx
        )

    add_blossom_cluster(
        bm_c, cl_c, uv_c, (9.2, 0.2, 22.8), (8.0, 7.4, 3.9), subdivisions=2, noise_amp=0.35, seed=44.0
    )
    add_blossom_cluster(
        bm_c, cl_c, uv_c, (13.0, 0.0, 21.4), (6.4, 6.0, 3.1), subdivisions=2, noise_amp=0.33, seed=48.0
    )
    return [finalize_bmesh("ArchingTrunk", bm_t, mats["bark"]), finalize_bmesh("ArchingCanopy", bm_c, mats["blossom"])]


def build_weeping_sakura(mats):
    bm_t = bmesh.new()
    cl_t = bm_t.loops.layers.color.new("Col")
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new()
    cl_c = bm_c.loops.layers.color.new("Col")
    uv_c = bm_c.loops.layers.uv.new("UVMap")

    add_organic_branch(
        bm_t, cl_t, uv_t,
        ((0, 0, -0.6), (-1.2, 0.8, 6.5), (1.4, -0.6, 13.0), (0.6, 0.3, 18.8)),
        (1.32, 0.48), rings=8, sides=7, flute_amp=0.15, flute_freq=4, twist_rate=1.0, seed=5.3
    )
    for r_idx in range(3):
        ang = r_idx * math.tau / 3 + 0.1
        ca, sa = math.cos(ang), math.sin(ang)
        add_organic_branch(
            bm_t, cl_t, uv_t,
            ((ca * 0.7, sa * 0.7, 2.8), (ca * 1.8, sa * 1.8, 1.3), (ca * 2.9, sa * 2.9, 0.2), (ca * 3.8, sa * 3.8, -0.6)),
            (0.48, 0.16), rings=5, sides=5, flute_amp=0.10, flute_freq=2, twist_rate=0.3, seed=6.0 + r_idx
        )

    for idx in range(4):
        ang = idx * math.tau / 4 + 0.35
        ca, sa = math.cos(ang), math.sin(ang)
        p0 = (0.3, 0.1, 11.8 + (idx % 2) * 1.4)
        p1 = (ca * 3.8, sa * 3.8, 15.6)
        p2 = (ca * 7.2, sa * 7.2, 16.5)
        p3 = (ca * 9.0, sa * 9.0, 14.8)
        add_organic_branch(
            bm_t, cl_t, uv_t, (p0, p1, p2, p3),
            (0.60, 0.20), rings=6, sides=5, flute_amp=0.09, flute_freq=2, twist_rate=0.4, seed=15.0 + idx
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, Vector(p2) + Vector((0, 0, 1.4)), (5.8, 5.5, 2.9),
            subdivisions=2, noise_amp=0.35, seed=25.0 + idx, tilt_euler=(0.1, 0.0, ang)
        )
        add_weeping_tendril(
            bm_c, cl_c, uv_c, Vector(p3) - Vector((0, 0, 0.2)), length=7.4, width=1.45, seed=35.0 + idx
        )
        add_weeping_tendril(
            bm_c, cl_c, uv_c, Vector(p2) - Vector((0, 0, 0.5)), length=6.2, width=1.25, seed=45.0 + idx
        )

    add_blossom_cluster(
        bm_c, cl_c, uv_c, (0.6, 0.2, 19.6), (7.4, 7.0, 3.7), subdivisions=2, noise_amp=0.34, seed=55.0
    )
    return [finalize_bmesh("WeepingTrunk", bm_t, mats["bark"]), finalize_bmesh("WeepingCanopy", bm_c, mats["blossom"])]


def build_grove_sakura(mats):
    bm_t = bmesh.new()
    cl_t = bm_t.loops.layers.color.new("Col")
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new()
    cl_c = bm_c.loops.layers.color.new("Col")
    uv_c = bm_c.loops.layers.uv.new("UVMap")

    add_organic_branch(
        bm_t, cl_t, uv_t,
        ((0, 0, -0.6), (1.1, 0.6, 7.2), (-0.9, -0.5, 14.5), (0.8, 0.4, 20.8)),
        (1.35, 0.50), rings=8, sides=7, flute_amp=0.14, flute_freq=4, twist_rate=0.8, seed=7.7
    )
    for r_idx in range(3):
        ang = r_idx * math.tau / 3 + 0.7
        ca, sa = math.cos(ang), math.sin(ang)
        add_organic_branch(
            bm_t, cl_t, uv_t,
            ((ca * 0.7, sa * 0.7, 2.6), (ca * 1.8, sa * 1.8, 1.2), (ca * 2.8, sa * 2.8, 0.2), (ca * 3.6, sa * 3.6, -0.6)),
            (0.46, 0.16), rings=4, sides=5, flute_amp=0.08, flute_freq=2, twist_rate=0.2, seed=8.0 + r_idx
        )

    for idx in range(3):
        ang = idx * math.tau / 3 + 0.45
        ca, sa = math.cos(ang), math.sin(ang)
        p0 = (0.0, 0.0, 11.4 + idx * 1.1)
        p1 = (ca * 3.6, sa * 3.6, 15.2 + idx * 0.8)
        p2 = (ca * 6.8, sa * 6.8, 17.6 + idx * 0.6)
        p3 = (ca * 8.4, sa * 8.4, 20.2 + idx * 0.8)
        add_organic_branch(
            bm_t, cl_t, uv_t, (p0, p1, p2, p3),
            (0.62, 0.22), rings=6, sides=5, flute_amp=0.10, flute_freq=2, twist_rate=0.4, seed=18.0 + idx
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, Vector(p3) + Vector((0, 0, 1.0)), (6.6, 6.2, 3.3),
            subdivisions=2, noise_amp=0.35, seed=28.0 + idx, tilt_euler=(0.08, -0.05, ang)
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, Vector(p2) + Vector((0, 0, 1.6)), (4.8, 4.6, 2.5),
            subdivisions=2, noise_amp=0.32, seed=33.0 + idx, tilt_euler=(-0.05, 0.08, ang + 0.5)
        )

    add_blossom_cluster(
        bm_c, cl_c, uv_c, (0.8, 0.4, 22.0), (7.8, 7.4, 3.9), subdivisions=2, noise_amp=0.35, seed=38.0
    )
    return [finalize_bmesh("GroveTrunk", bm_t, mats["bark"]), finalize_bmesh("GroveCanopy", bm_c, mats["blossom"])]


def build_horizon_sakura(mats):
    bm_t = bmesh.new()
    cl_t = bm_t.loops.layers.color.new("Col")
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_c = bmesh.new()
    cl_c = bm_c.loops.layers.color.new("Col")
    uv_c = bm_c.loops.layers.uv.new("UVMap")

    add_organic_branch(
        bm_t, cl_t, uv_t,
        ((0, 0, -0.8), (0.9, -0.4, 8.5), (-0.7, 0.5, 17.5), (0.3, 0.1, 25.0)),
        (1.40, 0.55), rings=6, sides=5, flute_amp=0.10, flute_freq=3, twist_rate=0.5, seed=9.1
    )
    for idx in range(3):
        ang = idx * math.tau / 3 + 0.2
        ca, sa = math.cos(ang), math.sin(ang)
        add_organic_branch(
            bm_t, cl_t, uv_t,
            ((0.2, 0.1, 16.5), (ca * 3.0, sa * 3.0, 19.5), (ca * 5.6, sa * 5.6, 21.8), (ca * 7.2, sa * 7.2, 23.6)),
            (0.55, 0.22), rings=4, sides=4, flute_amp=0.06, flute_freq=2, twist_rate=0.2, seed=19.0 + idx
        )
        add_blossom_cluster(
            bm_c, cl_c, uv_c, (ca * 6.8, sa * 6.8, 24.0), (6.8, 6.5, 3.3),
            subdivisions=2, noise_amp=0.30, seed=29.0 + idx, tilt_euler=(0.06, 0.0, ang)
        )
    add_blossom_cluster(
        bm_c, cl_c, uv_c, (0.3, 0.1, 26.8), (8.2, 7.8, 3.9), subdivisions=2, noise_amp=0.30, seed=39.0
    )
    return [finalize_bmesh("HorizonTrunk", bm_t, mats["bark"]), finalize_bmesh("HorizonCanopy", bm_c, mats["blossom"])]


def build_sakura_fern(mats):
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    c_base = Vector((0.20, 0.46, 0.40))
    c_tip = Vector((0.46, 0.80, 0.62))

    for f_idx in range(7):
        ang = f_idx * math.tau / 7 + 0.15
        ca, sa = math.cos(ang), math.sin(ang)
        sx, sy = -sa, ca
        segs = 5
        rows = []
        for i in range(segs):
            t = i / (segs - 1)
            r = 0.12 + t * 1.55
            z = 0.08 + math.sin(t * math.pi * 0.82) * 0.94 - t * t * 0.18
            w = 0.26 * math.sin(max(0.15, t) * math.pi * 0.88)
            if i == segs - 1:
                w = 0.02
            p_l = Vector((ca * r + sx * w, sa * r + sy * w, z))
            p_c = Vector((ca * r, sa * r, z + 0.06))
            p_r = Vector((ca * r - sx * w, sa * r - sy * w, z))
            rows.append(([bm.verts.new(p_l), bm.verts.new(p_c), bm.verts.new(p_r)], t))
        for i in range(segs - 1):
            r0, t0 = rows[i]
            r1, t1 = rows[i + 1]
            for side in (0, 1):
                try:
                    f = bm.faces.new((r0[side], r0[side + 1], r1[side + 1], r1[side]))
                    f.smooth = True
                    uvs = [(side * 0.5, t0), ((side + 1) * 0.5, t0), ((side + 1) * 0.5, t1), (side * 0.5, t1)]
                    for k, loop in enumerate(f.loops):
                        tv = t0 if k < 2 else t1
                        col = lerp(c_base, c_tip, tv)
                        loop[cl] = (col.x, col.y, col.z, 1.0)
                        loop[uv].uv = uvs[k]
                except ValueError:
                    pass
    return finalize_bmesh("SakuraFern", bm, mats["fern"])


def build_glow_bloom(mats):
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    c_stem = (0.18, 0.62, 0.68)
    c_glow_in = (0.62, 1.0, 0.98)
    c_glow_out = (0.22, 0.92, 0.92)

    stalks = [(0.0, 0.0, 1.85, 0.26), (0.48, 0.26, 1.42, -0.36), (-0.42, 0.36, 1.56, 0.44)]
    for idx, (ox, oy, h, lean) in enumerate(stalks):
        add_organic_branch(
            bm, cl, uv,
            ((ox * 0.2, oy * 0.2, -0.05), (ox * 0.5, oy * 0.5, h * 0.4), (ox * 0.9, oy * 0.9, h * 0.8), (ox + lean * 0.3, oy + lean * 0.2, h)),
            (0.07, 0.03), rings=4, sides=4, flute_amp=0.0, flute_freq=1, twist_rate=0.0, seed=50.0 + idx,
            bark_dark=c_stem, bark_mid=c_stem, moss_tint=c_stem
        )
        tip = Vector((ox + lean * 0.3, oy + lean * 0.2, h))
        for p_idx in range(5):
            pa = p_idx * math.tau / 5 + idx * 0.4
            ca, sa = math.cos(pa), math.sin(pa)
            sx, sy = -sa, ca
            v0 = bm.verts.new(tip)
            v1 = bm.verts.new(tip + Vector((ca * 0.24 + sx * 0.10, sa * 0.24 + sy * 0.10, 0.11)))
            v2 = bm.verts.new(tip + Vector((ca * 0.48, sa * 0.48, 0.18)))
            v3 = bm.verts.new(tip + Vector((ca * 0.24 - sx * 0.10, sa * 0.24 - sy * 0.10, 0.11)))
            try:
                f = bm.faces.new((v0, v1, v2, v3))
                f.smooth = True
                uvs = [(0.5, 0.0), (0.1, 0.5), (0.5, 1.0), (0.9, 0.5)]
                for k, loop in enumerate(f.loops):
                    col = c_glow_in if k == 0 else c_glow_out
                    loop[cl] = (*col, 1.0)
                    loop[uv].uv = uvs[k]
            except ValueError:
                pass
    return finalize_bmesh("GlowBloom", bm, mats["glow"])


def build_sakura_wildflower(mats):
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    c_stem = (0.24, 0.54, 0.42)
    c_in = (1.0, 0.88, 0.58)
    c_out = (1.0, 0.68, 0.86)

    for idx, (ox, oy, h) in enumerate([(0.0, 0.0, 1.35), (0.38, -0.25, 1.05), (-0.34, 0.28, 1.15)]):
        add_organic_branch(
            bm, cl, uv,
            ((ox * 0.2, oy * 0.2, -0.05), (ox * 0.5, oy * 0.5, h * 0.4), (ox * 0.8, oy * 0.8, h * 0.75), (ox, oy, h)),
            (0.05, 0.025), rings=4, sides=4, flute_amp=0.0, flute_freq=1, twist_rate=0.0, seed=60.0 + idx,
            bark_dark=c_stem, bark_mid=c_stem, moss_tint=c_stem
        )
        tip = Vector((ox, oy, h))
        for p_idx in range(5):
            pa = p_idx * math.tau / 5 + idx * 0.5
            ca, sa = math.cos(pa), math.sin(pa)
            sx, sy = -sa, ca
            v0 = bm.verts.new(tip)
            v1 = bm.verts.new(tip + Vector((ca * 0.18 + sx * 0.08, sa * 0.18 + sy * 0.08, 0.06)))
            v2 = bm.verts.new(tip + Vector((ca * 0.36, sa * 0.36, 0.10)))
            v3 = bm.verts.new(tip + Vector((ca * 0.18 - sx * 0.08, sa * 0.18 - sy * 0.08, 0.06)))
            try:
                f = bm.faces.new((v0, v1, v2, v3))
                f.smooth = True
                uvs = [(0.5, 0.0), (0.1, 0.5), (0.5, 1.0), (0.9, 0.5)]
                for k, loop in enumerate(f.loops):
                    col = c_in if k == 0 else c_out
                    loop[cl] = (*col, 1.0)
                    loop[uv].uv = uvs[k]
            except ValueError:
                pass
    return finalize_bmesh("SakuraWildflower", bm, mats["blossom"])


def build_mossy_boulder(mats):
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    c_stone = Vector((0.46, 0.50, 0.60))
    c_stone_dark = Vector((0.30, 0.32, 0.42))
    c_moss = Vector((0.26, 0.56, 0.48))

    for v in bm.verts:
        p = v.co.copy()
        n = noise.noise(p * 1.4 + Vector((3.1, 7.4, 2.2)))
        p *= 1.0 + 0.24 * n
        p.x *= 1.35
        p.y *= 1.15
        p.z *= 0.72
        if p.z < -0.2:
            p.z *= 0.65
        v.co = p
    bm.normal_update()

    for f in bm.faces:
        f.smooth = True
        for loop in f.loops:
            lv = loop.vert
            nz = clamp01(lv.normal.z)
            ln = noise.noise(lv.co * 1.8)
            col = lerp(c_stone_dark, c_stone, clamp01(0.5 + ln))
            if nz > 0.32:
                moss_w = clamp01((nz - 0.32) / 0.45 + ln * 0.25)
                col = lerp(col, c_moss, moss_w * 0.85)
            loop[cl] = (col.x, col.y, col.z, 1.0)
            loop[uv].uv = ((lv.co.x * 0.35 + 0.5) % 1.0, (lv.co.y * 0.35 + 0.5) % 1.0)
    return finalize_bmesh("MossyBoulder", bm, mats["rock"])


def build_fallen_mossy_log(mats):
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    add_organic_branch(
        bm, cl, uv,
        ((-3.6, 0.0, 0.55), (-1.2, 0.2, 0.62), (1.4, -0.2, 0.58), (3.7, 0.1, 0.50)),
        (0.88, 0.62), rings=8, sides=7, flute_amp=0.16, flute_freq=4, twist_rate=0.7, seed=14.2,
        bark_dark=(0.24, 0.16, 0.28), bark_mid=(0.40, 0.32, 0.44), moss_tint=(0.26, 0.56, 0.44)
    )
    return finalize_bmesh("FallenMossyLog", bm, mats["bark"])


def build_sakura_petal_3d(mats):
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UVMap")
    c_base = Vector((0.96, 0.56, 0.80))
    c_mid = Vector((1.0, 0.80, 0.92))
    c_tip = Vector((1.0, 0.95, 0.98))

    v_stem = bm.verts.new(Vector((0.0, -0.26, 0.03)))
    v_l1 = bm.verts.new(Vector((-0.15, -0.06, -0.02)))
    v_c1 = bm.verts.new(Vector((0.0, -0.04, -0.04)))
    v_r1 = bm.verts.new(Vector((0.15, -0.06, -0.02)))
    v_l2 = bm.verts.new(Vector((-0.20, 0.14, 0.01)))
    v_c2 = bm.verts.new(Vector((0.0, 0.12, -0.03)))
    v_r2 = bm.verts.new(Vector((0.20, 0.14, 0.01)))
    v_ltip = bm.verts.new(Vector((-0.11, 0.29, 0.05)))
    v_notch = bm.verts.new(Vector((0.0, 0.22, 0.02)))
    v_rtip = bm.verts.new(Vector((0.11, 0.29, 0.05)))

    faces = [
        (v_stem, v_c1, v_l1),
        (v_stem, v_r1, v_c1),
        (v_l1, v_c1, v_c2, v_l2),
        (v_c1, v_r1, v_r2, v_c2),
        (v_l2, v_c2, v_notch, v_ltip),
        (v_c2, v_r2, v_rtip, v_notch),
    ]
    for verts in faces:
        f = bm.faces.new(verts)
        f.smooth = True
        for loop in f.loops:
            x, y = loop.vert.co.x, loop.vert.co.y
            t = clamp01((y + 0.26) / 0.55)
            col = lerp(c_base, c_mid, clamp01(t * 1.4)) if t < 0.6 else lerp(c_mid, c_tip, (t - 0.6) / 0.4)
            loop[cl] = (col.x, col.y, col.z, 1.0)
            loop[uv].uv = (clamp01(x * 2.4 + 0.5), t)
    return finalize_bmesh("SakuraPetal3D", bm, mats["blossom"])


# ---------------------------------------------------------------------------
# Binary Quantizer (pos + normal + color + UV) -> Compact Luau Modules
# ---------------------------------------------------------------------------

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
            if val < min_v[axis]:
                min_v[axis] = val
            if val > max_v[axis]:
                max_v[axis] = val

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

    v_count = len(rbx_verts)
    t_count = len(tris)
    assert v_count <= 65535 and t_count <= 65535

    buf = bytearray()
    buf.extend(struct.pack("<HH6f", v_count, t_count, center[0], center[1], center[2], span[0], span[1], span[2]))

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
        "verts": v_count,
        "tris": t_count,
        "center": center,
        "span": span,
        "b64": base64.b64encode(bytes(buf)).decode("ascii"),
    }


def export_group(objs, stem):
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    glb_path = EXPORT_DIR / f"{stem}.glb"
    fbx_path = EXPORT_DIR / f"{stem}.fbx"
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path), export_format="GLB", use_selection=True, export_apply=True, export_materials="EXPORT"
    )
    bpy.ops.export_scene.fbx(
        filepath=str(fbx_path), use_selection=True, apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z", axis_up="Y", path_mode="COPY", embed_textures=True
    )


def write_data_module(path, entries):
    lines = [
        "-- Auto-generated by tools/blender/build_sakura_assets.py (Blender 5.3).",
        "-- Quantized Roblox Y-up mesh data (positions, smooth normals, baked vertex colors, UVs).",
        "return {",
    ]
    for entry in entries:
        lines.append(f'  ["{entry["name"]}"] = {{')
        lines.append(f'    verts = {entry["verts"]},')
        lines.append(f'    tris = {entry["tris"]},')
        lines.append(f'    center = Vector3.new({entry["center"][0]:.4f}, {entry["center"][1]:.4f}, {entry["center"][2]:.4f}),')
        lines.append(f'    size = Vector3.new({entry["span"][0]:.4f}, {entry["span"][1]:.4f}, {entry["span"][2]:.4f}),')
        lines.append('    data = [[')
        lines.append(entry["b64"])
        lines.append('    ]],')
        lines.append("  },")
    lines.append("}")
    content = "\n".join(lines) + "\n"
    assert len(content) < 185000, f"{path.name} too large: {len(content)} bytes"
    path.write_text(content, encoding="utf-8")
    print(f"WROTE {path.name}: {len(content)} bytes ({len(entries)} meshes)")


def write_init_module(path):
    code = """-- Blender 5.3 Sakura 3D Mesh Loader (EditableMesh + EditableImage + MeshPartAsync).
local AssetService = game:GetService("AssetService")

local HeroData = require(script:WaitForChild("HeroData"))
local ArchingWeepingData = require(script:WaitForChild("ArchingWeepingData"))
local GroveHorizonData = require(script:WaitForChild("GroveHorizonData"))
local PropsData = require(script:WaitForChild("PropsData"))
local Textures = require(script:WaitForChild("Textures"))

local MESH_CATALOG = {}
for _, group in ipairs({ HeroData, ArchingWeepingData, GroveHorizonData, PropsData }) do
	for name, spec in pairs(group) do
		MESH_CATALOG[name] = spec
	end
end

local B64_LUT = table.create(256, 0)
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, #alphabet do
		B64_LUT[string.byte(alphabet, i)] = i - 1
	end
end

local function decodeBase64(b64)
	local clean = string.gsub(b64, "%s+", "")
	local n = #clean
	local pad = 0
	if string.sub(clean, -2) == "==" then
		pad = 2
	elseif string.sub(clean, -1) == "=" then
		pad = 1
	end
	local outLen = math.floor(n * 3 / 4) - pad
	local buf = buffer.create(outLen)
	local outIdx = 0
	for i = 1, n, 4 do
		local c0 = B64_LUT[string.byte(clean, i)] or 0
		local c1 = B64_LUT[string.byte(clean, i + 1)] or 0
		local c2 = B64_LUT[string.byte(clean, i + 2)] or 0
		local c3 = B64_LUT[string.byte(clean, i + 3)] or 0
		local triple = bit32.bor(bit32.lshift(c0, 18), bit32.lshift(c1, 12), bit32.lshift(c2, 6), c3)
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, bit32.band(bit32.rshift(triple, 16), 255))
			outIdx += 1
		end
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, bit32.band(bit32.rshift(triple, 8), 255))
			outIdx += 1
		end
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, bit32.band(triple, 255))
			outIdx += 1
		end
	end
	return buf
end

local SakuraMeshes = {}
local templateCache = {}

function SakuraMeshes.getSpec(name)
	return MESH_CATALOG[name]
end

function SakuraMeshes.createTemplate(name, material, doubleSided, textureKind)
	local cacheKey = name .. "|" .. tostring(material) .. "|" .. tostring(doubleSided == true) .. "|" .. tostring(textureKind or "none")
	if templateCache[cacheKey] then
		return templateCache[cacheKey]
	end
	local spec = MESH_CATALOG[name]
	if not spec then
		return nil
	end
	local buf = decodeBase64(spec.data)
	local vCount = buffer.readu16(buf, 0)
	local tCount = buffer.readu16(buf, 2)
	local cx = buffer.readf32(buf, 4)
	local cy = buffer.readf32(buf, 8)
	local cz = buffer.readf32(buf, 12)
	local sx = buffer.readf32(buf, 16)
	local sy = buffer.readf32(buf, 20)
	local sz = buffer.readf32(buf, 24)
	local minX, minY, minZ = cx - sx * 0.5, cy - sy * 0.5, cz - sz * 0.5

	local okEm, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not okEm or not em then
		return nil
	end
	local vIds = table.create(vCount)
	local nIds = table.create(vCount)
	local cIds = table.create(vCount)
	local uvIds = table.create(vCount)
	local colorCache = {}
	local normalCache = {}
	local uvCache = {}

	local offset = 28
	for i = 1, vCount do
		local qx = buffer.readu16(buf, offset)
		local qy = buffer.readu16(buf, offset + 2)
		local qz = buffer.readu16(buf, offset + 4)
		local qnx = buffer.readi8(buf, offset + 6)
		local qny = buffer.readi8(buf, offset + 7)
		local qnz = buffer.readi8(buf, offset + 8)
		local cr = buffer.readu8(buf, offset + 9)
		local cg = buffer.readu8(buf, offset + 10)
		local cb = buffer.readu8(buf, offset + 11)
		local qu = buffer.readu8(buf, offset + 12)
		local qv = buffer.readu8(buf, offset + 13)
		offset += 14

		local vx = minX + (qx / 65535) * sx - cx
		local vy = minY + (qy / 65535) * sy - cy
		local vz = minZ + (qz / 65535) * sz - cz
		vIds[i] = em:AddVertex(Vector3.new(vx, vy, vz))

		local nKey = bit32.bor(bit32.lshift(qnx + 128, 16), bit32.lshift(qny + 128, 8), qnz + 128)
		local nId = normalCache[nKey]
		if not nId then
			local nv = Vector3.new(qnx / 127, qny / 127, qnz / 127)
			nv = if nv.Magnitude < 0.01 then Vector3.new(0, 1, 0) else nv.Unit
			nId = em:AddNormal(nv)
			normalCache[nKey] = nId
		end
		nIds[i] = nId

		local cKey = bit32.bor(bit32.lshift(cr, 16), bit32.lshift(cg, 8), cb)
		local cId = colorCache[cKey]
		if not cId then
			cId = em:AddColor(Color3.fromRGB(cr, cg, cb), 1)
			colorCache[cKey] = cId
		end
		cIds[i] = cId

		local uvKey = bit32.bor(bit32.lshift(qu, 8), qv)
		local uvId = uvCache[uvKey]
		if not uvId then
			uvId = em:AddUV(Vector2.new(qu / 255, qv / 255))
			uvCache[uvKey] = uvId
		end
		uvIds[i] = uvId
	end

	for _ = 1, tCount do
		local a = buffer.readu16(buf, offset) + 1
		local b = buffer.readu16(buf, offset + 2) + 1
		local c = buffer.readu16(buf, offset + 4) + 1
		offset += 6
		local faceId = em:AddTriangle(vIds[a], vIds[b], vIds[c])
		em:SetFaceNormals(faceId, { nIds[a], nIds[b], nIds[c] })
		em:SetFaceColors(faceId, { cIds[a], cIds[b], cIds[c] })
		em:SetFaceUVs(faceId, { uvIds[a], uvIds[b], uvIds[c] })
	end

	local meshObj = em
	local okFixed, fixedEm = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromObject(em), { FixedSize = true })
	end)
	if okFixed and fixedEm then
		em:Destroy()
		meshObj = fixedEm
	end

	local okPart, meshPart = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(meshObj))
	end)
	if not okPart or not meshPart then
		meshObj:Destroy()
		return nil
	end
	meshPart.Name = name
	meshPart.Anchored = true
	meshPart.CanCollide = false
	meshPart.CanTouch = false
	meshPart.CanQuery = false
	meshPart.DoubleSided = doubleSided == true
	meshPart.Material = material or Enum.Material.SmoothPlastic
	meshPart.Color = Color3.new(1, 1, 1)
	if textureKind then
		local texContent = Textures.getContent(textureKind)
		if texContent then
			meshPart.TextureContent = texContent
		end
	end
	templateCache[cacheKey] = {
		template = meshPart,
		editableMesh = meshObj,
		center = Vector3.new(cx, cy, cz),
		size = Vector3.new(sx, sy, sz),
	}
	return templateCache[cacheKey]
end

return SakuraMeshes
"""
    path.write_text(code, encoding="utf-8")
    print(f"WROTE {path.name}: {len(code)} bytes")


def arrange_showcase_and_render(groups):
    """Lay out models on a sunlit meadow stage inside .blend and render EEVEE proofs."""
    # Position archetypes cleanly across showcase stage
    offsets = {
        "Hero": Vector((0.0, 0.0, 0.0)),
        "Arching": Vector((-42.0, -18.0, 0.0)),
        "Weeping": Vector((36.0, -16.0, 0.0)),
        "Grove": Vector((-26.0, 26.0, 0.0)),
        "Horizon": Vector((34.0, 28.0, 0.0)),
    }
    for key, objs in groups.items():
        if key in offsets:
            for o in objs:
                o.location = offsets[key]

    # Place props neatly in foreground of Hero tree
    prop_offsets = {
        "SakuraFern": Vector((-8.0, -24.0, 0.0)),
        "GlowBloom": Vector((-3.0, -24.0, 0.0)),
        "SakuraWildflower": Vector((2.0, -24.0, 0.0)),
        "MossyBoulder": Vector((7.5, -24.0, 0.0)),
        "FallenMossyLog": Vector((15.0, -23.0, 0.0)),
        "SakuraPetal3D": Vector((0.0, -21.0, 2.5)),
    }
    for po in groups["Props"]:
        if po.name in prop_offsets:
            po.location = prop_offsets[po.name]

    # Ground plane
    bpy.ops.mesh.primitive_plane_add(size=180, location=(0, 0, -0.5))
    ground = bpy.context.active_object
    ground.name = "MeadowShowcaseGround"
    g_mat = bpy.data.materials.new("MeadowGround")
    g_mat.use_nodes = True
    bsdf = g_mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.12, 0.34, 0.28, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.88
    ground.data.materials.append(g_mat)

    # World sky & lighting
    world = bpy.data.worlds.new("SakuraShowcaseWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.48, 0.44, 0.72, 1.0)
        bg.inputs["Strength"].default_value = 1.15

    sun_data = bpy.data.lights.new("SakuraSun", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.86, 0.82)
    sun_obj = bpy.data.objects.new("SakuraSun", sun_data)
    sun_obj.rotation_euler = Euler((math.radians(48), math.radians(15), math.radians(-35)), "XYZ")
    bpy.context.collection.objects.link(sun_obj)

    fill_data = bpy.data.lights.new("LavenderSkyFill", type="AREA")
    fill_data.energy = 8000.0
    fill_data.size = 60.0
    fill_data.color = (0.72, 0.64, 1.0)
    fill_obj = bpy.data.objects.new("LavenderSkyFill", fill_data)
    fill_obj.location = (-35.0, -45.0, 42.0)
    fill_obj.rotation_euler = Euler((math.radians(55), 0.0, math.radians(-30)), "XYZ")
    bpy.context.collection.objects.link(fill_obj)

    # Camera setup
    cam_data = bpy.data.cameras.new("ShowcaseCamera")
    cam_data.lens = 28.0
    cam_obj = bpy.data.objects.new("ShowcaseCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    def point_camera(loc, target):
        cam_obj.location = Vector(loc)
        direction = Vector(target) - cam_obj.location
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Pack all PNG textures & save .blend project
    bpy.ops.file.pack_all()
    blend_path = BLENDER_DIR / "SakuraForestV35.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    print(f"SAVED BLEND: {blend_path}")

    # Render EEVEE verification shots
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 800
    scene.render.resolution_y = 450
    scene.render.image_settings.file_format = "PNG"

    point_camera((0.0, -98.0, 38.0), (0.0, 0.0, 22.0))
    scene.render.filepath = str(RENDER_DIR / "showcase_overview.png")
    bpy.ops.render.render(write_still=True)

    point_camera((-12.0, -64.0, 24.0), (0.0, 0.0, 28.0))
    scene.render.filepath = str(RENDER_DIR / "hero_closeup.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED EEVEE PROOFS")


def main():
    BLENDER_DIR.mkdir(parents=True, exist_ok=True)
    LUAU_DIR.mkdir(parents=True, exist_ok=True)

    reset_scene()
    textures = generate_pbr_textures(size=256)

    mats = {
        "bark": create_pbr_material("SakuraBarkPBR", textures["bark_albedo"], textures["bark_normal"], textures["bark_rough"], 0.0, True),
        "blossom": create_pbr_material("SakuraBlossomPBR", textures["blossom_albedo"], textures["blossom_normal"], textures["blossom_rough"], 0.0, True),
        "rock": create_pbr_material("MossyRockPBR", textures["rock_albedo"], textures["rock_normal"], textures["rock_rough"], 0.0, True),
        "fern": create_pbr_material("WoodlandFernPBR", textures["fern_albedo"], None, None, 0.0, True),
        "glow": create_pbr_material("GlowBloomPBR", textures["glow_albedo"], None, None, 1.4, True),
    }

    hero_objs = build_hero_sakura(mats)
    arching_objs = build_arching_sakura(mats)
    weeping_objs = build_weeping_sakura(mats)
    grove_objs = build_grove_sakura(mats)
    horizon_objs = build_horizon_sakura(mats)
    fern_obj = build_sakura_fern(mats)
    glow_obj = build_glow_bloom(mats)
    wildflower_obj = build_sakura_wildflower(mats)
    boulder_obj = build_mossy_boulder(mats)
    log_obj = build_fallen_mossy_log(mats)
    petal_obj = build_sakura_petal_3d(mats)
    prop_objs = [fern_obj, glow_obj, wildflower_obj, boulder_obj, log_obj, petal_obj]

    # Export .fbx and .glb at origin before showcase placement
    export_group(hero_objs, "SakuraHero")
    export_group(arching_objs, "SakuraArching")
    export_group(weeping_objs, "SakuraWeeping")
    export_group(grove_objs, "SakuraGrove")
    export_group(horizon_objs, "SakuraHorizon")
    export_group(prop_objs, "SakuraProps")

    all_objs = hero_objs + arching_objs + weeping_objs + grove_objs + horizon_objs + prop_objs
    encoded = {}
    for obj in all_objs:
        info = encode_mesh_to_b64(obj)
        encoded[obj.name] = info
        print(f"MESH {info['name']}: verts={info['verts']} tris={info['tris']} span={[round(x,2) for x in info['span']]} b64={len(info['b64'])}")

    write_data_module(LUAU_DIR / "HeroData.luau", [encoded["HeroTrunk"], encoded["HeroCanopy"]])
    write_data_module(
        LUAU_DIR / "ArchingWeepingData.luau",
        [encoded["ArchingTrunk"], encoded["ArchingCanopy"], encoded["WeepingTrunk"], encoded["WeepingCanopy"]],
    )
    write_data_module(
        LUAU_DIR / "GroveHorizonData.luau",
        [encoded["GroveTrunk"], encoded["GroveCanopy"], encoded["HorizonTrunk"], encoded["HorizonCanopy"]],
    )
    write_data_module(
        LUAU_DIR / "PropsData.luau",
        [
            encoded["SakuraFern"],
            encoded["GlowBloom"],
            encoded["SakuraWildflower"],
            encoded["MossyBoulder"],
            encoded["FallenMossyLog"],
            encoded["SakuraPetal3D"],
        ],
    )
    write_init_module(LUAU_DIR / "init.luau")

    arrange_showcase_and_render({
        "Hero": hero_objs,
        "Arching": arching_objs,
        "Weeping": weeping_objs,
        "Grove": grove_objs,
        "Horizon": horizon_objs,
        "Props": prop_objs,
    })


if __name__ == "__main__":
    main()
