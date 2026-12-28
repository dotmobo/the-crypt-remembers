# Architecture

Une page. Le code suit cette structure ; on ne l'enrichit que quand une seconde option s'impose.

## Principes

- LÖVE 11.5, Lua, tout en texte, aucun éditeur graphique obligatoire.
- Pas fixe 1/60 (accumulateur, `dt` borné) ; monde logique 320×180 rendu ×2 sur canvas 640×360, filtre nearest.
- Données de gameplay (objets, tags, synergies, ennemis, lore) en tables Lua dans `data/`, séparées de la logique.
- Pas d'ECS ni de framework d'entités : tables simples et fonctions par type d'entité, tant que ça tient.
- Pas de pile d'écrans : une variable `mode` ("title", "play", "help", "shop", "options", "achievements") plus des surimpressions (pause, level-up, inventaire).
- Tests et captures par hooks scriptés : `--selftest`, `--frames N --shot f.png`, `--uishot <écran>`, `--lvlshot`, `--bossshot`, `--foeshot`, `--invshot`, `--colshot`, `--shopshot`, `--achshot`, `--soak [N]` (bot), `--deep` (étage 4).

## Arborescence réelle

```
main.lua            boucle, entrées, état de run, draw, méta-sauvegarde, hooks de debug
src/
  gen.lua           donjon : salles, placement, connectivité, points de porte (GAPOUT/GAP)
  sprites.lua       chargement des sheets pixel-art depuis assets/sprites/sheets
  audio.lua         sfx et musiques
data/
  items.lua         objets, tags et synergies
  enemies.lua       ennemis et boss
tools/              scripts de bake des sheets (joueur, boss) et stress_gen.lua
```

La logique de jeu vit dans `main.lua` (un seul fichier volontairement tant qu'il tient) ; `src/` et `data/` ne portent que ce qui est réellement réutilisable.

## Sauvegarde

`meta.json` via `love.filesystem` dans le dossier nommé par l'identité de `conf.lua` : lignes `souls=`, `upg=`, `fullscreen=`, `cleared=`, `bossKills=`, `unl=`, `ach=`, `items=`.
`meta.json.bak` garde la dernière sauve intacte ; `meta_intact()` détecte troncature et corruption, et le load restaure le backup sur place. Parseur défensif : une sauve ancienne sans `unl=` reconstruit les déblocages depuis `bossKills`.
