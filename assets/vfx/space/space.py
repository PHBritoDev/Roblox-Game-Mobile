# Texturas autorais da Ultimate (espaco): skybox estrelado continuo (6 faces, via direcoes 3D) e disco da Terra.
import bpy, numpy as np, sys, os

out_dir = sys.argv[sys.argv.index("--") + 1]
F = 1024


def save(name, rgb, alpha=None):
    n = rgb.shape[0]
    img = bpy.data.images.new(name, n, n, alpha=alpha is not None)
    px = np.ones((n, n, 4), np.float32)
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


# --- skybox: Roblox Sky usa Bk/Dn/Ft/Lf/Rt/Up
ys, xs = np.mgrid[0:F, 0:F].astype(np.float32)
u = (xs + 0.5) / F * 2 - 1
v = (ys + 0.5) / F * 2 - 1
faces = {
    "Ft": lambda u, v: np.stack([u, -v, -np.ones_like(u)], -1),
    "Bk": lambda u, v: np.stack([-u, -v, np.ones_like(u)], -1),
    "Rt": lambda u, v: np.stack([np.ones_like(u), -v, u], -1),
    "Lf": lambda u, v: np.stack([-np.ones_like(u), -v, -u], -1),
    "Up": lambda u, v: np.stack([u, np.ones_like(u), v], -1),
    "Dn": lambda u, v: np.stack([u, -np.ones_like(u), -v], -1),
}
band_n = np.array([0.25, 0.9, 0.35]); band_n /= np.linalg.norm(band_n)
for name, fn in faces.items():
    d = fn(u, v)
    d = d / np.linalg.norm(d, axis=-1, keepdims=True)
    # via lactea: faixa difusa com poeira escura
    bd = (d @ band_n)
    band = np.exp(-(bd / 0.22) ** 2)
    neb = fbm3(d * 3.0 + 7, 3, 5)
    dust = fbm3(d * 6.0 + 2, 9, 4)
    mw = band * (0.35 + 0.9 * neb) * np.clip(1.2 - dust * 1.4, 0, 1)
    rgb = np.zeros(d.shape, np.float32) + np.array([0.004, 0.004, 0.012])
    rgb += mw[..., None] * np.array([0.32, 0.27, 0.36]) * 0.55
    # nebulosas coloridas suaves (violeta / azul / rosa) fora da faixa
    n2 = fbm3(d * 2.2 + 31, 17, 4)
    neb2 = np.clip((n2 - 0.55) * 3.0, 0, 1) ** 2
    hue = fbm3(d * 1.3 + 5, 23, 2)
    ncol = np.where((hue > 0.5)[..., None], np.array([0.30, 0.10, 0.45]), np.array([0.08, 0.16, 0.42]))
    rgb += neb2[..., None] * ncol * 0.35
    # estrelas (celulas 3D: continuas entre as faces)
    for scale, dens, bright, sz in ((220.0, 0.10, 0.9, 0.22), (90.0, 0.06, 1.0, 0.18), (40.0, 0.05, 1.4, 0.14)):
        p = d * scale
        ci = np.floor(p).astype(np.int64)
        hx = hash3(ci[..., 0], ci[..., 1], ci[..., 2], 101)
        has = hx < dens + mw * dens * 2.0
        off = np.stack([hash3(ci[..., 0], ci[..., 1], ci[..., 2], 7 + k) for k in range(3)], -1)
        sp = ci + 0.2 + off * 0.6
        dist = np.linalg.norm(p - sp, axis=-1)
        b = np.exp(-(dist / sz) ** 2) * has * (0.3 + 0.7 * hash3(ci[..., 0], ci[..., 1], ci[..., 2], 55)) * bright
        tint = hash3(ci[..., 0], ci[..., 1], ci[..., 2], 77)
        scol = np.where((tint < 0.15)[..., None], np.array([1.0, 0.8, 0.6]), np.where((tint > 0.85)[..., None], np.array([0.7, 0.8, 1.0]), np.array([1, 1, 1])))
        rgb += b[..., None] * scol
    save("Space_" + name, rgb)

# --- Terra (disco para billboard): continentes, nuvens, terminador e brilho atmosferico
N = 1024
ys, xs = np.mgrid[0:N, 0:N].astype(np.float32)
x = (xs + 0.5) / N * 2 - 1
y = -((ys + 0.5) / N * 2 - 1)
R = 0.86
rr = np.sqrt(x * x + y * y)
inside = rr < R
z = np.sqrt(np.clip(R * R - x * x - y * y, 0, None))
nrm = np.stack([x, y, z], -1) / R
# rotacao para variar continentes
ang = 0.7
rot = np.array([[np.cos(ang), 0, np.sin(ang)], [0, 1, 0], [-np.sin(ang), 0, np.cos(ang)]])
q = nrm @ rot.T
land = fbm3(q * 2.2 + 13, 41, 6)
landm = np.clip((land - 0.52) * 9, 0, 1)
lat = np.abs(q[..., 1])
ice = np.clip((lat - 0.82) * 10, 0, 1)
ocean = np.array([0.03, 0.16, 0.42]) * (0.7 + 0.5 * fbm3(q * 6 + 3, 5, 3))[..., None]
green = np.array([0.16, 0.36, 0.14]); brown = np.array([0.45, 0.36, 0.22])
lc = fbm3(q * 4 + 99, 61, 3)
landc = green * (1 - lc[..., None]) + brown * lc[..., None]
col = ocean * (1 - landm[..., None]) + landc * landm[..., None]
col = col * (1 - ice[..., None]) + np.array([0.92, 0.95, 1.0]) * ice[..., None]
cl = fbm3(q * 3.5 + 200, 77, 6)
clouds = np.clip((cl - 0.5) * 3.2, 0, 1)
col = col * (1 - clouds[..., None] * 0.85) + np.array([1, 1, 1]) * clouds[..., None] * 0.85
sun = np.array([-0.55, 0.35, 0.76]); sun /= np.linalg.norm(sun)
lam = np.clip(nrm @ sun, 0, 1)
night = np.clip(1 - lam * 3.5, 0, 1)
city = (np.clip((fbm3(q * 30 + 5, 3, 2) - 0.62) * 6, 0, 1) * landm * night * (1 - ice))
shade = 0.04 + 0.96 * lam ** 0.8
rgb = col * shade[..., None] + city[..., None] * np.array([1.0, 0.75, 0.4]) * 0.6
# brilho atmosferico (borda azul, mais forte no lado iluminado)
rim = np.clip(1 - nrm[..., 2], 0, 1) ** 3
rgb = rgb + rim[..., None] * np.array([0.35, 0.6, 1.0]) * (0.25 + 0.75 * lam[..., None])
alpha = inside.astype(np.float32)
halo = np.exp(-((rr - R) / 0.035) ** 2) * (rr >= R)
halo_l = np.clip((np.stack([x, y, np.zeros_like(x)], -1) / np.maximum(rr, 1e-3)[..., None]) @ sun * 0.5 + 0.6, 0, 1)
rgb = np.where(inside[..., None], rgb, np.array([0.4, 0.65, 1.0]) * np.ones_like(rgb))
alpha = np.where(inside, 1.0, halo * halo_l)
save("Space_Earth", rgb, alpha)
print("OK")
