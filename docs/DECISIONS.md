# Décisions de préproduction (phase 1)

Répond au §17 du GDD. Statut : **[VALIDÉ]** = decision humaine actée ; **[PROPOSÉ]** = défaut proposé, à valider à la relecture de ce document.

## Gameplay

- **Contrôle : hybride [VALIDÉ]** — attaques automatiques sur l'ennemi le plus proche à portée, dash manuel avec invulnérabilité brève, compétences actives sur touches débloquables.
- **Répartition souris/clavier : [VALIDÉ]** — clavier pour tout : mouvement, dash Espace, sorts sur E, choix au clavier 1-3 ; souris réservée à l'UI (clic sur les lignes de choix de level-up, menus futurs). Pas de visée souris : l'attaque reste automatique.
- **Perspective : vue de dessus, caméra suit le personnage [PROPOSÉ]** — cohérent avec des salles façon Isaac.
- **Structure de run : [VALIDÉ]** — 3 à 5 étages, un boss en fin de run, mort = la run repart de zéro.
- **Durée moyenne d'une run : [VALIDÉ]** — 20 à 30 minutes.

## Progression

- **Level-up en run : [VALIDÉ]** — choix de 3 améliorations proposées à chaque niveau (façon Vampire Survivors). C'est le moteur des synergies.
- **Méta-progression : [VALIDÉ]** — monnaie méta gagnée pendant la run et conservée à la mort ; déblocage d'objets, de persos et de passifs. Pas de gonflement de stats permanent (préserve l'exigence).
- **Règles de mort : [VALIDÉ]** — perte totale de l'équipement et du niveau de run ; la monnaie méta de la run est encaissée.
- **Classes : [PROPOSÉ]** — une seule classe au départ (le prototype), les suivantes déblocables en méta comme des loadouts (arme et compétence de départ différentes).
- **Caractéristiques RPG : [PROPOSÉ]** — pas de fiche Force/Dex/Int/Vit à distribuer en v1 ; les stats dérivent des équipements et des améliorations choisies. La fiche RPG n'arrive que si elle apporte quelque chose.
- **Loot permanent : [PROPOSÉ]** — v1 : monnaie méta + pool de déblocages. Les « uniques conservés entre les runs » (GDD §7.4) restent pour les phases 4-5.

## Génération

