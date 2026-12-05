"""Grou-da-manchuria estilizado (Floresta Sakura) - modelo autoral articulado.

Run headless:
  blender --background --python tools/blender/build_crane.py

Gera 5 malhas (corpo + braco/mao de cada asa) com cores por vertice e as codifica em
src/shared/SakuraMeshes/CraneData.luau (mesmo formato quantizado do RpgData).
Cada asa e modelada com a raiz (ombro / pulso) na origem: o script do jogo articula as
pecas em volta desses pontos (batida com atraso da ponta, dobra no recolhimento).
Eixos Blender: +Y = frente da ave, +Z = cima, +X = esquerda->direita.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_rpg_assets import encode_mesh_to_b64, make_mat  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
LUAU = ROOT / "src" / "shared" / "SakuraMeshes" / "CraneData.luau"
RENDER = ROOT / "artifacts" / "blender-renders" / "crane_proof.png"

WHITE = Vector((0.95, 0.95, 0.97))
CREAM = Vector((0.98, 0.95, 0.93))
INK = Vector((0.06, 0.06, 0.08))
GREY = Vector((0.32, 0.32, 0.36))
RED = Vector((0.86, 0.08, 0.10))
BEAK = Vector((0.74, 0.70, 0.46))
PINK = Vector((1.0, 0.72, 0.84))
EYE = Vector((0.03, 0.02, 0.02))


def new_bm():
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    uv = bm.loops.layers.uv.new("UV")
    return bm, cl, uv


def finish(name, bm, mat):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    return ob


def paint(bm, cl, fn):
    for f in bm.faces:
        for lp in f.loops:
            c = fn(lp.vert.co)
            lp[cl] = (c.x, c.y, c.z, 1.0)


def loft(bm, rings):
    """rings: lista de listas de vertices (mesmo tamanho) -> faces quad entre aneis."""
    n = len(rings[0])
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))


def tube(bm, pts, radii, seg=12, squash=(1.0, 1.0), cap=True):
    """Tubo ao longo de pts (Vector) com raios por ponto; secao eliptica (largura, altura)."""
    rings = []
    for k, p in enumerate(pts):
        if k == 0:
            t = (pts[1] - pts[0]).normalized()
        elif k == len(pts) - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[k + 1] - pts[k - 1]).normalized()
        up = Vector((0, 0, 1))
        side = t.cross(up)
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        nup = side.cross(t).normalized()
        r = radii[k]
        ring = []
        for i in range(seg):
            a = i / seg * math.tau
            co = p + side * (math.cos(a) * r * squash[0]) + nup * (math.sin(a) * r * squash[1])
            ring.append(bm.verts.new(co))
        rings.append(ring)
    loft(bm, rings)
    if cap:
        for ring, tip in ((rings[0], pts[0] - (pts[1] - pts[0]).normalized() * radii[0] * 0.6),
                          (rings[-1], pts[-1] + (pts[-1] - pts[-2]).normalized() * radii[-1] * 0.6)):
            c = bm.verts.new(tip)
            for i in range(len(ring)):
                bm.faces.new((ring[i], ring[(i + 1) % len(ring)], c))
    return rings


def bez(p0, p1, p2, p3, n):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append(p0 * u ** 3 + p1 * 3 * u * u * t + p2 * 3 * u * t * t + p3 * t ** 3)
    return out


def build_body(mat):
    bm, cl, uv = new_bm()
    # tronco: fuso alongado (cauda -> peito)
    spine = bez(Vector((0, -2.5, 0.05)), Vector((0, -1.2, 0.0)), Vector((0, 0.6, 0.0)), Vector((0, 1.55, 0.25)), 14)
    prof = []
    for i in range(len(spine)):
        t = i / (len(spine) - 1)
        prof.append(0.04 + 0.7 * math.sin(math.pi * (0.03 + 0.9 * t)) ** 0.8)
    tube(bm, spine, prof, seg=16, squash=(1.0, 0.86))
    # pescoco em S suave + cabeca
    neck = bez(Vector((0, 1.3, 0.3)), Vector((0, 2.6, 0.35)), Vector((0, 3.6, 0.75)), Vector((0, 4.9, 0.62)), 14)
    nr = [0.36 - 0.18 * (i / 14) for i in range(15)]
    tube(bm, neck, nr, seg=10)
    head = bez(Vector((0, 4.85, 0.62)), Vector((0, 5.05, 0.70)), Vector((0, 5.3, 0.70)), Vector((0, 5.48, 0.62)), 6)
    tube(bm, head, [0.2, 0.25, 0.26, 0.24, 0.2, 0.15, 0.11], seg=12, squash=(0.85, 1.0))
    # bico longo
    beak = [Vector((0, 5.45, 0.6)), Vector((0, 5.9, 0.56)), Vector((0, 6.4, 0.5)), Vector((0, 6.85, 0.45))]
    tube(bm, beak, [0.1, 0.075, 0.045, 0.012], seg=8)
    # olhos
    for s in (-1, 1):
        e = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.045)
        for v in e["verts"]:
            v.co += Vector((s * 0.2, 5.28, 0.74))
    # cauda: leque de penas (tercarias negras caidas sobre a cauda branca)
    for k in range(-3, 4):
        a = k * 0.16
        base = Vector((0, -2.25, 0.08))
        tip = base + Vector((math.sin(a) * 1.25, -math.cos(a) * 1.25, -0.05 - abs(k) * 0.02))
        w = 0.17
        side = Vector((math.cos(a), math.sin(a), 0)) * w
        v1 = bm.verts.new(base + side * 0.6)
        v2 = bm.verts.new(base - side * 0.6)
        v3 = bm.verts.new(tip - side)
        v4 = bm.verts.new(tip + Vector((0, -0.12, 0)))
        v5 = bm.verts.new(tip + side)
        bm.faces.new((v1, v2, v3, v4, v5))
    # pernas esticadas para tras
    for s in (-1, 1):
        leg = [Vector((s * 0.22, -0.4, -0.45)), Vector((s * 0.2, -1.6, -0.55)), Vector((s * 0.16, -3.4, -0.5)), Vector((s * 0.14, -4.5, -0.45))]
        tube(bm, leg, [0.07, 0.055, 0.045, 0.04], seg=6)
        foot = [Vector((s * 0.14, -4.5, -0.45)), Vector((s * 0.12, -4.95, -0.52))]
        tube(bm, foot, [0.05, 0.02], seg=6)

    def col(p):
        if p.y > 5.45:
            return BEAK
        if abs(abs(p.x) - 0.2) < 0.05 and abs(p.y - 5.28) < 0.06 and p.z > 0.68:
            return EYE
        if p.y > 4.8:
            # coroa vermelha no alto, bochecha branca atras do olho, garganta negra
            if p.z > 0.8 and p.y > 4.95 and p.y < 5.42:
                return RED
            if p.y < 5.15 and p.z > 0.55:
                return WHITE
            return INK
        if p.y > 1.7:
            return INK.lerp(GREY, 0.15)
        if p.z < -0.3 and p.y < -0.3:
            return GREY.lerp(INK, 0.6)  # pernas
        if p.y < -2.3:
            # cauda: tercarias negras por cima, pontas suavemente rosadas
            return INK.lerp(PINK, max(0.0, min(0.35, (-p.y - 3.2) * 0.8)))
        return WHITE.lerp(CREAM, max(0.0, min(1.0, -p.z * 1.4)))

    paint(bm, cl, col)
    return finish("CraneBody", bm, mat)


def wing_panel(bm, span, chord_root, chord_tip, sweep, thick, feather_n, finger_len, fingers=False, x0=0.0):
    """Painel de asa no plano XY (x = envergadura para +X, y = frente). Borda de fuga recortada em penas."""
    lead, trail_top, trail_bot = [], [], []
    N = feather_n
    for i in range(N + 1):
        t = i / N
        x = x0 + span * t
        c = chord_root + (chord_tip - chord_root) * t
        yl = 0.35 * c - sweep * t
        # aerofolio: bordo de ataque grosso, afina para tras
        lead.append((x, yl, c, t))
    top, bot = [], []
    for (x, yl, c, t) in lead:
        th = thick * (1 - 0.6 * t)
        top.append([bm.verts.new((x, yl, th * 0.2)), bm.verts.new((x, yl - c * 0.3, th)), bm.verts.new((x, yl - c * 0.7, th * 0.35))])
        bot.append([bm.verts.new((x, yl - c * 0.3, -th * 0.4)), bm.verts.new((x, yl - c * 0.7, -th * 0.15))])
    for i in range(N):
        a, b = top[i], top[i + 1]
        bm.faces.new((a[0], b[0], b[1], a[1]))
        bm.faces.new((a[1], b[1], b[2], a[2]))
        c_, d_ = bot[i], bot[i + 1]
        bm.faces.new((a[0], c_[0], d_[0], b[0]))
        bm.faces.new((c_[0], c_[1], d_[1], d_[0]))
    # penas de voo: uma lamina por estacao, saindo da borda de fuga
    for i in range(N):
        x, yl, c, t = lead[i]
        x2, yl2, c2, t2 = lead[i + 1]
        mid_t = (t + t2) * 0.5
        fl = finger_len * (0.75 + 0.35 * math.sin(mid_t * math.pi * 0.9))
        if fingers:
            fl *= 0.8 + 0.9 * mid_t ** 2
        ang = (-0.15 + 0.9 * mid_t ** 2) if fingers else -0.06
        r0 = top[i][2]
        r1 = top[i + 1][2]
        b0 = bot[i][1]
        b1 = bot[i + 1][1]
        root_mid = (Vector(r0.co) + Vector(r1.co)) * 0.5
        dirv = Vector((math.sin(ang), -math.cos(ang), 0)).normalized()
        tip = root_mid + dirv * fl
        half = (Vector(r1.co) - Vector(r0.co)) * (0.62 if fingers else 0.55)
        tl = bm.verts.new(tip - half * 0.55 + Vector((0, 0, 0.01)))
        tr = bm.verts.new(tip + half * 0.25 + Vector((0, 0, 0.01)))
        tp = bm.verts.new(tip + dirv * 0.12)
        bm.faces.new((r0, r1, tr, tp, tl))
        bm.faces.new((b0, tl, tp, tr, b1))
        bm.faces.new((r0, tl, b0))
        bm.faces.new((r1, b1, tr))
    return lead


def build_arm(mat, side):
    bm, cl, uv = new_bm()
    lead = wing_panel(bm, span=3.1, chord_root=2.15, chord_tip=1.85, sweep=0.25, thick=0.22, feather_n=8, finger_len=0.95)

    def col(p):
        x, y = abs(p.x), p.y
        chord_pos = y  # bordo de ataque ~ +0.7, fuga ~ -1.5
        if chord_pos < -0.95:
            return INK.lerp(PINK, max(0.0, min(0.3, (-chord_pos - 1.7) * 0.7)))  # secundarias negras
        return WHITE if chord_pos > -0.55 else WHITE.lerp(GREY, 0.25)

    paint(bm, cl, col)
    ob = finish("CraneArm" + side, bm, mat)
    if side == "R":
        mirror(ob)
    return ob


def build_hand(mat, side):
    bm, cl, uv = new_bm()
    wing_panel(bm, span=3.5, chord_root=1.85, chord_tip=0.55, sweep=0.9, thick=0.16, feather_n=7, finger_len=1.25, fingers=True)

    def col(p):
        base = WHITE
        # primarias brancas com as pontas em rosa sakura bem suave
        tipness = max(0.0, min(1.0, (abs(p.x) - 2.4) / 1.6)) * max(0.0, min(1.0, (-p.y - 0.6) / 1.2))
        if p.y < -1.0:
            base = WHITE.lerp(CREAM, 0.3)
        return base.lerp(PINK, 0.55 * tipness)

    paint(bm, cl, col)
    ob = finish("CraneHand" + side, bm, mat)
    if side == "R":
        mirror(ob)
    return ob


def mirror(ob):
    me = ob.data
    for v in me.vertices:
        v.co.x = -v.co.x
    me.flip_normals()
    me.update()


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = make_mat("CraneMat", (1, 1, 1), rough=0.6)
    objs = [build_body(mat), build_arm(mat, "L"), build_hand(mat, "L"), build_arm(mat, "R"), build_hand(mat, "R")]
    for o in objs:
        bpy.context.view_layer.objects.active = o
    entries = [encode_mesh_to_b64(o) for o in objs]
    lines = ["-- Auto-generated by tools/blender/build_crane.py (Blender 5.3). Grou articulado.", "return {"]
    for e in entries:
        lines.append(f'  ["{e["name"]}"] = {{')
        lines.append(f'    verts = {e["verts"]},')
        lines.append(f'    tris = {e["tris"]},')
        lines.append(f'    center = Vector3.new({e["center"][0]:.4f}, {e["center"][1]:.4f}, {e["center"][2]:.4f}),')
        lines.append(f'    size = Vector3.new({e["span"][0]:.4f}, {e["span"][1]:.4f}, {e["span"][2]:.4f}),')
        lines.append("    data = [[")
        lines.append(e["b64"])
        lines.append("    ]],")
        lines.append("  },")
    lines.append("}")
    LUAU.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("WROTE", LUAU, [(e["name"], e["verts"], e["tris"]) for e in entries])

    # prova visual (EEVEE): ave montada com as asas abertas
    body, armL, handL, armR, handR = objs
    armL.location = Vector((0.55, 0.65, 0.35))
    handL.location = armL.location + Vector((3.1, -0.25, 0))
    armR.location = Vector((-0.55, 0.65, 0.35))
    handR.location = armR.location + Vector((-3.1, -0.25, 0))
    world = bpy.data.worlds.new("W")
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.62, 0.8, 1)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", type="SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(40), 0, math.radians(30))
    bpy.context.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    cam.location = Vector((7, -9, 9))
    cam.rotation_euler = (Vector((0, 0.5, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 900
    sc.render.resolution_y = 600
    RENDER.parent.mkdir(parents=True, exist_ok=True)
    sc.render.filepath = str(RENDER)
    bpy.ops.render.render(write_still=True)
    print("DONE CRANE")


if __name__ == "__main__":
    main()
