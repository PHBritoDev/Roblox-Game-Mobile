# Impostores dos planetas (imagens de esfera iluminada a partir das texturas equiretangulares autorais): ficam atras
# de cada planeta 3D e aparecem quando a engine deixa de desenhar a malha distante (qualidade grafica baixa/celular).
import bpy, numpy as np, sys, os, math
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]

def load(name):
    im = bpy.data.images.load(os.path.join(src, name))
    w, h = im.size
    return np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1]

def save(name, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = np.clip(rgba[::-1], 0, 1).ravel()
    img.filepath_raw = os.path.join(out, name + ".png"); img.file_format = "PNG"; img.save()

def sample(tex, lon, lat):
    h, w = tex.shape[:2]
    x = ((lon / (2 * math.pi)) % 1.0) * (w - 1)
    y = np.clip(lat / math.pi, 0, 1) * (h - 1)
    return tex[y.astype(int), x.astype(int)]

N = 512
def sphere(RAD=0.9, tilt=0.0, spin=0.0):
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    u = (x + 0.5) / N * 2 - 1
    v = -((y + 0.5) / N * 2 - 1)
    r2 = (u * u + v * v) / (RAD * RAD)
    inside = r2 <= 1
    z = np.sqrt(np.clip(1 - r2, 0, 1))
    nx, ny, nz = u / RAD, v / RAD, z
    # inclinacao do eixo (gira em torno de z da tela)
    ct, st = math.cos(tilt), math.sin(tilt)
    px, py = nx * ct + ny * st, -nx * st + ny * ct
    lat = np.arccos(np.clip(py, -1, 1))
    lon = np.arctan2(nz, px) + spin
    return u, v, nx, ny, nz, inside, lon, lat, r2

L = np.array([-0.45, 0.35, 0.82]); L = L / np.linalg.norm(L)
def shade(nx, ny, nz, amb=0.1):
    lam = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    return amb + (1 - amb) * lam ** 0.85

def planet(name, texname, rim=None, tilt=0.0, clouds=None, rings=None, RAD=0.9):
    tex = load(texname)
    u, v, nx, ny, nz, inside, lon, lat, r2 = sphere(RAD, tilt)
    col = sample(tex, lon, lat)[..., :3]
    if clouds is not None:
        cl = sample(load(clouds), lon + 0.3, lat)
        ca = cl[..., 3:4] * 0.55
        col = col * (1 - ca) + cl[..., :3] * ca
    sh = shade(nx, ny, nz)[..., None]
    rgb = col * sh
    alpha = inside.astype(np.float32)
    # borda suave
    rr = np.sqrt(r2)
    alpha = np.clip((1 - rr) * N * RAD * 0.5, 0, 1) * (rr <= 1)
    if rim is not None:
        glow = np.exp(-np.abs(rr - 1) / 0.035) * np.clip(shade(nx, ny, nz, 0.25), 0, 1)
        rgb = rgb + np.array(rim)[None, None] * glow[..., None] * 0.9 * (rr <= 1)[..., None]
        ga = np.exp(-np.clip(rr - 1, 0, None) / 0.03) * (rr > 1) * 0.8
        rgb = np.where((rr > 1)[..., None], np.array(rim)[None, None] * 1.0, rgb)
        alpha = np.maximum(alpha, ga)
    rgba = np.concatenate([np.clip(rgb, 0, 1), alpha[..., None]], -1)
    if rings is not None:
        rt = load(rings)  # textura radial (esquerda = dentro)
        # aneis: elipse inclinada (vista de cima de leve)
        k = 0.36
        ru = u / 0.98
        rv = v / (0.98 * k)
        rr2 = np.sqrt(ru * ru + rv * rv)
        h, w = rt.shape[:2]
        # a textura dos aneis e um disco visto de cima: amostra direto pela posicao na elipse
        ix = np.clip((0.5 + 0.5 * ru) * (w - 1), 0, w - 1).astype(int)
        iy = np.clip((0.5 + 0.5 * rv) * (h - 1), 0, h - 1).astype(int)
        ring = rt[iy, ix]
        ra = ring[..., 3] * (rr2 <= 1)
        front = v < 0  # metade da frente do anel passa na frente do planeta
        behind_planet = (alpha > 0.5) & ~front
        ra = np.where(behind_planet, 0, ra)
        rc = ring[..., :3] * 1.05
        rgba[..., :3] = rgba[..., :3] * (1 - ra[..., None]) + rc * ra[..., None]
        rgba[..., 3] = np.maximum(rgba[..., 3], ra)
    save(name, rgba)

def moon_broken(name):
    tex = load("Planet_Moon.png")
    u, v, nx, ny, nz, inside, lon, lat, r2 = sphere(0.9)
    col = sample(tex, lon, lat)[..., :3]
    rr = np.sqrt(r2)
    sh = shade(nx, ny, nz)[..., None]
    rgb = col * sh
    # metade direita (+x) arrancada: superficie de corte vista de leve (escura, rochosa, nucleo derretido)
    cutx = 0.08 + 0.05 * np.sin(v * 9) + 0.03 * np.sin(v * 23)
    cut = nx > cutx
    # face do corte: elipse achatada vista de lado
    fx = (u / 0.9 - cutx) / 0.35
    face = (fx * fx + (v / 0.9) ** 2) <= 1
    rock = np.array([0.24, 0.2, 0.19]) * (0.75 + 0.15 * np.sin(u * 11 + v * 5) + 0.1 * np.sin(v * 17 - u * 3))[..., None]
    core = np.exp(-((u / 0.9 - cutx - 0.08) ** 2 + (v / 0.9) ** 2) / 0.05)
    molten = np.array([1.0, 0.45, 0.1])[None, None] * core[..., None] * 1.3
    rgb = np.where(cut[..., None], 0, rgb)
    a_sph = (rr <= 1) & ~cut
    facec = np.clip(rock + molten, 0, 1)
    rgb = np.where((face & cut)[..., None] | (face & (u / 0.9 > cutx))[..., None], facec, rgb)
    alpha = (a_sph | (face & (u / 0.9 > cutx))).astype(np.float32)
    save(name, np.concatenate([np.clip(rgb, 0, 1), alpha[..., None]], -1))

planet("Imp_Earth", "Planet_Earth.png", rim=(0.45, 0.7, 1.0), tilt=0.4, clouds="Ult_EarthClouds.png")
planet("Imp_Moon", "Planet_Moon.png")
planet("Imp_Mercury", "Ult_Mercury.png")
planet("Imp_Venus", "Planet_Venus.png", rim=(1.0, 0.85, 0.6))
planet("Imp_Mars", "Planet_Mars.png", rim=(1.0, 0.6, 0.45))
planet("Imp_Jupiter", "Planet_Jupiter.png", tilt=0.05)
planet("Imp_Saturn", "Planet_Saturn.png", tilt=0.35, rings="Saturn_Rings.png", RAD=0.42)
planet("Imp_Uranus", "Ult_Uranus.png", rim=(0.6, 0.9, 1.0), tilt=1.4)
planet("Imp_Neptune", "Planet_Neptune.png", rim=(0.4, 0.6, 1.0))
moon_broken("Imp_MoonBroken")