- **Structure des donjons : [VALIDÉ]** — salles rectangulaires reliées par couloirs, placées procéduralement à partir de templates (façon Isaac).
- **Salles spéciales : [PROPOSÉ]** — au slice : salle de trésor, sanctuaire (soin limité), salle de boss. Événements aléatoires plus tard.
- **Biomes : [PROPOSÉ]** — deux biomes au slice (palette + ennemis changés), pas plus.
- **Progression de difficulté : [PROPOSÉ]** — par étage (PV, dégâts et nombre d'ennemis) + montée en intensité dans l'étage ; le boss verrouille l'étage suivant.

## Contenu (périmètre du slice, pas du jeu final)

- **Ennemis : [PROPOSÉ]** — 8 à 10 types au slice.
- **Boss : [PROPOSÉ]** — 1 par biome, donc 2 au slice.
- **Objets : [PROPOSÉ]** — 40 à 60 objets au slice. Les « centaines » sont une ambition de production, pas une cible de v1.
- **Synergies : [PROPOSÉ]** — système par tags : les objets octroient des tags (« brûlant », « spectre »…), les synergies sont des effets conditionnels sur tags dans une table de données. Données séparées de la logique (GDD §16.9).
- **Narration : [PROPOSÉ]** — fragments cryptiques environnementaux (notes, inscriptions) au slice ; pas de système de dialogues. Le twist du GDD §4.4 reste ouvert tant que le scénario n'est pas écrit.
- **Inventaire : [VALIDÉ]** — phase 4 : panneau I/Tab (met le jeu en pause) listant les objets ramassés avec leurs tags et les synergies actives. Pas de slots d'équipement : les objets restent passifs (le GDD §561 « équipement » est couvert par le recalcul central des stats, à venir).
- **Phase 5a : [VALIDÉ]** — pool porté à 30 objets (pur data) et 6 synergies ; 3 nouvelles avec hooks runtime : ember_storm (nova applique burn), wraith_step (dash CD -20%), spiked_ward (le contact reflète des dégâts).
- **Phase 5b : [VALIDÉ]** — 3 ennemis nouveaux (7 types au total) : spitter (tire à distance, garde ses distances), charger (télégraphe blanc puis charge, comme le boss en miniature), splitter (se scinde en 2 mini à la mort). Sprites 16×16 Aseprite headless, validate 100/95/100.

## Technique

- **Moteur : [VALIDÉ]** — LÖVE 11.5. Risque connu : pas d'API Steam officielle.
- **Intégration Steam : [PROPOSÉ]** — spike tôt (phase 2-3) pour valider un bridge communautaire sur Linux et Windows ; intégration complète en phase 7.
- **Sauvegardes : [PROPOSÉ]** — un seul fichier JSON dans le dossier de sauvegarde LÖVE (méta-progression + réglages). L'état d'une run n'est jamais sauvegardé (roguelite).
- **Leaderboard : [PROPOSÉ]** — reporté en phase 7, hors périmètre de développement courant.
- **Architecture : voir `ARCHITECTURE.md`.**
- **Stats : [VALIDÉ]** — phase 4b : `recalcStats()` est le seul écrivain des stats du joueur (base + niveau + améliorations + objets + synergies) ; le heal suit le delta de maxhp. Plus aucune mutation impérative éparse.
- **Police HUD : [VALIDÉ]** — choix utilisateur : Press Start 2P embarquée (SIL OFL 1.1, google/fonts), 16 px HUD / 8 px panneau ; licence bundled dans `assets/fonts/OFL-PressStart2P.txt`.
- **Menu et pause : [VALIDÉ]** — écran titre au boot (START / HOW TO PLAY / UPGRADES / QUIT, clavier ZQSD-WASD-flèches + souris), overlay pause en jeu via Échap (RESUME / TITLE / QUIT GAME), Échap sur le titre = quitter ; T sur mort/victoire retourne au titre. Remplace la décision précédente « Échap = quitte immédiat ».
- **Boutique méta : [VALIDÉ]** — les âmes se dépensent en améliorations permanentes : Vitality +5 PV max, Strength +1 dégât, Swiftness −0,1 s cooldown dash ; 3 rangs chacune, coût = base × rang (50/80/60), 1 140 âmes pour tout maximal ; rangs persistés dans `meta.json` (ligne `upg=`, compatible avec les vieux fichiers), appliqués aux stats de base par `recalcStats()`. Accès : titre → UPGRADES.
- **Narration : [VALIDÉ]** — `docs/STORY.md` v0 par délégation : twist culpabilité (le protagoniste est le handiqué du culte), sans nom, lore des 30 objets, âmes = fragments de mémoire. Distribution : overlay « lore » unique (ouverture de run, inscriptions de salles marquées `r.lore` généré par `gen.lua`, ligne de boss, ramassage d'objet), épitaphe aléatoire ou révélation à la fin de run. Pas de refonte du panneau d'inventaire.
- **Audio : [VALIDÉ]** — écoute réelle par l'utilisateur : ambiance vent synthétisée en boucle, musique gothique de boss (drone/arpège/kick), crossfade 0,5 s exploration ↔ boss, suspension à la pause ; SFX synthétisés validés dans la même passe.
- **Audio fichiers CC0 : [PROPOSÉ]** — contrainte utilisateur « uniquement CC0 » : musique exploration = « Dark Cavern Ambient » piste 2 (Paul Wortmann, boucle continue), musique boss = « Epic Boss Battle » (SubspaceAudio, style God of War, loop sans couture, WAV 21,8 Mo converti en OGG) ; 8 SFX Kenney CC0 (packs Impact / Digital / Sci-Fi Sounds) dans `assets/audio/sfx/` ; tout est chargé en priorité sur la synthèse dans `src/audio.lua` (helper `audio_file`, repli automatique si fichier absent) ; provenance dans `assets/audio/CREDITS.md`. En attente d'écoute réelle par l'utilisateur.
- **Vsync toujours actif : [PROPOSÉ]** — dump gdb du 2026-12-28 : un run scripté `--frames 30 --shot` (vsync=0 à l'époque) gelait dans le pilote GPU Mesa (gallium, attente GPU) — saturation du GPU comme le freeze Wayland initial. `conf.lua` passe à `vsync = 1` partout ; les runs offscreen (`SDL_VIDEODRIVER=offscreen`) n'ont pas de vsync de toute façon, donc rien ne ralentit. Le gel interactif restant à la fermeture de fenêtre plein écran (quit game) est un bug amont Mutter/XWayland (GitLab GNOME mutter #5020, Ubuntu #2161835), contournement `xkill` ; mutter déjà en 51.0-3.
- **Boss n°2 « THE BELL-KEEPER » : [VALIDÉ]** — différenciation des boss par étage (phase 5, §10 pluriel) : étage 2 = pattern propre « sonnerie » (anneaux de projectiles répétés, phase 2 sous 50 % PV : plus rapide + 4 pulsations), sheet dédié `boss2` 320×48 (5 frames 64×48, capuche+cloche cramoisi/os, pipeline `make_sheets.py`), ligne de lore `F08B` gatée étage 2 ; `F08` gaté étage 3 (MAXFLOOR) ; le boss étage 1, alors muet, sera remplacé par le n°3 ci-dessous. Selftest : dimensions du sheet + assert que la sonnerie produit des `ebullets` ; capture `g5_boss2.png` vérifiée.
- **Boss n°3 « THE ACOLYTE » : [VALIDÉ]** — étage 1 : remplace le template muet, donc trois boss uniques par run (étages 1/2/3). Pattern propre « litanie » : spirale tournante de projectiles (~1,5 s), phase 2 sous 50 % PV : double spirale + poursuite accélérée ; sheet dédié `boss3` 320×48 (robe ivoire élancée, flamme froide bleue, trois retouches d'art successives) ; ligne `F08A` gatée étage 1 (« I buried you once. I will bury you again. », indice culpabilité acte 1). `--bossshot` généralisé à n'importe quel étage. Selftest : dimensions du sheet + assert litanie ; capture `g5_boss3.png` vérifiée.
- **Biomes par étage : [VALIDÉ]** — phase 5 « environnements » : étage 1 crypte (tuiles existantes, inchangées), étage 2 campanile (pierre gris-bleu, accents bronze), étage 3 sanctuaire (marbre noir-cramoisi, incrustations d'or) — 8 tuiles neuves 16×16 (3 variants de sol + mur par biome, pipeline Aseprite, même langage lumière haut-gauche, palette désaturée GDD §1.2), teinte de fond de salle par étage, sélection par suffixe d'étage dans `drawRoom`/`wallSeg` ; murs toujours 16×16. Selftest : assert 16×16 ; captures `g5_b2.png`, `g5_b3.png` (+ `g5_boss3.png` pour la crypte). Deux passes d'art : la première (bande lumineux trop contrastée, speckles répétés) recuite avec bande intermédiaire et accents parcimonieux.
- **Art joueur 8 directions : [VALIDÉ]** — asset utilisateur fourni (export outil dans `assets/sprites/player/` : 8 rotations idle 48×48 + Walking 8 directions × 8 frames 68×68) : cuit par `tools/make_player_sheets.py` en `player_idle.png` (384×48, 8 directions) et `player_walk.png` (3072×48, marche recadrée 48×48, marge dérivée dynamiquement du canvas source) ; facing 8 directions par le vecteur de mouvement (`atan2` → rotation, dernière direction conservée à l'arrêt) ; marche = 8 frames à 0,07 s, dash = marche accélérée à 0,05 s, idle = rotation statique ; footprint, hitbox et ancre inchangés (draw en `x−12`, échelle 24/48) ; menu titre : idle sud. Selftest : dimensions des sheets + asserts de facing ; capture `g5_player.png` vérifiée (zoom ×5 : art net, pieds ancrés au sol).

## Commercial

Positionnement, prix, date de sortie : reportés, non bloquants pour le développement. À traiter avant la phase 7.- **enemy_base via export outil : [VALIDÉ]** — voie B retenue pour le base : export utilisateur `assets/sprites/base/` (8 rotations idle + Walking 8 directions × 8 frames, canvases 68×68), cuit par `tools/make_player_sheets.py [dossier] [préfixe]` (script paramétré) en `enemy_base_idle.png` (384×48) + `enemy_base_walk.png` (3072×48) ; facing ennemi 8 directions vers le joueur (même mapping `atan2` que le player), marche 8 frames à 0,09 s, télégraphe = frame 0 de marche + flash blanc existant ; chemin générique par nom `enemy_<typ>_idle/_walk` : étendre aux autres ennemis = ajouter un nom à la liste de quads + lancer le bake ; ancien sheet `enemy_base.png` et redraw Aseprite (test voie A, non commité) supprimés ; hook de capture `--foeshot` (même pattern que `--bossshot`). Selftest : dimensions des sheets ; capture `g5_foe.png` vérifiée (profil ouest + dos nord-est in-game, zoom ×5 net).
- **Tiles 32×32 sans couture, générées par script : [VALIDÉ]** — diagnostic : damier de placement (`(tx+ty)%2`), motif distinct (fissure) sur chaque tuile répétée, bandes le long des bords, résolutions mixtes 16/32. `tools/make_tiles.py` génère la sheet 128×96 : sol = champ de bruit 96×96 sans couture (clusters 2-4 px placés avec wrap) découpé en 3 tuiles → toute adjacence continue par construction ; fissure + amas minéral réservés à la tuile c (10 % du placement) ; mur = maçonnerie seamless (mortier sur x=0/y=0, joints décalés, liseré clair) ; étages 2/3 = même structure, teinte décalée (ardoise humide / charbon braise) + accents mousse→braise. Renderer : sol inchangé (échelle 16/largeur) ; `wall_seg` passe par des quads demi-tuile (moitié haute pour les murs horizontaux, moitié gauche pour les verticaux) — la bande de 8 px montrait le double de la tuile 32×32 après le changement de résolution ; placement par hash multiplicatif 60/30/10 + ombre de contact le long des murs. Source unique `assets/sprites/tiles.aseprite` ; les 12 `.aseprite` 16×16 périmés sont supprimés (PNG régénérés par le script). Selftest : assert 32×32 sur 8 tuiles ; captures étages 1/2/3 vérifiées (identités de biome distinctes, aucune grille visible).
