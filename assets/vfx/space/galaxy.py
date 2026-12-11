# Galaxias espirais autorais para o fundo do espaco da Ultimate (bracos logaritmicos, faixas de poeira, nucleo
# amarelado, bracos azulados com regioes HII rosadas e aglomerados).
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



def galaxy(name, N, arms, pitch, tilt, seed, warm):
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    u = (x + 0.5) / N * 2 - 1
    v = (y + 0.5) / N * 2 - 1
    # inclinacao: o disco e visto de lado (achatado em v)
    vv = v / tilt
    r = np.sqrt(u * u + vv * vv)
    th = np.arctan2(vv, u)
    lr = np.log(np.maximum(r, 1e-4))
    # bracos espirais logaritmicos
    phase = arms * (th - lr / math.tan(pitch))
    p3 = np.stack([u * 6, vv * 6, np.full_like(u, seed * 0.37)], -1)
    turb = fbm3(p3, seed, 5)
    armv = (0.5 + 0.5 * np.cos(phase + turb * 3.2)) ** 1.7
    disk = np.exp(-r / 0.36) * (1 - smooth(0.75, 1.0, r))
    bulge = np.exp(-(r / 0.07) ** 2) * 0.9 + np.exp(-r / 0.11) * 0.35
    fine = fbm3(np.stack([u * 22, vv * 22, np.full_like(u, seed * 1.3)], -1), seed + 9, 4)
    arm_int = disk * (0.3 + 1.2 * armv * (0.35 + 1.1 * fine))
    # faixas de poeira do lado interno dos bracos
    dust = (0.5 + 0.5 * np.cos(phase + 0.9 + turb * 2.4)) ** 6 * smooth(0.06, 0.2, r) * (1 - smooth(0.6, 0.95, r))
    dust = dust * (0.6 + 0.6 * fine)
    col_core = np.array(warm, np.float32) * np.array([1.0, 0.92, 0.7], np.float32)
    col_arm = np.array([0.62, 0.74, 1.0], np.float32)
    col_hii = np.array([1.0, 0.45, 0.72], np.float32)
    rgb = col_arm[None, None] * arm_int[..., None]
    rgb = rgb + col_core[None, None] * bulge[..., None]
    # regioes HII e aglomerados ao longo dos bracos
    blobs = smooth(0.62, 0.78, fbm3(np.stack([u * 40, vv * 40, np.full_like(u, seed * 2.1)], -1), seed + 21, 3)) * armv * disk
    rgb = rgb + col_hii[None, None] * blobs[..., None] * 1.4
    stars = (hash3(x.astype(np.int64), y.astype(np.int64), np.full(x.shape, seed, np.int64), seed) > 0.993) * (0.3 + armv) * disk * 2.2
    rgb = rgb + stars[..., None]
    rgb = rgb * (1 - 0.75 * dust)[..., None]
    lum = rgb.max(-1)
    edge = 1 - smooth(0.7, 1.0, np.sqrt(u * u + v * v))
    rgb = 1 - np.exp(-rgb * 1.25)
    alpha = np.clip(lum * 1.4, 0, 1) * edge
    save(name, rgb, alpha)


galaxy("Ult_GalaxyA", 1024, 2, math.radians(16), 1.0, 7, [1.0, 0.86, 0.62])
galaxy("Ult_GalaxyB", 1024, 2, math.radians(22), 0.42, 13, [1.0, 0.8, 0.7])
