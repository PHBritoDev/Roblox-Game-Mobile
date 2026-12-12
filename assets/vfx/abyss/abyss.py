# Textura autoral do interior da Fenda do Abismo: tunel cosmico repetivel nas duas direcoes (U = volta do tunel,
# V = profundidade): vazio negro-violeta, estrias brancas/violetas correndo para o fundo, estrelas e nuvens de nebulosa.
import bpy, numpy as np, sys, os, math
out = sys.argv[sys.argv.index("--") + 1]
N = 1024
rng = np.random.default_rng(11)
y, x = np.mgrid[0:N, 0:N].astype(np.float32)
u = x / N * 2 * math.pi
v = y / N * 2 * math.pi
def pnoise(seed, oct=5, fu=2, fv=2):
    r = np.random.default_rng(seed)
    s = np.zeros((N, N), np.float32); amp = 1.0; tot = 0
    for o in range(oct):
        k = 2 ** o
        for _ in range(3):
            a, b = r.integers(1, 3) * fu * k, r.integers(0, 3) * fv * k
            ph = r.uniform(0, 2 * math.pi)
            s += amp * np.sin(a * u + b * v + ph) / 3
        tot += amp; amp *= 0.55
    return s / tot * 0.5 + 0.5
warp = pnoise(3, 4, 1, 1)
neb = pnoise(5, 5, 1, 2)
neb2 = pnoise(9, 5, 2, 1)
# estrias ao longo da profundidade (V), finas e irregulares
streak = np.zeros((N, N), np.float32)
for i in range(90):
    c = rng.uniform(0, 2 * math.pi)
    w = rng.uniform(0.004, 0.02)
    L = rng.uniform(0.3, 1.0)
    off = rng.uniform(0, 2 * math.pi)
    du = np.angle(np.exp(1j * (u + (warp - 0.5) * 0.6 - c)))
    along = 0.5 + 0.5 * np.cos(v * rng.integers(1, 3) + off)
    streak += np.exp(-(du / w) ** 2) * along ** (6 / L) * rng.uniform(0.4, 1.0)
stars = (rng.random((N, N)) > 0.9985).astype(np.float32) * rng.uniform(0.5, 1.0, (N, N))
base = np.array([0.012, 0.004, 0.03])
vio = np.array([0.42, 0.16, 0.85])
mag = np.array([0.75, 0.2, 0.6])
blu = np.array([0.2, 0.35, 0.95])
rgb = base[None, None] + vio[None, None] * (np.clip(neb - 0.45, 0, 1) ** 1.6)[..., None] * 1.6
rgb += mag[None, None] * (np.clip(neb2 - 0.6, 0, 1) ** 1.5)[..., None] * 1.4
rgb += blu[None, None] * (np.clip(warp - 0.7, 0, 1) ** 1.5)[..., None] * 0.9
rgb += (np.array([0.85, 0.75, 1.0])[None, None] * np.clip(streak, 0, 1.4)[..., None]) * 0.9
rgb += stars[..., None]
rgb = 1 - np.exp(-rgb * 1.3)
img = bpy.data.images.new("Abyss_Tunnel", N, N)
px = np.ones((N, N, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1)
img.pixels = px[::-1].ravel(); img.filepath_raw = os.path.join(out, "Abyss_Tunnel.png"); img.file_format = "PNG"; img.save()
