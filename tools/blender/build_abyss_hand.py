# Mao do "Abismo" (identidade Anti-Spiral): antebraco + mao com dedos longos e finos, feita com metaballs (uniao
# organica das articulacoes), armadura de 17 ossos e casco invertido (contorno branco irregular).
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix, noise
out = sys.argv[sys.argv.index("--") + 1]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
sc = bpy.context.scene

def V(x, y, z=0.0):
    return Vector((x, y, z))

# ---------------- esqueleto (metros; dedos apontam +Y, palma voltada para -Z) ----------------
J = {}
J["elbow"] = V(0.0, -2.7, 0.02)
J["wrist"] = V(0.0, 0.0, 0.0)
def chain(name, base, dir_deg, lens, droop=7.0, tilt=0.0):
    a = math.radians(dir_deg)
    d = Vector((math.sin(a), math.cos(a), 0.0))
    p = base.copy()
    pts = [p.copy()]
    curl = 0.0
    for i, L in enumerate(lens):
        curl += math.radians(droop)
        dd = (d * math.cos(curl) + Vector((0, 0, -1)) * math.sin(curl)).normalized()
        p = p + dd * L
        pts.append(p.copy())
    J[name] = pts
chain("index", V(0.27, 0.92, -0.01), 7, [0.56, 0.37, 0.29])
chain("middle", V(0.09, 0.98, -0.01), 1, [0.63, 0.41, 0.31])
chain("ring", V(-0.09, 0.94, -0.01), -5, [0.59, 0.38, 0.29])
chain("pinky", V(-0.25, 0.84, -0.01), -12, [0.46, 0.30, 0.25])
# polegar: sai da base da palma para o lado e para a frente da palma
th = [V(0.22, 0.16, -0.07)]
d = Vector((0.55, 0.78, -0.30)).normalized()
for L, bend in ((0.36, 0), (0.29, 12), (0.23, 12)):
    b = math.radians(bend)
    d = (d * math.cos(b) + Vector((-0.35, 0.6, -0.25)).normalized() * math.sin(b)).normalized()
    th.append(th[-1] + d * L)
J["thumb"] = th

# ---------------- metaballs ----------------
mb = bpy.data.metaballs.new("HandMB")
mb.resolution = 0.016
mb.render_resolution = 0.016
mb.threshold = 0.6
mbo = bpy.data.objects.new("HandMB", mb)
sc.collection.objects.link(mbo)

def capsule(a, b, r, stiff=2.0):
    e = mb.elements.new()
    e.type = "CAPSULE"
    mid = (a + b) / 2
    e.co = mid
    ax = (b - a)
    L = ax.length
    e.size_x = max(L / 2, 0.001)
    e.radius = r
    e.stiffness = stiff
    q = Vector((1, 0, 0)).rotation_difference(ax.normalized())
    e.rotation = q
    return e

def ellip(c, sx, sy, sz, r, rot=None, stiff=2.0):
    e = mb.elements.new()
    e.type = "ELLIPSOID"
    e.co = c
    e.size_x, e.size_y, e.size_z = sx, sy, sz
    e.radius = r
    e.stiffness = stiff
    if rot:
        e.rotation = rot
    return e

# antebraco: afina do cotovelo ao pulso (varias capsulas)
segs = 14
for i in range(segs):
    t0, t1 = i / segs, min(1.0, (i + 2.5) / segs)
    a = J["elbow"].lerp(J["wrist"], t0)
    b = J["elbow"].lerp(J["wrist"], t1)
    tm = (t0 + t1) / 2
    r = 0.25 * (1 - tm) + 0.15 * tm
    e = capsule(a, b, r, 1.3)
# pulso achatado
ellip(V(0, 0.05, 0), 0.9, 0.5, 0.45, 0.24, None, 2.0)
# palma: placa achatada (varios elipsoides) + ossos dos metacarpos
ellip(V(0.0, 0.40, 0.0), 1.3, 1.45, 0.42, 0.3, None, 2.2)
ellip(V(0.01, 0.74, -0.005), 1.45, 0.85, 0.38, 0.28, None, 2.0)
for f in ("index", "middle", "ring", "pinky"):
    capsule(V(J[f][0].x * 0.55, 0.1, 0), J[f][0], 0.075, 1.5)
ellip(V(0.17, 0.25, -0.05), 0.7, 0.9, 0.55, 0.16, None, 1.6)  # monte do polegar
# dedos: tres falanges afinando, articulacoes levemente marcadas
for f, (r0, r1, r2, r3) in {"index": (0.076, 0.066, 0.057, 0.043), "middle": (0.078, 0.068, 0.058, 0.044),
                            "ring": (0.074, 0.064, 0.055, 0.041), "pinky": (0.064, 0.055, 0.047, 0.036)}.items():
    P = J[f]
    rs = (r0, r1, r2, r3)
    for i in range(3):
        # duas capsulas por falange para afinar suavemente
        m = P[i].lerp(P[i + 1], 0.5)
        capsule(P[i], m, rs[i], 2.0)
        capsule(m, P[i + 1], (rs[i] + rs[i + 1]) * 0.5 * 0.97, 2.0)
    # ponta alongada
    tip = P[3] + (P[3] - P[2]).normalized() * 0.05
    capsule(P[3], tip, rs[3] * 0.85, 2.0)
P = J["thumb"]
for i, r in enumerate((0.1, 0.078, 0.062)):
    m = P[i].lerp(P[i + 1], 0.5)
    capsule(P[i], m, r, 1.8)
    capsule(m, P[i + 1], r * 0.92, 1.8)
