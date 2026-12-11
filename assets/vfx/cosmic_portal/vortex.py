# Gera texturas autorais do portal cosmico (vortice espiral) com numpy e salva PNG pelo Blender.
import bpy, numpy as np, sys, os

out_dir = sys.argv[sys.argv.index("--") + 1]
N = 512
rng = np.random.default_rng(7)
ys, xs = np.mgrid[0:N, 0:N].astype(np.float32)
u = (xs + 0.5) / N * 2 - 1
v = (ys + 0.5) / N * 2 - 1
r = np.sqrt(u * u + v * v) + 1e-6
th = np.arctan2(v, u)


def value_noise(scale, seed):
    g = np.random.default_rng(seed).random((scale + 3, scale + 3)).astype(np.float32)
    x = (xs / N) * scale
    y = (ys / N) * scale
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = x - x0; fy = y - y0
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    a = g[y0, x0]; b = g[y0, x0 + 1]; c = g[y0 + 1, x0]; d = g[y0 + 1, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(seed, oct=5, base=4):
    s = np.zeros_like(u); amp = 0.5; tot = 0
    for i in range(oct):
        s += value_noise(base * (2 ** i), seed + i) * amp
        tot += amp; amp *= 0.5
    return s / tot


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def lerp3(a, b, t):
    return a[None, None, :] * (1 - t[..., None]) + b[None, None, :] * t[..., None]


def save(name, rgb, alpha):
    img = bpy.data.images.new(name, N, N, alpha=True)
    px = np.zeros((N, N, 4), np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)
    px[..., 3] = np.clip(alpha, 0, 1)
    img.pixels = px[::-1].ravel()
    img.filepath_raw = os.path.join(out_dir, name + ".png")
    img.file_format = "PNG"
    img.save()


n1 = fbm(11, 5, 4)
n2 = fbm(23, 4, 8)
# A) bracos espirais largos (corpo do vortice)
twist = 3.4
arms = 4
ph = th * arms + np.log(r) * twist * arms
warp = (n1 - 0.5) * 2.2
band = (0.5 + 0.5 * np.cos(ph + warp)) ** 1.5
ph5 = th * 6 + np.log(r) * twist * 5.2
band2 = (0.5 + 0.5 * np.cos(ph5 + warp * 1.6 + 1.3)) ** 2.4
band = np.maximum(band, band2 * 0.75)
fil = 0.5 + 0.5 * np.cos(ph * 4 + warp * 3.0 + n2 * 7)  # filamentos finos dentro dos bracos
dens = band * (0.5 + 0.5 * fil) * (0.65 + 0.7 * n2)
inner = smooth(0.17, 0.30, r)
outer = 1 - smooth(0.62, 0.98, r)
a_body = dens * inner * outer
# cor por raio: borda interna branca-rosada quente, meio magenta/violeta, fora roxo profundo
white = np.array([1.0, 0.93, 1.0]); pink = np.array([1.0, 0.45, 0.85]); vio = np.array([0.62, 0.28, 1.0]); deep = np.array([0.28, 0.10, 0.62])
t1 = smooth(0.2, 0.36, r)
col = lerp3(white, pink, t1)
c2 = lerp3(pink, vio, smooth(0.32, 0.55, r))
c3 = lerp3(vio, deep, smooth(0.5, 0.85, r))
rgb = np.where((r < 0.36)[..., None], col, np.where((r < 0.55)[..., None], c2, c3))
# brilho extra nos filamentos (bordas iluminadas)
rgb = rgb * (0.75 + 0.6 * fil[..., None] * band[..., None])
# anel quente do horizonte de eventos
ring = np.exp(-((r - 0.215) / 0.035) ** 2)
rgb = rgb + ring[..., None] * np.array([1.0, 0.75, 1.0])[None, None, :] * 0.9
a_body = np.clip(a_body + ring * 0.95, 0, 1)
save("CosmicVortexA", rgb, a_body)

# B) camada fina: estrias rapidas + estrelas (gira ao contrario para dar profundidade)
ph2 = th * 7 + np.log(r) * 5.5 * 2 + (n2 - 0.5) * 3
str_ = (0.5 + 0.5 * np.cos(ph2)) ** 6
a_str = str_ * smooth(0.2, 0.4, r) * (1 - smooth(0.55, 1.0, r)) * 0.8
stars = np.zeros_like(u)
for _ in range(220):
    cx, cy = rng.uniform(-1, 1, 2)
    rr = np.hypot(cx, cy)
    if rr < 0.25 or rr > 0.98:
        continue
    s = rng.uniform(0.004, 0.011)
    stars += np.exp(-(((u - cx) ** 2 + (v - cy) ** 2) / (s * s))) * rng.uniform(0.5, 1.0)
a_b = np.clip(a_str + stars, 0, 1)
rgbB = lerp3(np.array([1.0, 0.8, 1.0]), np.array([0.7, 0.55, 1.0]), smooth(0.25, 0.9, r))
rgbB = np.where((stars > a_str)[..., None], np.ones_like(rgbB), rgbB)
save("CosmicVortexB", rgbB, a_b)

# C) disco do vazio: preto com borda suave (fundo do portal, LightEmission 0)
a_void = 1 - smooth(0.82, 1.0, r)
save("CosmicVoid", np.zeros((N, N, 3)) + np.array([0.02, 0.0, 0.05])[None, None, :], a_void)
print("OK")
