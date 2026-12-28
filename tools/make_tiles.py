#!/usr/bin/env python3
"""Genere la sheet des tiles du jeu : 3 etages (a/b/c) + murs, 32x32 par tile,
sheet 128x96 (4 colonnes x 3 lignes). Sol : champ de bruit 96x96 sans couture
(clusters places avec wrap) decoupe en 3 tuiles -> toute adjacence est continue.
Murs : maconnerie avec mortier sur x=0 et y=0 -> seamless par construction.
Sortie : PPM (a convertir en PNG). Les etages 2/3 = meme structure, palette
decalee en teinte + accents differents (mousse / braise)."""
import colorsys
import random

T = 32          # taille d'une tile
F = 96          # champ de bruit sans couture (3x3 tiles)
OUT = "/tmp/opencode/tiles_sheet.ppm"

# palette etage 1 (cavee pourpre), samplee des tiles existantes
PAL1 = {
    "d2": "#16121b", "d1": "#221d2a", "md": "#2c2635", "mid": "#383043",
    "l1": "#463d54", "l2": "#564b66", "l3": "#635871",
    "moss1": "#2c3a2a", "moss2": "#3c4e36", "tan1": "#3d342b", "tan2": "#6b5c4a",
}


def hex2rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb2hex(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v * 255))) for v in c)


def shift(h, dh, ds=1.0, dv=1.0):
    """Decale la teinte (dh en degres) d'une couleur hex, saturation/valeur relatives."""
    r, g, b = [v / 255 for v in hex2rgb(h)]
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    hh = (hh + dh / 360.0) % 1.0
    ss = min(1.0, ss * ds)
    ll = min(1.0, max(0.0, ll * dv))
    return rgb2hex(colorsys.hls_to_rgb(hh, ll, ss))


def palette(floor):
    """Etage 1 pourpre, 2 ardoise bleue humide, 3 charbon braise."""
    dh = {1: 0.0, 2: -55.0, 3: 100.0}[floor]
    ds = {1: 1.0, 2: 0.9, 3: 0.95}[floor]
    p = {k: shift(v, dh, ds) for k, v in PAL1.items()}
    if floor == 3:  # accents braise : tan et mousse deviennent ember/ash cendre
        p["tan1"], p["tan2"] = shift(PAL1["tan1"], 100), shift(PAL1["tan2"], 100)
        p["moss1"] = shift(PAL1["tan1"], 100, 0.5, 0.6)
        p["moss2"] = shift(PAL1["tan2"], 100, 0.5, 0.75)
    return p


def make_field(seed):
    """Champ 96x96 : base mid + clusters light/dark (2-4 px) places avec wrap."""
    rng = random.Random(seed)
    ramp = ["d1", "md", "mid", "l1", "l2", "l3"]
    grid = [[2] * F for _ in range(F)]
    for _ in range(54):
        cx, cy = rng.randrange(F), rng.randrange(F)
        col = max(0, min(5, 2 + rng.choice([-2, -1, 1, 1, 2, 2, 3])))
        for _ in range(rng.randint(2, 4)):
            grid[(cy + rng.randint(-1, 1)) % F][(cx + rng.randint(-1, 1)) % F] = col
    return [ramp[i] for row in grid for i in row]


def crop(field, ox, oy):
    return [field[(oy + y) * F + (ox + x)] for y in range(T) for x in range(T)]


def add_crack(tile, seed):
    """Fissure interne (marge 4 px) + 2 amas mineral : la tile 'occasional'."""
    rng = random.Random(seed)
    x, y = rng.randint(10, 21), rng.randint(10, 21)
    dirs = [(1, 0), (0, 1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
    dx, dy = rng.choice(dirs[:4])
    for _ in range(rng.randint(9, 14)):
        tile[y * T + x] = "d2"
        if rng.random() < 0.4:
            tile[y * T + x + (1 if x < T - 1 else -1)] = "d1"
        if rng.random() < 0.35:
            dx, dy = rng.choice(dirs)
        nx, ny = x + dx, y + dy
        if not (4 <= nx < 28 and 4 <= ny < 28):
            options = [(dx2, dy2) for dx2, dy2 in dirs if 4 <= x + dx2 < 28 and 4 <= y + dy2 < 28]
            if not options:
                break
            dx, dy = rng.choice(options)
            nx, ny = x + dx, y + dy
        x, y = nx, ny
    for _ in range(2):  # amas mineral pres de la fissure
        mx, my = max(4, min(27, x + rng.randint(-6, 6))), max(4, min(27, y + rng.randint(-6, 6)))
        col = rng.choice(["moss1", "moss2", "tan1", "tan2"])
        tile[my * T + mx] = col
        tile[my * T + mx + 1] = col


def masonry(seed, ember=False):
    """Mur 32x32 : mortier x=0/y=0/y=16 (seamless), joints en appareillage
    (rang haute a 16, rang basse a 8/24), liseré clair sous chaque mortier horizontal."""
    rng = random.Random(seed)
    tile = ["md"] * (T * T)
    for y in range(T):
        for x in range(T):
            if x == 0 or y == 0 or y == 16:
                tile[y * T + x] = "d2"
            elif (x == 16 and 0 < y < 16) or (x in (8, 24) and 16 < y < 32):
                tile[y * T + x] = "d2"
            elif y in (1, 17):
                tile[y * T + x] = "l1"
            elif rng.random() < 0.10:
                tile[y * T + x] = rng.choice(["mid", "l1", "md"])
    for _ in range(2 if ember else 3):
        mx, my = rng.randint(2, 28), rng.randint(2, 14)
        col = rng.choice(["moss1", "tan1"]) if ember else rng.choice(["moss1", "moss2"])
        tile[my * T + mx] = col
        tile[my * T + mx + 1] = col
    return tile


def main():
    bands = []
    for floor in (1, 2, 3):
        p = palette(floor)
        field = make_field(100 + floor)
        tiles = [crop(field, 0, 0), crop(field, 32, 0), crop(field, 64, 32)]
        add_crack(tiles[2], 7 + floor)
        bands.append((p, tiles + [masonry(200 + floor, ember=(floor == 3))]))
    with open(OUT, "wb") as f:
        f.write(b"P6\n%d %d\n255\n" % (4 * T, 3 * T))
        buf = bytearray()
        for y in range(3 * T):
            band, ly = divmod(y, T)
            p, tiles = bands[band]
            for x in range(4 * T):
                ti, lx = divmod(x, T)
                buf += bytes(hex2rgb(p[tiles[ti][ly * T + lx]]))
        f.write(bytes(buf))
    print("ok", OUT)


if __name__ == "__main__":
    main()