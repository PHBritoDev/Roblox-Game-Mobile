# Sol autoral da Ultimate (referencia: fotos reais do Sol em cores quentes): superficie de plasma com granulacao,
# filamentos escuros, manchas e limbo brilhante (2 quadros para "ferver") + coroa de linguas de fogo e proeminencias.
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



def palette(t):
    stops = [(0.0, (0.28, 0.03, 0.0)), (0.3, (0.75, 0.16, 0.0)), (0.55, (1.0, 0.45, 0.03)), (0.75, (1.0, 0.72, 0.16)),
             (0.9, (1.0, 0.9, 0.5)), (1.0, (1.0, 0.98, 0.85))]
    out = np.zeros(t.shape + (3,), np.float32)
    for i in range(len(stops) - 1):
        a, ca = stops[i]
        b, cb = stops[i + 1]
        k = np.clip((t - a) / (b - a), 0, 1)[..., None]
        m = ((t >= a) & (t <= b))[..., None]
        out = np.where(m, np.array(ca) * (1 - k) + np.array(cb) * k, out)
    return out


def surface(name, N, seed):
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    u = (x + 0.5) / N * 2 - 1
    v = -((y + 0.5) / N * 2 - 1)
    RD = 0.92
    r = np.sqrt(u * u + v * v) / RD
    z = np.sqrt(np.clip(1 - r * r, 0, 1))
    p = np.stack([u / RD, v / RD, z], -1)
    warp = np.stack([fbm3(p * 2.2 + 3.1, seed, 4), fbm3(p * 2.2 + 7.7, seed + 1, 4), fbm3(p * 2.2 + 1.3, seed + 2, 4)], -1)
    q = p * 3.4 + warp * 2.0
    plasma = fbm3(q, seed + 3, 6)
    gran = fbm3(p * 26 + warp, seed + 4, 3)
    ridge = 1 - np.abs(2 * fbm3(p * 7 + warp * 1.5, seed + 5, 5) - 1)
    veins = smooth(0.78, 0.96, ridge)
    t = 0.15 + (plasma - 0.3) * 1.5 + (gran - 0.5) * 0.35
    t = t - veins * 0.35
    spots = smooth(0.7, 0.8, fbm3(p * 3.5, seed + 9, 4))
    t = t - spots * 0.6
    limb = smooth(0.55, 1.0, r)
    t = t * (1 - 0.2 * limb) + smooth(0.9, 1.0, r) * 0.3
    rgb = palette(np.clip(t + 0.32, 0, 1))
    alpha = 1 - smooth(0.985, 1.0, r)
    save(name, rgb, alpha)


def corona(name, N, seed):
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    u = (x + 0.5) / N * 2 - 1
    v = -((y + 0.5) / N * 2 - 1)
    RD = 0.42
    r = np.sqrt(u * u + v * v)
    th = np.arctan2(v, u)
    d = np.maximum(r - RD, 0)
    c3 = np.stack([np.cos(th) * 7, np.sin(th) * 7, d * 9], -1)
    n = fbm3(c3, seed, 5)
    n2 = fbm3(np.stack([np.cos(th) * 18, np.sin(th) * 18, d * 22], -1), seed + 1, 4)
    L = 0.025 + 0.2 * smooth(0.35, 0.8, n) ** 1.5 + 0.03 * n2
    flame = np.exp(-d / L) * (0.55 + 0.7 * n2)
    rim = np.exp(-((r - RD) / 0.01) ** 2) * 0.8
    glow = np.exp(-d / 0.12) * 0.3
    # proeminencias: arcos de plasma apoiados no limbo
    prom = np.zeros_like(r)
    rng = np.random.default_rng(seed)
    for _ in range(4):
        a = rng.uniform(0, 2 * math.pi)
        rr = rng.uniform(0.05, 0.1)
        cx, cy = math.cos(a) * RD, math.sin(a) * RD
        dist = np.abs(np.sqrt((u - cx) ** 2 + (v - cy) ** 2) - rr)
        outer = (u * math.cos(a) + v * math.sin(a)) > RD * 0.99
        thick = 0.008 + 0.01 * n2
        prom = prom + np.exp(-(dist / thick) ** 2) * outer
    inten = flame + rim + glow + prom * 1.1
    inten = inten * smooth(RD * 0.94, RD * 1.0, r)
    t = np.clip(1 - d / 0.35, 0, 1)
    rgb = palette(np.clip(0.3 + 0.52 * t ** 1.5 + rim * 0.15, 0, 1)) * np.clip(0.4 + inten, 0, 1.2)[..., None]
    alpha = np.clip(inten, 0, 1) * (1 - smooth(0.85, 1.0, r))
    save(name, np.clip(rgb, 0, 1), alpha)


surface("Ult_SunSurfaceA", 1024, 31)
surface("Ult_SunSurfaceB", 1024, 57)
corona("Ult_SunCorona", 1024, 77)
