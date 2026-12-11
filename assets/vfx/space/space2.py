# Texturas autorais da Ultimate v3: estrela com raios (personagem e supernova), buraco branco renderizado por
# ray tracing de Schwarzschild (lente gravitacional + anel de fotons + Doppler) em 4 quadros, nebulosa de
# remanescente de supernova, disco do Sol (granulacao + escurecimento do limbo), nuvens da Terra, Urano, Mercurio.
import bpy, numpy as np, sys, os, math

out_dir = sys.argv[sys.argv.index("--") + 1]


def save(name, rgb, alpha=None):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=alpha is not None)
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)
    if alpha is not None:
        px[..., 3] = np.clip(alpha, 0, 1)
    img.pixels = px[::-1].ravel()
    img.filepath_raw = os.path.join(out_dir, name + ".png")
    img.file_format = "PNG"
    img.save()


def hash3(ix, iy, iz, seed):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF).astype(np.float32) / float(0xFFFFFF)


def vnoise3(p, seed):
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * hash3(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def fbm3(p, seed, oct=5):
    s = 0; a = 0.5; t = 0
    for o in range(oct):
        s = s + vnoise3(p * (2 ** o), seed + o) * a
        t += a; a *= 0.5
    return s / t


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


# ------------------------------------------------------------------ estrela com raios (cruz + raios finos)
N = 1024
ys, xs = np.mgrid[0:N, 0:N].astype(np.float32)
x = (xs + 0.5) / N * 2 - 1
y = (ys + 0.5) / N * 2 - 1
r = np.sqrt(x * x + y * y) + 1e-6
ang = np.arctan2(y, x)
core = np.exp(-(r / 0.035) ** 2) * 1.0 + np.exp(-(r / 0.12) ** 2) * 0.55 + np.exp(-(r / 0.35) ** 1.5) * 0.18
spk = 0
for a0, L, w in ((0, 1.0, 0.010), (np.pi / 2, 1.0, 0.010), (np.pi / 4, 0.55, 0.006), (3 * np.pi / 4, 0.55, 0.006)):
    d_perp = np.abs(np.sin(ang - a0)) * r
    spk = spk + np.exp(-(d_perp / (w * (1 + r * 2))) ** 2) * np.exp(-r / (0.38 * L)) * 2.2
rng = np.random.default_rng(3)
rays = 0
for k in range(140):
    a0 = rng.uniform(0, 2 * np.pi)
    L = rng.uniform(0.15, 0.75)
    w = rng.uniform(0.0015, 0.004)
    d_perp = np.abs(np.sin(ang - a0)) * r
    front = np.cos(ang - a0) > 0
    rays = rays + np.exp(-(d_perp / w) ** 2) * np.exp(-r / (0.3 * L)) * front * rng.uniform(0.15, 0.5)
lum = np.clip(core + spk + rays, 0, 1.6)
warm = lerp(np.array([1.0, 0.98, 0.92]), np.array([1.0, 0.78, 0.38]), np.clip(r * 1.6, 0, 1))
save("Ult_Star", warm * np.clip(lum, 0, 1)[..., None] / np.maximum(np.clip(lum, 0, 1)[..., None], 1e-3), np.clip(lum, 0, 1))

# ------------------------------------------------------------------ nebulosa de remanescente (filamentos)
rr = r
p3 = np.stack([np.cos(ang) * 3, np.sin(ang) * 3, rr * 4], -1)
fil = fbm3(np.stack([np.cos(ang) * 6, np.sin(ang) * 6, rr * 10], -1), 21, 5)
ridge = 1 - np.abs(fil * 2 - 1)
ridge = ridge ** 4
shell = smooth(0.25, 0.55, rr) * (1 - smooth(0.78, 0.98, rr))
inner = np.exp(-(rr / 0.35) ** 2) * fbm3(p3 * 1.5 + 4, 33, 4)
colF = lerp(np.array([1.0, 0.45, 0.2]), np.array([1.0, 0.85, 0.5]), fbm3(p3 + 9, 44, 3))
colI = np.array([0.55, 0.75, 1.0])
rgbN = colF * (ridge * shell)[..., None] * 1.2 + colI * inner[..., None] * 0.9
aN = np.clip(ridge * shell * 1.1 + inner * 0.7, 0, 1) * (1 - smooth(0.9, 1.0, rr))
save("Ult_Nebula", np.clip(rgbN / np.maximum(aN[..., None], 1e-3) * 0.9, 0, 1), aN)

# ------------------------------------------------------------------ disco do Sol (granulacao + limbo)
R0 = 0.9
inside = r < R0
z = np.sqrt(np.clip(R0 * R0 - r * r, 0, None)) / R0
P = np.stack([x * 8, y * 8, z * 8], -1)
gran = fbm3(P, 61, 4)
cells = 1 - np.abs(fbm3(P * 2.5 + 3, 62, 3) * 2 - 1)
limb = 0.45 + 0.55 * z ** 0.55
spots = smooth(0.72, 0.78, fbm3(np.stack([x * 3, y * 3, z * 3], -1) + 11, 63, 3)) * 0.6
base = np.array([1.0, 0.82, 0.42])
hot = np.array([1.0, 0.96, 0.8])
sun = lerp(base, hot, np.clip(gran * 0.7 + cells * 0.5, 0, 1)) * (limb * (1 - spots))[..., None]
aS = inside.astype(np.float32) + (1 - inside) * np.exp(-((r - R0) / 0.04) ** 2)
save("Ult_SunDisk", sun * inside[..., None] + np.array([1.0, 0.85, 0.5]) * (1 - inside[..., None]), aS)

# ------------------------------------------------------------------ buraco branco: ray tracing de Schwarzschild (M=1, rs=2)
S = 512
ys, xs = np.mgrid[0:S, 0:S].astype(np.float64)
u_s = (xs + 0.5) / S * 2 - 1
v_s = -((ys + 0.5) / S * 2 - 1)
D = 34.0
inc = math.radians(84)  # quase de lado (como na referencia)
cam = np.array([0.0, D * math.cos(inc), -D * math.sin(inc)])
fwd = -cam / np.linalg.norm(cam)
upv = np.array([0.0, 1.0, 0.0])
right = np.cross(fwd, upv); right /= np.linalg.norm(right)
up = np.cross(right, fwd)
fov = 0.92
dirs = fwd[None, None, :] + (u_s[..., None] * right[None, None, :] + v_s[..., None] * up[None, None, :]) * fov
dirs /= np.linalg.norm(dirs, axis=-1, keepdims=True)
C = cam[None, None, :]
e1 = np.broadcast_to(C / np.linalg.norm(cam), dirs.shape).copy()
nrm = np.cross(e1, dirs)
nn = np.linalg.norm(nrm, axis=-1, keepdims=True)
nrm = nrm / np.maximum(nn, 1e-9)
e2 = np.cross(nrm, e1)
a = np.sum(dirs * e1, -1)
b2 = np.sum(dirs * e2, -1)
b2 = np.where(np.abs(b2) < 1e-6, 1e-6, b2)
u = np.full(a.shape, 1.0 / D)
du = -(1.0 / D) * (a / b2)
phi = np.zeros_like(u)
alive = np.ones(a.shape, bool)
shadow = np.zeros(a.shape, bool)
hits = []  # (mask, r, theta_disk, kdir)
prev = C[..., :] + 0 * u[..., None]
h = 0.012
RIN, ROUT = 6.0, 26.0
acc = np.zeros(a.shape + (3,))
accA = np.zeros(a.shape)
hitR = np.zeros(a.shape); hitT = np.zeros(a.shape); hitG = np.zeros(a.shape)
hitMask = np.zeros(a.shape, bool)
h2R = np.zeros(a.shape); h2T = np.zeros(a.shape); h2G = np.zeros(a.shape); h2Mask = np.zeros(a.shape, bool)
for step in range(1400):
    # RK4 em (u, du): u'' = -u + 3 u^2
    def f(u_, du_):
        return du_, -u_ + 3 * u_ * u_
    k1u, k1d = f(u, du)
    k2u, k2d = f(u + h / 2 * k1u, du + h / 2 * k1d)
    k3u, k3d = f(u + h / 2 * k2u, du + h / 2 * k2d)
    k4u, k4d = f(u + h * k3u, du + h * k3d)
    un = u + h / 6 * (k1u + 2 * k2u + 2 * k3u + k4u)
    dun = du + h / 6 * (k1d + 2 * k2d + 2 * k3d + k4d)
    phin = phi + h
    upos = np.maximum(un, 1e-6)
    pos = (np.cos(phin)[..., None] * e1 + np.sin(phin)[..., None] * e2) / upos[..., None]
    # cruzou o plano do disco (y = 0)?
    cross = alive & (np.sign(prev[..., 1]) != np.sign(pos[..., 1])) & (un > 0)
    if cross.any():
        t = prev[..., 1] / np.where(np.abs(prev[..., 1] - pos[..., 1]) < 1e-9, 1e-9, prev[..., 1] - pos[..., 1])
        pc = prev + (pos - prev) * t[..., None]
        rc = np.sqrt(pc[..., 0] ** 2 + pc[..., 2] ** 2)
        ok = cross & (rc > RIN) & (rc < ROUT)
        if ok.any():
            th = np.arctan2(pc[..., 2], pc[..., 0])
            kd = pos - prev
            kd /= np.maximum(np.linalg.norm(kd, axis=-1, keepdims=True), 1e-9)
            vdir = np.stack([-np.sin(th), np.zeros_like(th), np.cos(th)], -1)
            beta = np.sqrt(1.0 / np.maximum(rc - 2, 0.5))
            beta = np.clip(beta, 0, 0.7)
            gam = 1 / np.sqrt(1 - beta ** 2)
            cosA = np.sum(vdir * (-kd), -1)
            delta = 1 / (gam * (1 - beta * cosA))
            grav = np.sqrt(np.clip(1 - 2 / rc, 0.05, 1))
            first = ok & ~hitMask
            hitR = np.where(first, rc, hitR)
            hitT = np.where(first, th, hitT)
            hitG = np.where(first, delta * grav, hitG)
            # imagens secundarias (anel de fotons) somam por cima com menos peso
            sec = ok & hitMask & ~h2Mask
            h2R = np.where(sec, rc, h2R)
            h2T = np.where(sec, th, h2T)
            h2G = np.where(sec, delta * grav, h2G)
            h2Mask |= sec
            hitMask |= ok
    shadow |= alive & (un > 0.5)
    alive &= ~(un > 0.5) & (un > 0)
    prev = np.where(alive[..., None], pos, prev)
    u, du, phi = np.where(alive, un, u), np.where(alive, dun, du), np.where(alive, phin, phi)
    if not alive.any():
        break
sheet = np.zeros((1024, 1024, 4), np.float32)
for fidx in range(4):
    phase = fidx * (np.pi / 2) / 4  # padrao do disco tem simetria de 90 graus: 4 quadros fecham o ciclo
    thp = (hitT - phase)
    rad_ = (hitR - RIN) / (ROUT - RIN)
    streak = fbm3(np.stack([np.cos(thp * 4) * 2.2, np.sin(thp * 4) * 2.2, rad_ * 40], -1).astype(np.float32), 71, 5)
    streak2 = fbm3(np.stack([np.cos(thp * 4) * 5, np.sin(thp * 4) * 5, rad_ * 120], -1).astype(np.float32), 72, 3)
    em = (0.35 + 0.95 * smooth(0.3, 0.75, streak * 0.75 + streak2 * 0.4)) * (1 - rad_) ** 1.6 * (np.clip(hitG, 0.2, 3) ** 2.6)
    em = em * hitMask
    thp2 = (h2T - phase)
    rad2 = (h2R - RIN) / (ROUT - RIN)
    st2 = fbm3(np.stack([np.cos(thp2 * 4) * 2.2, np.sin(thp2 * 4) * 2.2, rad2 * 40], -1).astype(np.float32), 71, 4)
    em2 = (0.35 + 0.95 * smooth(0.3, 0.75, st2)) * (1 - rad2) ** 1.6 * (np.clip(h2G, 0.2, 3) ** 2.6) * h2Mask * 0.85
    em = em + em2
    col = np.stack([em * 1.0, em * 0.97, em * 0.92], -1)
    col = col / (1 + col)  # tonemap
    col = col * 1.6
    alpha = np.clip(em * 1.4, 0, 1)
    alpha = np.where(shadow & ~hitMask, 1.0, alpha)
    col = np.where((shadow & ~hitMask)[..., None], 0.0, col)
    ox, oy = (fidx % 2) * 512, (fidx // 2) * 512
    sheet[oy:oy + 512, ox:ox + 512, :3] = np.clip(col, 0, 1)
    sheet[oy:oy + 512, ox:ox + 512, 3] = np.clip(alpha, 0, 1)
save("Ult_WhiteHole", sheet[..., :3], sheet[..., 3])

# ------------------------------------------------------------------ nuvens da Terra (equiretangular com alpha), Urano, Mercurio
W2, H2 = 1024, 512
ys, xs = np.mgrid[0:H2, 0:W2].astype(np.float32)
lon = (xs + 0.5) / W2 * 2 * np.pi
lat = (0.5 - (ys + 0.5) / H2) * np.pi
Dd = np.stack([np.cos(lat) * np.cos(lon), np.sin(lat), np.cos(lat) * np.sin(lon)], -1)
cl = fbm3(Dd * 3.0 + 300, 177, 6)
cl2 = fbm3(Dd * np.array([3, 9, 3]) * 2 + 40, 178, 4)
aC = smooth(0.5, 0.66, cl * 0.7 + cl2 * 0.4)
save("Ult_EarthClouds", np.ones((H2, W2, 3)), aC * 0.95)
yv = Dd[..., 1]
un_ = fbm3(Dd * np.array([2, 7, 2]) + 5, 191, 3)
ur = lerp(np.array([0.62, 0.86, 0.9]), np.array([0.72, 0.92, 0.95]), np.sin((yv * 5 + un_ * 0.5) * np.pi) * 0.5 + 0.5)
save("Ult_Uranus", ur)
mm = fbm3(Dd * 6 + 1, 201, 5)
mer = lerp(np.array([0.45, 0.43, 0.42]), np.array([0.66, 0.63, 0.6]), mm)
save("Ult_Mercury", mer)
print("OK")
