#!/usr/bin/env python3
"""Génère les sheets d'animation (5 frames: idle, respiration, pas G, pas D, lean)
à partir des PNG sources 1 frame. Les PNG sheets sont des artefacts: relancer ce
script après toute retouche d'art source (Aseprite)."""
import struct, zlib, os

SPR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites", "sheets")
# nom, ligne de séparation haut/bas (bandes de déformation)
# plus aucun sheet 5 frames : ennemis et 3 boss sont en exports 8 directions
# cuits par make_player_sheets.py / make_boss_sheets.py ; ce fichier ne sert plus
# que de helpers read_png/write_png aux autres scripts de bake.
TARGETS = []
FRAMES = 5


def read_png(path):
    d = open(path, "rb").read()
    assert d[:8] == b"\x89PNG\r\n\x1a\n"
    pos, idat, w = 8, [], None
    while pos < len(d):
        ln, typ = struct.unpack(">I4s", d[pos:pos + 8])
        data = d[pos + 8:pos + 8 + ln]
        if typ == b"IHDR":
            w, h, depth, ctype = struct.unpack(">IIBB", data[:10])
            assert depth == 8 and ctype in (2, 6), (depth, ctype)
            nch = 4 if ctype == 6 else 3
        elif typ == b"IDAT":
            idat.append(data)
        pos += 12 + ln
    raw = zlib.decompress(b"".join(idat))
    stride = w * nch
    out = bytearray(h * stride)
    prev = bytearray(stride)
    p = 0
    for y in range(h):
        f = raw[p]; p += 1
        line = bytearray(raw[p:p + stride]); p += stride
        for i in range(stride):
            a = line[i - nch] if i >= nch else 0
            b = prev[i]
            c = prev[i - nch] if i >= nch else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + b) & 255
            elif f == 3: line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 255
        out[y * stride:(y + 1) * stride] = line
        prev = line
    return w, h, nch, out


def write_png(path, w, h, nch, pix):
    ctype = 6 if nch == 4 else 2
    raw = b"".join(b"\x00" + bytes(pix[y * w * nch:(y + 1) * w * nch]) for y in range(h))
    def chunk(typ, data):
        c = struct.pack(">I", len(data)) + typ + data
        return c + struct.pack(">I", zlib.crc32(typ + data) & 0xffffffff)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, ctype, 0, 0, 0)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
                           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def make_sheet(name, split):
    w, h, nch, pix = read_png(os.path.join(SPR, name + ".png"))
    # garde-fou: le script lit le PNG 1 frame et écrase le PNG sheet;
    # si le sheet est déjà là, réexporter le PNG 1 frame depuis l'aseprite d'abord.
    if w not in (48, 64):
        raise SystemExit(f"{name}.png largeur {w}: réexporter le PNG 1 frame depuis l'aseprite avant de relancer")
    sw = w * FRAMES
    sheet = bytearray(sw * h * nch)

    def put(x, y, src, sx, sy):
        if not (0 <= x < sw and 0 <= y < h):
            return
        si = (sy * w + sx) * nch
        di = (y * sw + x) * nch
        sheet[di:di + nch] = src[si:si + nch]

    def opaque(sx, sy):
        i = (sy * w + sx) * nch
        return nch == 3 or pix[i + 3] != 0

    for f in range(FRAMES):
        ox = f * w
        # frame de base
        for y in range(h):
            for x in range(w):
                if opaque(x, y):
                    put(ox + x, y, pix, x, y)
        # respiration: haut enfoncé d'1 px (par-dessus, sans trou)
        if f in (1, 2, 3):
            for y in range(0, split):
                for x in range(w):
                    if opaque(x, y):
                        put(ox + x, y + 1, pix, x, y)
        # pas gauche / droite: moité de jambe élargie d'1 px
        if f == 2:
            for y in range(split, h):
                for x in range(0, 24):
                    if opaque(x, y):
                        put(ox + x - 1, y, pix, x, y)
        if f == 3:
            for y in range(split, h):
                for x in range(24, w):
                    if opaque(x, y):
                        put(ox + x + 1, y, pix, x, y)
        # lean: haut penché d'1 px
        if f == 4:
            for y in range(0, split):
                for x in range(w):
                    if opaque(x, y):
                        put(ox + x + 1, y, pix, x, y)
    write_png(os.path.join(SPR, name + ".png"), sw, h, nch, sheet)
    print(name, f"{sw}x{h}")


for name, split in TARGETS:
    make_sheet(name, split)