#!/usr/bin/env python3
"""Cuit les sheets du joueur depuis l'export 8-directions de assets/sprites/exports/player/.
player_idle.png : 8 frames 48x48 (une par direction, ordre east..north-east) ;
player_walk.png : 64 frames 48x48 (la marche est cuite depuis du 68x68 : marge de 10 px).
Relancer après toute retouche d'art source."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "make_sheets.py")).read().split("for name, split in TARGETS")[0]
_g = {"__file__": os.path.join(HERE, "make_sheets.py")}
exec(_src, _g)
read_png, write_png = _g["read_png"], _g["write_png"]

# usage: make_player_sheets.py [dossier source] [préfixe sortie] — défaut : player
PL = os.path.join(HERE, "..", "assets", "sprites", "exports", sys.argv[1] if len(sys.argv) > 1 else "player")
OUT = sys.argv[2] if len(sys.argv) > 2 else "player"
SPR = os.path.join(HERE, "..", "assets", "sprites", "sheets")
DIRS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


def crop48(w, h, nch, pix):
    if (w, h) == (48, 48):
        return w, h, nch, pix
    m = (w - 48) // 2
    assert (w, h) == (48 + 2 * m, 48 + 2 * m) and w % 2 == 0, (w, h)
    stride = w * nch
    out = bytearray(48 * 48 * nch)
    for y in range(48):
        s = (y + m) * stride + m * nch
        out[y * 48 * nch:(y + 1) * 48 * nch] = pix[s:s + 48 * nch]
    return 48, 48, nch, out


def concat_rows(frames, n):
    """Assemble n frames 48x48 côte à côte : ligne par ligne (pas image par image)."""
    out = bytearray()
    for y in range(48):
        for w, h, nch, pix in frames:
            out += pix[y * 48 * nch:(y + 1) * 48 * nch]
    return out


idle_pix = concat_rows([read_png(os.path.join(PL, "Idle", "rotations", d + ".png")) for d in DIRS], 8)
write_png(os.path.join(SPR, OUT + "_idle.png"), 48 * 8, 48, 4, idle_pix)

walk_pix = concat_rows([crop48(*read_png(os.path.join(PL, "Idle", "animations", "Walking", d,
        "frame_%03d.png" % f))) for d in DIRS for f in range(8)], 64)
write_png(os.path.join(SPR, OUT + "_walk.png"), 48 * 64, 48, 4, walk_pix)
print(OUT + "_idle 384x48 + " + OUT + "_walk 3072x48 cuits")