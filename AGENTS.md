# AGENTS.md

Jeu LÖVE 11.5 « The Crypt Remembers » (roguelite bullet-heaven dark fantasy). Logique de jeu
volontairement monofichier : `main.lua` (~3600 lignes) porte boucle, entrées, état de run,
draw, méta-sauvegarde et hooks de debug. `src/` (gen, sprites, audio) et `data/` (tables Lua
objets/ennemis) ne portent que le réellement réutilisable. Pas d'ECS, pas de pile d'écrans
(variable `mode` + surimpressions). Monde logique 320×180 rendu ×2 sur canvas 640×360
(nearest), fenêtre 960×540, pas de pas fixe 1/60 (accumulateur, `dt` borné).

## Commandes

- Lancer : `love .` (LÖVE 11.5 requis)
- Tests : `love . --selftest` (asserts mécaniques critiques). Captures scriptées :
  `--frames N --shot f.png`, scènes `--uishot/--lvlshot/--bossshot`… liste dans
  `docs/ARCHITECTURE.md` ; `--soak [N]` (bot), `--deep` (étage 4). Attention :
  `--shot` passe par `captureScreenshot` → chemin résolu **relatif au dossier de save
  LÖVE** (les chemins absolus échouent en « not found ») ; capturer dans un sous-dossier
  créé d'abord sous `~/.local/share/love/game1-proto/` puis déplacer. Un joueur inactif
  ne génère pas de horde (arme auto + spawns lents) : les scènes riches en action sont
  `--bossshot` / `--bossshot 4`.
- Lint / format : `luacheck .` (std lua51c, `.luacheckrc`) ; `stylua .` (`.stylua.toml` :
  120 col, 4 espaces, doubles quotes).
- Build web : `tools/make_web.sh [dossier]` (défaut `/tmp/opencode/web-build`, produit un
  zip prêt pour itch.io instant-play).
- Sheets pixel-art : `tools/make_player_sheets.py <src> <prefix>` (+ make_sheets,
  make_boss_sheets, make_tiles, make_column). Les PNG sheets sont des **artefacts** :
  relancer le bake après toute retouche d'art source. Stress gen : `lua tools/stress_gen.lua`
  depuis la racine.

## Pièges

- `docs/DECISIONS.md` appartient à une autre IA (« mobo ») qui travaille en parallèle :
  **ne jamais l'éditer**. Vérifier `git status` avant chaque commit ; ses WIP ne se touchent pas.
- Commits : `git -c user.name="morgan" -c user.email="morgan@localhost" commit`. Push
  uniquement si l'utilisateur le demande.
- Sauvegarde : `~/.local/share/love/game1-proto/meta.json` (+ `.bak`), lignes positionnelles
  dont `upg=` (ordre META_UPG). Une instance du jeu en cours écrase toute édition externe
  avec sa méta en mémoire → sauvegarder et relire le fichier avant toute modification.
- `conf.lua` : `vsync = 1` est obligatoire (hang pilote GPU Mesa/Wayland sans, cf. commentaire
  dans le fichier). Sous `--frames/--shot`, l'errorhandler print et sort en 1.
- love.js embarque LÖVE **11.4** : `make_web.sh` réécrit le conf web en 11.4 (sinon warning
  de compat console). Côté web love.js ignore la taille de fenêtre (canvas = écran) : le
  script injecte un CSS `#canvas:not(:fullscreen)` 960×540 `pixelated`. Toujours builder en
  `-c` (itch n'envoie pas les headers COOP/COEP) et `-m 67108864` (le défaut 16 Mo sature).
- Chromium headless ne fire jamais rAF : un build web ne se vérifie visuellement que dans un
  vrai navigateur ; headless ne prouve que le boot / l'absence d'erreurs JS.
- La scène debug boutique force `meta.upg.vit = 1` (main.lua ~2674) : les captures shop
  affichent toujours VITALITY 1/3, c'est un artefact du hook, pas un bug.
- Serveurs HTTP de fond : tuer par PID via `ss -ltnp` ; `pkill -f` auto-match sa propre ligne de commande.

## Conventions

- Textes in-game en anglais ; docs (README, `docs/`) en français ; réponses à l'utilisateur en français.
- Workflow validé étape par étape : proposer le périmètre → accord utilisateur → implémenter →
  tester → commit. Ne pas coder sans accord.
- Art : conserver filenames/paths/anchors/hitboxes/intégrations existants ; l'app de
  génération de l'utilisateur exporte du transparent max 64×64.
- Licence : code MIT (« Copyright (c) 2026 Morgan », voir LICENSE) ; assets sous conditions
  propres, ne pas les couvrir par la licence du code.