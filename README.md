# The Crypt Remembers

![The Crypt Remembers](cover.png)

Roguelite bullet-heaven dark fantasy, en LÖVE 11.5. On descend quatre étages d'une
cathédrale-crypte : salles, trois boss, et au quatrième étage les trois à la fois.
Chaque mort nourrit la méta : âmes, améliorations permanentes, déblocages accordés
par les boss.

## Lancer

LÖVE 11.5 requis. Depuis la racine du dépôt :

```
love .
```

La sauvegarde (`meta.json` + backup `meta.json.bak`) s'écrit dans le dossier de sauvegarde
LÖVE de l'identité `game1-proto` (voir `conf.lua`).

## Contrôles

Listés en jeu (HOW TO PLAY) : déplacement WASD / ZQSD / flèches, dash ESPACE, nova E,
choix de level-up en 1-3 ou gauche/droite. Manette entièrement prise en charge.

## Tests et captures

- `love . --selftest` — asserts des mécaniques critiques.
- `love . --frames N --shot f.png` — run scripté et capture d'écran.
- Autres hooks (`--uishot`, `--lvlshot`, `--bossshot`, `--soak [N]`, `--deep`, …) :
  liste dans `docs/ARCHITECTURE.md`.

## Structure

`main.lua` (boucle, état, draw, sauvegarde, hooks de debug), `src/` (gen, sprites, audio),
`data/` (items, ennemis), `tools/` (bake des sheets en Python sans dépendance externe, et
`stress_gen.lua`), `docs/` (ARCHITECTURE, DECISIONS, STORY) et `GAME_DESIGN.md`
(vision initiale).

## État et assets

Publié sur itch.io (build web jouable dans le navigateur). Code sous licence MIT (voir
`LICENSE`). Les assets ont leurs propres conditions :
crédits dans `assets/audio/CREDITS.md`, police sous SIL OFL
(`assets/fonts/OFL-PressStart2P.txt`).
