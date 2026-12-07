import bpy, bmesh, sys, json, math
import numpy as np
from mathutils import Vector

REF = "C:/Users/Paulo henrique/OneDrive/Documentos/referencias roblox/"
OUT = "C:/Users/PAULOH~1/AppData/Local/Temp/claude/s/833336791952/scratchpad/weapons/"
# tip/butt em pixels da imagem original (y para baixo); hw = meia largura amostrada; grip = fracao do comprimento a partir do cabo
W = {
    "W_Sahur1": dict(img="swordSahur1.jpg", tip=(42, 948), butt=(978, 36), hw=95, grip=0.15, thr=0.10, tmax=0.028, k=0.5),
    "W_Sahur2": dict(img="swordSahur2.jpg", tip=(22, 964), butt=(978, 66), hw=150, grip=0.15, thr=0.07, tmax=0.03, k=0.5),
    "W_Magma": dict(img="swords.webp", tip=(135, 42), butt=(130, 734), hw=100, grip=0.14, thr=0.09, tmax=0.045, k=0.45),
    "W_DemonAxe": dict(img="swords.webp", tip=(456, 138), butt=(456, 730), hw=150, grip=0.14, thr=0.09, tmax=0.05, k=0.45),
    "W_VoidBlade": dict(img="swords.webp", tip=(718, 152), butt=(702, 726), hw=92, grip=0.2, thr=0.09, tmax=0.032, k=0.5),
    "W_DawnLance": dict(img="swords.webp", tip=(1052, 24), butt=(1056, 720), hw=105, grip=0.33, thr=0.11, tmax=0.03, k=0.5),
    "W_Judgment": dict(img="swords.webp", tip=(1250, 24), butt=(1254, 726), hw=95, grip=0.11, thr=0.11, tmax=0.034, k=0.5),
}
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(W)

def load(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3]  # y para baixo
    bpy.data.images.remove(im)
    return a

