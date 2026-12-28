# STORY.md — Bible narrative (v0 — VALIDÉE PAR DÉLÉGATION, 2026-12-27)

Statut : brouillon rédactionnel validé par délégation (« fait au mieux comme tu le sens ») :
twist culpabilité accepté, protagoniste sans nom (« the nameless one »), lore des 30 objets,
lecture « âmes = fragments de mémoire » retenue. Le câblage code (périmètre N2) est fait :
overlay lore générique (ouverture, inscriptions, boss, ramassage d'objet), épitaphe de mort,
révélation de victoire. Textes in-game : anglais (convention du projet). Ce document : français.

## 1. Prémisses

Le protagoniste se réveille amnésique dans les cryptes d'une cathédrale morte. Il n'a ni
nom, ni passé, ni souvenir de ce qui l'a mené ici. Thème central (GDD §3.1) : **culpabilité
et damnation** — l'univers ne le punit pas, il lui renvoie ce qu'il a fait.

**Lecture diégétique de la méta-monnaie :** les âmes banquées entre les runs sont des
**fragments de mémoire** recueillis à chaque descente. Mourir = perdre le corps, repartir
avec les fragments retenus. La boutique méta (« Upgrades ») = il inscrit ces fragments en
lui-même : les améliorations permanentes sont des souvenirs intériorisés. La boucle
roguelite devient donc narrative, pas seulement mécanique.

## 2. Ton et références

Planescape: Torment (archéologie de soi, dialogues cryptiques) et Amnesia (storytelling
environnemental). Règle d'écriture : **ne jamais tout expliquer** ; les fragments se
contredisent ; le joueur conclut seul. Pas de cutscenes, pas de quêtes explicites.

## 3. Twist (proposition — 4 actes)

- **Acte 1 (étages 1-2)** : le protagoniste explore la cathédrale ; les fragments suggèrent
  un pèlerin ou une victime fuyant un culte. Les ennemis sont « les restés ».
- **Acte 2 (étage 3, avant le boss)** : les fragments se contredisent : le rituel occulte
  n'a pas été subi, il a été **accompli par lui**. Il était le handiqué du culte — celui
  qui scella la cathédrale avec les fidèles dedans.
- **Acte 3 (boss + victoire)** : le boss est le fragment d'âme qu'il a abandonné au cœur de
  la cathédrale pour fuir sa culpabilité. Tuer le boss = le récupérer. Révélation finale :
  les « démons » tués sur trois étages sont les fidèles qu'il a transformés, et chaque âme
  portée était un nom oublié — dont un sien.
- **Acte 4 (étage 4, finale)** : la salle immense réunit les trois boss — et les fragments
  réunis l'apprennent : l'âme « abandonnée » de l'acte 3 n'était pas une. Il l'a scindée en
  trois noms pour porter sa culpabilité seul. La foi qu'il a enterrée (l'Acolyte), la voix
  qu'il a fait taire (le Bedeau), la culpabilité dont il s'est fait (le Confessor). Abattre
  les trois = recomposer l'âme entière ; le troisième nom est le sien, et F10 clôt le run.

## 4. Fragments (brouillon v0) et canaux

Textes in-game proposés (anglais). Canaux : ouverture, inscription (salle marquée), lore
d'objet (panneau), boss, épitaphe (mort), révélation (victoire).

| ID | Canal | Texte (anglais) |
|----|-------|-----------------|
| F01 | Ouverture (début run, étage 1) | You woke without a name. The crypt kept yours. |
| F02 | Inscription (salle au trésor) | Offerings left here were never taken. They were returned. |
| F03 | Inscription (salle de combat marquée) | The faithful did not die. They remained. |
| F04 | Inscription (couloir d'entrée) | Do not pray. It answers prayers here. |
| F05 | Lore d'objet (ember_fang) | Burnt tooth of the first penitent. It still remembers the fire. |
| F06 | Lore d'objet (ghost_chain) | Chain of a vow broken at the altar. The vow survives the break. |
| F07 | Lore d'objet (iron_plate) | Plate of a warden who guarded a door from the inside. |
| F08 | Boss (épithète + ligne) | THE LAST CONFESSOR — You came back. You always come back. |
| F08A | Boss (épithète) | THE ACOLYTE — Buried you once. Will again. |
| F08B | Boss (épithète) | THE BELL-KEEPER — The bell tolls for you. |
| F09 | Épitaphes (pool mort, aléatoire) | The crypt keeps what it is given. / Another name forgotten. / The bell does not ring for you. / Sleep. The descent is patient. |
| F10 | Révélation (victoire) | Every soul you carried was a name you had forgotten. One of them was yours. |
| F11 | Inscription (salle finale, avant les trois boss) | Three keepers, one door. Beyond it, the name he left outside. |
| F12 | Entrée étage 4 (câblé en jeu) | They are all here. All three. |

Reste à écrire plus tard : lore des 29 objets restants (32 items, 3 déjà couverts par F05-F07),
inscriptions supplémentaires,
fragments d'entre-étage. Volontairement court en v0 : le ton se valide avant la masse.

## 5. Mapping de distribution (câblé — périmètre N2)

- **Overlay « lore » générique** : un seul système (texte + minuterie + fondu) réutilisé
  par tous les canaux — ouverture, inscriptions, ligne de boss, révélation.
- **Épitaphes de mort** : ligne ajoutée sous « +X souls » sur l'écran de mort.
- **Lore d'objet** : affiché au ramassage via l'overlay (décision N2 : le panneau
  d'inventaire n'est pas refondu — pas de sélection, pas de pane de détail).
- Salles marquées : flag par salle généré (`r.lore = "F0x"`), déclenché à la première
  entrée (le flag `r.entered` existe déjà).

## 6. Questions ouvertes (tranchées par délégation, 2026-12-27)

1. Twist « culpabilité / pas le héros » : **accepté**.
2. Protagoniste : **sans nom** (« the nameless one »).
3. Lore d'objet : **les 30 d'un coup** (la qualité se juge à la masse courte).
4. Lecture diégétique « âmes = fragments de mémoire » : **acceptée** (boucle roguelite
   narrative : mourir = perdre le corps, repartir avec les fragments retenus).