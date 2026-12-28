# Crédits audio — politique CC0 uniquement

Aucune attribution requise (CC0), crédit donné par déférence aux auteurs.

## Musique

### explore.ogg

« Dark Cavern Ambient », piste 2 (« continuous loop » — la piste 1 s'estompe en fondu, inutilisable en boucle).
Paul Wortmann, OpenGameArt, 2021. https://opengameart.org/content/dark-cavern-ambient
Licence : CC0 — https://creativecommons.org/publicdomain/zero/1.0/
Note : l'auteur compose cette ambiance à partir de ressources CC0 (vent, fantôme, craquements de bois — liens sur la page d'origine).

### boss.ogg

« Epic Boss Battle [Seamlessly Looping] », SubspaceAudio (Juhani Junkala), OpenGameArt, 2016.
https://opengameart.org/content/boss-battle-music
Licence : CC0 — https://creativecommons.org/publicdomain/zero/1.0/
Original : WAV 21,8 Mo (PCM 16 bits stéréo 44,1 kHz, 123 s), converti ici en OGG Vorbis ~160 kbps (2,5 Mo).

## SFX (assets/audio/sfx/)

Kenney (kenney.nl), packs tous CC0 — https://creativecommons.org/publicdomain/zero/1.0/ :
Impact Sounds (https://kenney.nl/assets/impact-sounds), Digital Audio (https://kenney.nl/assets/digital-audio),
Sci-Fi Sounds (https://kenney.nl/assets/sci-fi-sounds). Fichiers OGG d'origine, non convertis, renommés :

- shoot.ogg ← « Fireball », Julien Matthey, OpenGameArt (source freesound 105016), 2015, CC0 : https://opengameart.org/content/fireball-1 — extrait 0,12→0,72 s rogné du wav original (2 s stéréo), fondu en sortie, mixé mono, converti en OGG Vorbis. Repli synthé maison conservé dans `src/audio.lua` si le fichier est absent.
- hit.ogg ← Impact Sounds « impactGeneric_light_001 » (0,12 s)
- kill.ogg ← Impact Sounds « impactMetal_heavy_002 » (0,12 s)
- dash.ogg ← Digital Audio « phaseJump2 » (0,39 s)
- nova.ogg ← Sci-Fi Sounds « explosionCrunch_002 » (1,26 s)
- levelup.ogg ← Digital Audio « powerUp3 » (1,15 s)
- hurt.ogg ← Impact Sounds « impactMetal_medium_001 » (0,14 s)
- heal.ogg ← Digital Audio « phaserUp2 » (0,42 s)

## Remplacer un son

Remplacer le fichier (OGG Vorbis, durée libre, loop géré par le jeu) en conservant le même nom
(`explore.ogg`, `boss.ogg`, ou un des 8 dans `sfx/`). Si le fichier est absent ou illisible,
`src/audio.lua` retombe automatiquement sur la synthèse respective.