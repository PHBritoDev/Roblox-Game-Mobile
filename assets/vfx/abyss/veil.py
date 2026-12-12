# Veu do abismo: mancha de nebulosa escura (quase opaca no centro) que vaza em volta da ruptura; esconde o que fica
# atras da fenda quando vista de lado.
import bpy, numpy as np, sys, os, math
out = sys.argv[sys.argv.index("--") + 1]
N = 512
rng = np.random.default_rng(5)
y, x = np.mgrid[0:N, 0:N].astype(np.float32)
u = (x + 0.5) / N * 2 - 1; v = (y + 0.5) / N * 2 - 1
r = np.sqrt(u * u + v * v); th = np.arctan2(v, u)
def fbm(fx, fy, seed, oct=5):
    s = 0; a = 1; t = 0
    rr = np.random.default_rng(seed)
    for o in range(oct):
        k = 2 ** o
        for _ in range(3):
            ang = rr.uniform(0, 2 * math.pi); ph = rr.uniform(0, 6.3)
            s = s + a * np.sin((fx * math.cos(ang) + fy * math.sin(ang)) * 3 * k + ph) / 3
        t += a; a *= 0.55
    return s / t * 0.5 + 0.5
n = fbm(u, v, 1)
wisp = fbm(u * 2 + n, v * 2 - n, 2)
edge = 0.62 + 0.25 * (n - 0.5) + 0.12 * np.sin(th * 5 + n * 4)
a = 1 - np.clip((r - edge * 0.55) / (edge * 0.5), 0, 1)
a = a ** 1.3
a = np.clip(a * 1.15, 0, 0.97)
base = np.array([0.02, 0.008, 0.045])
rgb = base[None, None] + np.array([0.28, 0.1, 0.55])[None, None] * (np.clip(wisp - 0.55, 0, 1) ** 1.4)[..., None] * 1.6 * (r < 0.9)[..., None]
stars = (rng.random((N, N)) > 0.997) * rng.uniform(0.4, 1, (N, N))
rgb = rgb + stars[..., None] * a[..., None]
img = bpy.data.images.new("Abyss_Veil", N, N, alpha=True)
px = np.ones((N, N, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1); px[..., 3] = a
img.pixels = px[::-1].ravel(); img.filepath_raw = os.path.join(out, "Abyss_Veil.png"); img.file_format = "PNG"; img.save()