capsule(P[3], P[3] + (P[3] - P[2]).normalized() * 0.04, 0.04, 2.0)

# converte para malha
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
mbe = mbo.evaluated_get(dg)
me = bpy.data.meshes.new_from_object(mbe)
hand = bpy.data.objects.new("AbyssHand", me)
sc.collection.objects.link(hand)
bpy.data.objects.remove(mbo, do_unlink=True)
bpy.context.view_layer.objects.active = hand
hand.select_set(True)
# limpa e reduz (silhueta lisa, ~7k triangulos)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.002)
bpy.ops.object.mode_set(mode="OBJECT")
sm = hand.modifiers.new("Smooth", "SMOOTH")
sm.iterations = 4
sm.factor = 0.5
bpy.ops.object.modifier_apply(modifier="Smooth")
dec = hand.modifiers.new("Dec", "DECIMATE")
dec.ratio = min(1.0, 3600 / max(1, len(me.polygons)))
bpy.ops.object.modifier_apply(modifier="Dec")
bpy.ops.object.shade_smooth()
print("TRIS", sum(len(p.vertices) - 2 for p in hand.data.polygons), "VERTS", len(hand.data.vertices))

# ---------------- armadura ----------------
arm = bpy.data.armatures.new("AbyssRig")
ao = bpy.data.objects.new("AbyssRig", arm)
sc.collection.objects.link(ao)
bpy.context.view_layer.objects.active = ao
bpy.ops.object.mode_set(mode="EDIT")
def bone(name, h, t, parent=None):
    b = arm.edit_bones.new(name)
    b.head, b.tail = h, t
    b.roll = 0
    if parent:
        b.parent = arm.edit_bones[parent]
        b.use_connect = False
    return b
bone("Forearm", J["elbow"], J["wrist"] + V(0, -0.15, 0))
bone("Wrist", J["wrist"] + V(0, -0.15, 0), V(0, 0.5, 0), "Forearm")
for f in ("index", "middle", "ring", "pinky", "thumb"):
    P = J[f]
    base = "Wrist"
    if f != "thumb":
        bone(f.capitalize() + "0", V(P[0].x * 0.5, 0.15, 0), P[0], "Wrist")
        base = f.capitalize() + "0"
    for i in range(3):
        bone("%s%d" % (f.capitalize(), i + 1), P[i], P[i + 1], base)
        base = "%s%d" % (f.capitalize(), i + 1)
bpy.ops.object.mode_set(mode="OBJECT")

# pesos automaticos
bpy.ops.object.select_all(action="DESELECT")
hand.select_set(True)
ao.select_set(True)
bpy.context.view_layer.objects.active = ao
bpy.ops.object.parent_set(type="ARMATURE_NAME")
segsB = [(b.name, Vector(b.head_local), Vector(b.tail_local)) for b in arm.bones]
for nm, _, _ in segsB:
    if nm not in hand.vertex_groups:
        hand.vertex_groups.new(name=nm)
for v in hand.data.vertices:
    p = v.co
    cand = []
    for nm, h, t in segsB:
        ax = t - h
        L2 = ax.length_squared
        u = max(0.0, min(1.0, (p - h).dot(ax) / L2)) if L2 > 0 else 0.0
        d = (p - (h + ax * u)).length
        cand.append((d, nm))
    cand.sort()
    best = cand[:3]
    d0 = best[0][0]
    ws = []
    for d, nm in best:
        # so mistura ossos quase tao proximos quanto o mais proximo (articulacoes)
        w = max(0.0, 1.0 - (d - d0) / 0.06) ** 2
        ws.append((w, nm))
    tot = sum(w for w, _ in ws) or 1.0
    for g in hand.vertex_groups:
        pass
    for w, nm in ws:
        if w > 0:
            hand.vertex_groups[nm].add([v.index], w / tot, "REPLACE")
print("GROUPS", len(hand.vertex_groups))

# ---------------- casco do contorno: inflado com espessura irregular, normais invertidas ----------------
hull = hand.copy()
hull.data = hand.data.copy()
hull.name = "AbyssHandHull"
hull.data.name = "AbyssHandHull"
sc.collection.objects.link(hull)
bm = bmesh.new()
bm.from_mesh(hull.data)
bm.normal_update()
for v in bm.verts:
    n = noise.noise(v.co * 9.0)
    n2 = noise.noise(v.co * 23.0 + Vector((3, 1, 7)))
    th = 0.011 + 0.010 * max(0.0, n) + 0.006 * max(0.0, n2)
    # mais fino nos dedos (raio pequeno), mais grosso no antebraco
    if v.co.y < -0.2:
        th *= 1.6
    v.co += v.normal * th
bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
bm.to_mesh(hull.data)
bm.free()
hull.data.update()

# material simples (cores sao definidas no jogo)
for o, col in ((hand, (0, 0, 0, 1)), (hull, (1, 1, 1, 1))):
    m = bpy.data.materials.new(o.name + "Mat")
    m.diffuse_color = col
    o.data.materials.clear()
    o.data.materials.append(m)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "AbyssHand.blend"))
bpy.ops.object.select_all(action="DESELECT")
for o in (ao, hand, hull):
    o.select_set(True)
bpy.context.view_layer.objects.active = ao
bpy.ops.export_scene.fbx(filepath=os.path.join(out, "AbyssHand.fbx"), use_selection=True, object_types={"ARMATURE", "MESH"},
                         add_leaf_bones=False, bake_anim=False, apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL",
                         axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE", use_armature_deform_only=True)
print("OK")
