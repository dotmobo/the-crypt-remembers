#!/usr/bin/env python3
"""Cuit les sheets 8 directions d'un boss depuis l'export assets/sprites/exports/<dir>/.
<prefix>_idle.png : 8 rotations (1 frame par direction) ; <prefix>_walk.png : 64 frames
(8 directions x 8 frames), frames de marche recadrées au centre à la taille des rotations
(marge de 10 px dans l'export). Relancer après toute retouche d'art source."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "make_sheets.py")).read().split("for name, split in TARGETS")[0]
_g = {"__file__": os.path.join(HERE, "make_sheets.py")}
exec(_src, _g)
read_png, write_png = _g["read_png"], _g["write_png"]

# usage: make_boss_sheets.py [dossier source] [préfixe sortie]
PL = os.path.join(HERE, "..", "assets", "sprites", "exports", sys.argv[1] if len(sys.argv) > 1 else "boss-acolyte")
OUT = sys.argv[2] if len(sys.argv) > 2 else "boss3"
SPR = os.path.join(HERE, "..", "assets", "sprites", "sheets")
DIRS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

rots = [read_png(os.path.join(PL, "Idle", "rotations", d + ".png")) for d in DIRS]
sz = rots[0][0]
assert all((w, h) == (sz, sz) for w, h, _, _ in rots), "rotations non carrées ou de tailles mixtes"


def crop(w, h, nch, pix):
    if (w, h) == (sz, sz):
        return w, h, nch, pix
    m = (w - sz) // 2
    assert (w, h) == (sz + 2 * m, sz + 2 * m) and w % 2 == 0, (w, h)
    stride = w * nch
    out = bytearray(sz * sz * nch)
    for y in range(sz):
        s = (y + m) * stride + m * nch
        out[y * sz * nch:(y + 1) * sz * nch] = pix[s:s + sz * nch]
    return sz, sz, nch, out


def concat(frames, n):
    """Assemble n frames sz x sz côte à côte : ligne par ligne (pas image par image)."""
    out = bytearray()
    for y in range(sz):
        for w, h, nch, pix in frames:
            out += pix[y * sz * nch:(y + 1) * sz * nch]
    return out


write_png(os.path.join(SPR, OUT + "_idle.png"), sz * 8, sz, 4, concat(rots, 8))
walk = [
    crop(*read_png(os.path.join(PL, "Idle", "animations", "Walking", d, "frame_%03d.png" % f)))
    for d in DIRS
    for f in range(8)
]
write_png(os.path.join(SPR, OUT + "_walk.png"), sz * 64, sz, 4, concat(walk, 64))
print(OUT + "_idle %dx%d + %s_walk %dx%d cuits" % (sz * 8, sz, OUT, sz * 64, sz))