cache = {}
info = {}
for nm in names:
    c = W[nm]
    if c["img"] not in cache:
        cache[c["img"]] = load(REF + c["img"])
    src = cache[c["img"]]
    H0, W0 = src.shape[:2]
    tip = np.array(c["tip"], float); butt = np.array(c["butt"], float)
    ax = tip - butt; L = np.linalg.norm(ax); ax /= L
    perp = np.array([-ax[1], ax[0]])  # direita da lamina na imagem
    pad = 8
    hw = c["hw"]
    # resolucao de saida: altura <= 1024
    sc = min(1.0, 1024 / (L + 2 * pad))
    oh = int((L + 2 * pad) * sc); ow = int(2 * hw * sc)
    us = (np.arange(oh)[::-1] + 0.5) / sc - pad  # topo = ponta
    ws = (np.arange(ow) + 0.5) / sc - hw
    UU, WW = np.meshgrid(us, ws, indexing="ij")
    px = butt[0] + UU * ax[0] + WW * perp[0]
    py = butt[1] + UU * ax[1] + WW * perp[1]
    xi = np.clip(px.round().astype(int), 0, W0 - 1); yi = np.clip(py.round().astype(int), 0, H0 - 1)
    img = src[yi, xi]
    outside = (px < 0) | (px >= W0) | (py < 0) | (py >= H0)
    # fundo: mediana das bordas
    border = np.concatenate([img[0], img[-1], img[:, 0], img[:, -1]])
    bg = np.median(border, axis=0)
    dist = np.sqrt(((img - bg) ** 2).sum(-1))
    mask = (dist > c["thr"]) & ~outside
    # abertura (remove tracos finos, aneis e faiscas)
    def erode(m, r):
        o = m.copy()
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                o &= np.roll(np.roll(m, dy, 0), dx, 1)
        return o
    def dilate(m, r):
        o = m.copy()
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                o |= np.roll(np.roll(m, dy, 0), dx, 1)
        return o
    r = max(1, int(2 * sc + 0.5))
    mask = dilate(erode(mask, r), r)
    # grade
    N = 120
    cell = oh / N
    gh = N; gw = max(4, int(ow / cell))
    g = np.zeros((gh, gw), bool)
    for j in range(gh):
        for i in range(gw):
            y0, y1 = int(j * cell), int((j + 1) * cell); x0, x1 = int(i * cell), int((i + 1) * cell)
            blk = mask[y0:max(y1, y0 + 1), x0:max(x1, x0 + 1)]
            g[j, i] = blk.size > 0 and blk.mean() > 0.45
    # maior componente
    lab = -np.ones_like(g, int); best = None; cur = 0
    for j in range(gh):
        for i in range(gw):
            if g[j, i] and lab[j, i] < 0:
                st = [(j, i)]; lab[j, i] = cur; cnt = 0
                while st:
                    a, b = st.pop(); cnt += 1
                    for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        aa, bb = a + da, b + db
                        if 0 <= aa < gh and 0 <= bb < gw and g[aa, bb] and lab[aa, bb] < 0:
                            lab[aa, bb] = cur; st.append((aa, bb))
                if best is None or cnt > best[1]:
                    best = (cur, cnt)
                cur += 1
    g = lab == best[0]
    # preenche buracos internos
    ext = np.zeros_like(g)
    st = [(j, i) for j in range(gh) for i in (0, gw - 1) if not g[j, i]] + [(j, i) for i in range(gw) for j in (0, gh - 1) if not g[j, i]]
    for p in st:
        ext[p] = True
    while st:
        a, b = st.pop()
        for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            aa, bb = a + da, b + db
            if 0 <= aa < gh and 0 <= bb < gw and not g[aa, bb] and not ext[aa, bb]:
                ext[aa, bb] = True; st.append((aa, bb))
    g = ~ext
    # distancia ate a borda (BFS) -> espessura
    d = np.full(g.shape, 1e9)
    from collections import deque
    q = deque()
    for j in range(gh):
        for i in range(gw):
            if g[j, i]:
                for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    jj, ii = j + dj, i + di
                    if not (0 <= jj < gh and 0 <= ii < gw) or not g[jj, ii]:
                        d[j, i] = 0.5; q.append((j, i)); break
    while q:
        j, i = q.popleft()
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            jj, ii = j + dj, i + di
            if 0 <= jj < gh and 0 <= ii < gw and g[jj, ii] and d[jj, ii] > d[j, i] + 1:
                d[jj, ii] = d[j, i] + 1; q.append((jj, ii))
    unit = 1.0 / gh  # comprimento total = 1
    thick = np.where(g, np.minimum(c["tmax"], c["k"] * d * unit), 0)
    # malha: vertices nos cantos da grade
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    corner_t = {}
    def ct(j, i):
        vals = [thick[jj, ii] for jj in (j - 1, j) for ii in (i - 1, i) if 0 <= jj < gh and 0 <= ii < gw and g[jj, ii]]
        n_in = len(vals)
        t = (sum(vals) / max(1, n_in)) * (n_in / 4.0) ** 0.5
        return max(0.0025, t)
    VF = {}; VB = {}
    def pos(j, i):
        x = (i - gw / 2) * unit
        z = (gh - j) * unit  # topo = ponta
        return x, z
    def uvof(j, i):
        return (i * cell / ow, 1 - (j * cell) / oh)
    def vf(j, i, side):
        D = VF if side > 0 else VB
        if (j, i) not in D:
            t = corner_t.setdefault((j, i), ct(j, i))
            x, z = pos(j, i)
            D[(j, i)] = bm.verts.new((x, side * t, z))
        return D[(j, i)]
    def face(vs, uvs):
        try:
            f = bm.faces.new(vs)
        except ValueError:
            return
        for l, uv in zip(f.loops, uvs):
            l[uvl].uv = uv
    for j in range(gh):
        for i in range(gw):
            if not g[j, i]:
                continue
            cs = [(j + 1, i), (j + 1, i + 1), (j, i + 1), (j, i)]  # anti-horario visto de -Y (frente)
            face([vf(a, b, -1) for a, b in cs], [uvof(a, b) for a, b in cs])
            face([vf(a, b, 1) for a, b in cs[::-1]], [uvof(a, b) for a, b in cs[::-1]])
            for (dj, di), (c0, c1) in (((-1, 0), ((j, i), (j, i + 1))), ((1, 0), ((j + 1, i + 1), (j + 1, i))),
                                         ((0, -1), ((j + 1, i), (j, i))), ((0, 1), ((j, i + 1), (j + 1, i + 1)))):
                jj, ii = j + dj, i + di
                if not (0 <= jj < gh and 0 <= ii < gw) or not g[jj, ii]:
                    vs = [vf(*c0, -1), vf(*c1, -1), vf(*c1, 1), vf(*c0, 1)]
                    u0, u1 = uvof(*c0), uvof(*c1)
                    face(vs, [u0, u1, u1, u0])
    me = bpy.data.meshes.new(nm)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(nm, me)
    bpy.context.scene.collection.objects.link(ob)
    # textura
    timg = bpy.data.images.new(nm + "_tex", ow, oh)
    rgba = np.concatenate([img[::-1], np.ones((oh, ow, 1), np.float32)], -1)
    timg.pixels[:] = rgba.ravel()
    timg.filepath_raw = OUT + nm + ".png"; timg.file_format = 'PNG'; timg.save()
    mat = bpy.data.materials.new(nm + "_mat"); mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    tx = mat.node_tree.nodes.new("ShaderNodeTexImage"); tx.image = timg
    mat.node_tree.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6
    me.materials.append(mat)
    # reduz triangulos mantendo silhueta
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new("dec", 'DECIMATE'); m.decimate_type = 'DISSOLVE'; m.angle_limit = math.radians(4)
    bpy.ops.object.modifier_apply(modifier="dec")
    m = ob.modifiers.new("tri", 'TRIANGULATE'); bpy.ops.object.modifier_apply(modifier="tri")
    tris = len(me.polygons)
    if tris > 3500:
        m = ob.modifiers.new("dec2", 'DECIMATE'); m.ratio = 3500 / tris; bpy.ops.object.modifier_apply(modifier="dec2")
    tris = len(me.polygons)
    # exporta sozinho
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.ops.export_scene.gltf(filepath=OUT + nm + ".glb", export_format='GLB', use_selection=True, export_yup=True,
                              export_image_format='JPEG', export_jpeg_quality=90)
    zs = [v.co.z for v in me.vertices]
    ln = max(zs) - min(zs)
    zc = (max(zs) + min(zs)) / 2
    gripZ = c["grip"] * 1.0  # a partir do cabo (z=0 e o fim do cabo... aproximado pela grade)
    zmin = min(zs)
    gz = zmin + c["grip"] * ln
    info[nm] = {"tris": tris, "len": round(ln, 4), "width": round(max(v.co.x for v in me.vertices) - min(v.co.x for v in me.vertices), 4),
                "gripFrac": round((gz - zc) / ln, 4), "tex": [ow, oh]}
print("WEAPONS", json.dumps(info))
