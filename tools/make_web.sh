#!/bin/sh
# Build web (love.js) du jeu + zip prêt pour itch.io (instant-play).
# Usage: tools/make_web.sh [dossier_sortie]   (défaut: /tmp/opencode/web-build)
#
# - mode -c (compat) : obligatoire sur itch.io, qui n'envoie pas les headers
#   COOP/COEP ; sans lui le build standard meurt sur SharedArrayBuffer.
# - -m 67108864 : le défaut (16 Mo) est trop petit pour la campagne.
# - love.js ignore la fenêtre de conf.lua côté web (canvas dimensionné sur
#   l'écran en fenêtré) : on borne l'affichage en CSS à la fin du build.
set -e
cd "$(dirname "$0")/.."

TITLE="The Crypt Remembers"
LOVEJS_VERSION="11.4.1"
MEM=67108864
OUT="${1:-/tmp/opencode/web-build}"
LOVE=/tmp/opencode/game-web.love

python3 - "$LOVE" <<'EOF'
import os, sys, zipfile
z = zipfile.ZipFile(sys.argv[1], 'w', zipfile.ZIP_DEFLATED)
for root in ('main.lua', 'conf.lua', 'src', 'data', 'assets'):
    if root == 'conf.lua':
        # love.js embarque LÖVE 11.4 : déclarer 11.5 ne fait qu'émettre un
        # warning de compatibilité dans la console ; le jeu tourne sur 11.4.
        conf = open(root).read().replace('t.version = "11.5"', 't.version = "11.4"')
        z.writestr(root, conf)
    elif os.path.isfile(root):
        z.write(root)
    else:
        for d, _, fs in os.walk(root):
            for f in fs:
                z.write(os.path.join(d, f))
z.close()
print('package .love :', os.path.getsize(sys.argv[1]), 'octets')
EOF

rm -rf "$OUT"
npx --yes "love.js@$LOVEJS_VERSION" -t "$TITLE" -c -m "$MEM" "$LOVE" "$OUT"

cat >> "$OUT/theme/love.css" <<'EOF'

/* love.js dimensionne le canvas sur l'écran en fenêtré (conf ignoré côté web) ;
   on borne l'affichage à 960x540, pixelated garde le net ; le plein écran
   s'exclut via :fullscreen et garde sa pleine taille. */
#canvas:not(:fullscreen) {
    width: 960px !important;
    height: 540px !important;
    image-rendering: pixelated;
}
EOF

python3 - "$OUT" <<'EOF'
import os, sys, zipfile
out = sys.argv[1]
zp = out + '.zip'
z = zipfile.ZipFile(zp, 'w', zipfile.ZIP_DEFLATED)
for d, _, fs in os.walk(out):
    for f in fs:
        p = os.path.join(d, f)
        z.write(p, os.path.relpath(p, out))
z.close()
print('zip upload :', os.path.getsize(zp), 'octets ->', zp)
EOF

rm -f "$LOVE"
echo "build web prêt : $OUT (+ zip) — sur itch.io : upload du zip, page 'instant-play'"