# Architecture (phase 1)

Une page. Le code suit cette structure ; on ne l'enrichit que quand une seconde option s'impose.

## Principes

- LÖVE 11.5, Lua, tout en texte, aucun éditeur graphique obligatoire (GDD §14.1).
- Boucle à pas fixe 60 Hz (accumulateur), `dt` borné ; rendu sur canvas interne 320×180 mis à l'échelle entière, filtre nearest.
- Données de gameplay (objets, ennemis, améliorations, textes) dans des tables Lua séparées de la logique (GDD §16.9).
- Pas d'ECS ni de framework d'entités : tables simples et fonctions `update`/`draw` par type d'entité, tant que ça tient.
- Tests : hook `--selftest` (asserts sur les mécaniques critiques) et runs scriptées `--frames N [--shot f.png]` pour les captures et les non-régressions.
- Git : commits fréquents et petits (GDD §16.6).

## Arborescence prévue

```
main.lua            boucle, pas fixe, canvas, échelle, hook d'erreur scripté
src/
  state.lua         pile d'écrans : menu, run, level-up, mort (push/pop, callbacks délégués)
  run.lua           état d'une run : joueur, ennemis, projectiles, orbes, étages
  combat.lua        dégâts, touchers, dash, compétences actives
  gen.lua           donjon : templates de salles, placement, sorties vers l'étage suivant
  items.lua         lecture des tables de données + effets (tags, synergies)
  meta.lua          monnaie méta, déblocages, sauvegarde JSON
  ui.lua            HUD, orbe de vie, barre d'XP, écran de choix de 3, inventaire
  text.lua          table de textes (anglais en sortie, structure prête pour d'autres langues)
data/
  items.lua         données des objets et améliorations
  enemies.lua       données des ennemis et des boss
  rooms.lua         templates de salles
```

Un module ne connaît que ses paramètres ; `run.lua` orchestre, les autres calculent. Aucune création d'image/police/canvas hors `love.load` ou des modules d'UI au premier affichage.

## Écrans

menu → run → (level-up en surimpression) → mort → menu. La pile d'écrans gère le pause et les surimpressions ; un `push` sans `pop` est un bug (stack LÖVE limitée à 128).

## Sauvegarde

`save.json` via `love.filesystem` dans le dossier nommé par `t.identity` (fixé avant toute sortie publique). Lecture défensive : fichier absent ou corrompu = méta vide, jamais de crash.