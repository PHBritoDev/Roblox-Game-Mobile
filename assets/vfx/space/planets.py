# Texturas autorais equiretangulares (2:1) para os planetas da Ultimate + aneis de Saturno + disco de acrecao.
import bpy, numpy as np, sys, os

out_dir = sys.argv[sys.argv.index("--") + 1]
W2, H2 = 1024, 512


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


def fbm3(p, seed, oct=5, lac=2.0, gain=0.5):
    s = 0; a = 0.5; t = 0
    for o in range(oct):
        s = s + vnoise3(p * (lac ** o), seed + o) * a
        t += a; a *= gain
    return s / t


# direcoes por pixel do mapa equiretangular
ys, xs = np.mgrid[0:H2, 0:W2].astype(np.float32)
lon = (xs + 0.5) / W2 * 2 * np.pi
lat = (0.5 - (ys + 0.5) / H2) * np.pi
D = np.stack([np.cos(lat) * np.cos(lon), np.sin(lat), np.cos(lat) * np.sin(lon)], -1)


def lerp(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------- Lua realista: mares escuros, terras altas claras, milhares de crateras, raios ----------------
rng = np.random.default_rng(5)
mare = fbm3(D * 1.3 + 3, 11, 5)
mareM = smooth(0.47, 0.58, mare)
high = fbm3(D * 9 + 1, 21, 5)
base = 0.72 + 0.18 * (high - 0.5)
alb = base * (1 - 0.55 * mareM)
shade = np.zeros_like(alb)
rays = np.zeros_like(alb)
for k in range(1800):
    z = rng.uniform(-1, 1); th = rng.uniform(0, 2 * np.pi); rr = np.sqrt(1 - z * z)
    c = np.array([rr * np.cos(th), z, rr * np.sin(th)])
    r = (rng.pareto(2.2) + 1) * 0.008
    r = min(r, 0.22)
    latc = np.arcsin(z)
    span = 1.6 * r if not (r > 0.05) else 6 * r
    r0 = int(max(0, (0.5 - (latc + span) / np.pi) * H2 - 1)); r1 = int(min(H2, (0.5 - (latc - span) / np.pi) * H2 + 2))
    Ds = D[r0:r1]
    dr = np.arccos(np.clip(Ds @ c, -1, 1))
    d = dr / r
    m = d < 1.6
    sub = shade[r0:r1]
    bowl = np.where(d < 1, -(1 - d ** 2) * 0.35, 0)
    rim = np.where((d > 0.85) & (d < 1.35), (1 - np.abs(d - 1.08) / 0.27) * 0.25, 0)
    sub += (bowl + rim) * m
    if r > 0.09 and rng.random() < 0.12:
        # crateras jovens com raios claros
        ang = np.arctan2(Ds[..., 2] - c[2], Ds[..., 0] - c[0])
        ray = (np.cos(ang * rng.integers(9, 15) + rng.uniform(0, 6)) ** 8) * np.exp(-dr / (r * 4)) * (dr > r)
        rays[r0:r1] += ray * 0.12
# relevo iluminado de lado (da volume as crateras na textura)
gx = np.gradient(shade, axis=1)
gy = np.gradient(shade, axis=0)
relief = (gx * 0.7 - gy * 0.7) * 6
val = np.clip(alb + shade * 0.18 + relief * 0.25 + rays, 0, 1)
moon = np.stack([val * 0.98, val * 0.98, val * 1.02], -1)
save("Planet_Moon", moon)

# ---------------- Terra: oceanos, continentes, gelo e nuvens ----------------
land = fbm3(D * 2.2 + 13, 41, 6)
landm = smooth(0.50, 0.56, land)
latA = np.abs(D[..., 1])
ice = smooth(0.80, 0.86, latA + (fbm3(D * 5, 3, 3) - 0.5) * 0.08)
desert = smooth(0.55, 0.7, fbm3(D * 3 + 9, 51, 4)) * smooth(0.1, 0.25, 1 - np.abs(latA - 0.35) * 3)
ocean = lerp(np.array([0.02, 0.09, 0.28]), np.array([0.05, 0.22, 0.45]), fbm3(D * 6 + 3, 5, 3))
green = lerp(np.array([0.10, 0.28, 0.09]), np.array([0.25, 0.36, 0.15]), fbm3(D * 8 + 2, 7, 3))
landc = lerp(green, np.array([0.62, 0.50, 0.32]), desert)
col = lerp(ocean, landc, landm)
col = lerp(col, np.array([0.93, 0.95, 0.98]), ice)
cl = fbm3(D * 3.2 + 200, 77, 6)
cl2 = fbm3(D * 9 + 50, 78, 4)
clouds = smooth(0.52, 0.68, cl * 0.75 + cl2 * 0.35)
col = lerp(col, np.array([1, 1, 1]), clouds * 0.9)
save("Planet_Earth", col)

# ---------------- Jupiter: faixas turbulentas e Grande Mancha ----------------
y = D[..., 1]
turb = fbm3(D * np.array([2, 8, 2]) + 4, 61, 5)
band = np.sin((y * 9 + (turb - 0.5) * 1.6) * np.pi)
c1 = np.array([0.86, 0.78, 0.66]); c2 = np.array([0.66, 0.46, 0.32]); c3 = np.array([0.95, 0.92, 0.85])
jc = lerp(c2, c1, band * 0.5 + 0.5)
jc = lerp(jc, c3, smooth(0.6, 0.9, fbm3(D * np.array([3, 16, 3]) + 9, 62, 4)) * 0.5)
spot_c = np.array([np.cos(-0.38) * np.cos(2.0), np.sin(-0.38), np.cos(-0.38) * np.sin(2.0)])
sd = np.arccos(np.clip(D @ spot_c, -1, 1))
sm = np.exp(-((sd / 0.17) ** 2) * np.where(np.abs(D[..., 1] - spot_c[1]) < 0.06, 1, 2.6))
jc = lerp(jc, np.array([0.78, 0.36, 0.22]), np.clip(sm, 0, 1) * 0.9)
save("Planet_Jupiter", jc)

# ---------------- Saturno: faixas suaves ----------------
st = fbm3(D * np.array([2, 10, 2]) + 7, 71, 4)
sb = np.sin((y * 7 + (st - 0.5) * 0.6) * np.pi) * 0.5 + 0.5
sc = lerp(np.array([0.78, 0.68, 0.48]), np.array([0.93, 0.86, 0.66]), sb)
save("Planet_Saturn", sc)

# ---------------- Marte: ferrugem com regioes escuras e calota polar ----------------
mr = fbm3(D * 2.5 + 31, 81, 6)
mc = lerp(np.array([0.72, 0.34, 0.18]), np.array([0.42, 0.20, 0.12]), smooth(0.48, 0.62, mr))
mc = lerp(mc, np.array([0.9, 0.62, 0.42]), smooth(0.6, 0.75, fbm3(D * 6 + 2, 82, 4)) * 0.5)
mc = lerp(mc, np.array([0.95, 0.95, 0.97]), smooth(0.88, 0.93, latA))
save("Planet_Mars", mc)

# ---------------- Venus: nuvens amarelas densas ----------------
vn = fbm3(D * np.array([3, 6, 3]) + 17, 91, 6)
vc = lerp(np.array([0.82, 0.66, 0.38]), np.array([0.97, 0.9, 0.7]), vn)
save("Planet_Venus", vc)

# ---------------- Netuno: azul profundo com faixas ----------------
nt = fbm3(D * np.array([2, 9, 2]) + 27, 101, 4)
nb = np.sin((y * 6 + (nt - 0.5) * 0.8) * np.pi) * 0.5 + 0.5
nc = lerp(np.array([0.12, 0.26, 0.62]), np.array([0.28, 0.48, 0.86]), nb)
save("Planet_Neptune", nc)

# ---------------- aneis de Saturno (quadrado, anel com alpha) ----------------
N = 1024
ys2, xs2 = np.mgrid[0:N, 0:N].astype(np.float32)
x = (xs2 + 0.5) / N * 2 - 1
yy = (ys2 + 0.5) / N * 2 - 1
r = np.sqrt(x * x + yy * yy)
rr = (r - 0.48) / 0.52
inside = (rr > 0) & (rr < 1)
rq = np.clip(rr, 0, 1)
bands = 0.55 + 0.45 * np.sin(rq * 140) * np.sin(rq * 37 + 1) + 0.3 * np.sin(rq * 410)
gap = 1 - np.exp(-((rq - 0.62) / 0.025) ** 2) * 0.95 - np.exp(-((rq - 0.86) / 0.01) ** 2) * 0.7
alpha = np.clip(bands * gap, 0, 1) * inside * smooth(0, 0.06, rq) * (1 - smooth(0.94, 1, rq)) * 0.95
rc = np.stack([0.9 - rq * 0.15, 0.82 - rq * 0.18, 0.66 - rq * 0.2], -1)
save("Saturn_Rings", rc, alpha)

# ---------------- disco de acrecao (branco, estrias concentricas finas) ----------------
ang = np.arctan2(yy, x)
rd = (r - 0.28) / 0.72
ind = (rd > 0) & (rd < 1)
rdq = np.clip(rd, 0, 1)
fil = fbm3(np.stack([np.cos(ang) * 1.6, np.sin(ang) * 1.6, rdq * 70], -1), 111, 5)
fil2 = fbm3(np.stack([np.cos(ang) * 4, np.sin(ang) * 4, rdq * 180], -1), 131, 3)
streak = smooth(0.35, 0.75, fil * 0.7 + fil2 * 0.4)
bright = (1 - rdq) ** 1.8 * 1.4 + 0.05
rim_in = np.exp(-((rdq - 0.012) / 0.012) ** 2) * 1.2
a2 = np.clip((0.25 + 0.95 * streak) * bright + rim_in, 0, 1) * ind * (1 - smooth(0.75, 1, rdq))
dc = np.stack([np.ones_like(r), np.ones_like(r) * 0.97, np.ones_like(r) * 0.94], -1)
save("Accretion_Disk", dc, a2)
print("OK")
