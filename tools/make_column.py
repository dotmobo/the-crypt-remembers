#!/usr/bin/env python3
"""Genere assets/sprites/sheets/column.png (16x16 RGBA) : colonne vue de dessus.
Base carree + fut circulaire, lumiere haut-gauche (rampe 5 tons), ombre portee
bas-droite en alpha. Sortie PAM (RGBA) convertie en PNG par ImageMagick."""
import subprocess

RAMP = ["#2a2433", "#4a4157", "#6a5f78", "#8d8299", "#b5aabd"]  # sombre -> clair
OUT = "/tmp/opencode/column.pam"


def hex2rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


px = [[(0, 0, 0, 0)] * 16 for _ in range(16)]

# ombre portee : decalee bas-droite, sous la base et le fut
for y in range(16):
    for x in range(16):
        if (x - 9.5) ** 2 + (y - 9.5) ** 2 <= 42 and not (2 <= x <= 13 and 2 <= y <= 13):
            px[y][x] = (10, 8, 12, 110)

# base carree 2..13 : liseré clair haut/gauche, sombre bas/droite, face moyenne
for y in range(2, 14):
    for x in range(2, 14):
        if x == 13 or y == 13:
            px[y][x] = hex2rgb(RAMP[0]) + [255]
        elif x == 2 or y == 2:
            px[y][x] = hex2rgb(RAMP[3]) + [255]
        else:
            px[y][x] = hex2rgb(RAMP[2]) + [255]

# fut : cercle rayon 4.5 centre (7,7), teinte par normalisee vers la lumiere (-1,-1)
for y in range(16):
    for x in range(16):
        d = ((7 - x) + (7 - y)) / 4.5  # >0 = côté lumière
        r2 = (x - 7) ** 2 + (y - 7) ** 2
        if 20.25 < r2 <= 30.25:  # liseré sombre du fut
            px[y][x] = hex2rgb(RAMP[0]) + [255]
        elif r2 <= 20.25:
            i = 4 if d > 0.75 else 3 if d > 0.15 else 2 if d > -0.45 else 1
            px[y][x] = hex2rgb(RAMP[i]) + [255]

with open(OUT, "wb") as f:
    f.write(b"P7\nWIDTH 16\nHEIGHT 16\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n")
    for row in px:
        f.write(bytes(v for p in row for v in p))
subprocess.run(["convert", OUT, "assets/sprites/sheets/column.png"], check=True)
print("ok assets/sprites/sheets/column.png")