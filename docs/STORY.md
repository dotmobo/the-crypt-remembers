# STORY.md — Bible narrative (draft v0 — EN ATTENTE DE VALIDATION)

Statut : brouillon rédactionnel. **Aucun code narratif n'est câblé.** Ce document est la
proposition de scénario ; il doit être validé (ou corrigé) avant toute intégration in-game.
Textes in-game : anglais (convention du projet). Ce document : français.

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

## 3. Twist (proposition — 3 actes)

- **Acte 1 (étages 1-2)** : le protagoniste explore la cathédrale ; les fragments suggèrent
  un pèlerin ou une victime fuyant un culte. Les ennemis sont « les restés ».
- **Acte 2 (étage 3, avant le boss)** : les fragments se contredisent : le rituel occulte
  n'a pas été subi, il a été **accompli par lui**. Il était le handiqué du culte — celui
  qui scella la cathédrale avec les fidèles dedans.
- **Acte 3 (boss + victoire)** : le boss est le fragment d'âme qu'il a abandonné au cœur de
  la cathédrale pour fuir sa culpabilité. Tuer le boss = le récupérer. Révélation finale :
  les « démons » tués sur trois étages sont les fidèles qu'il a transformés, et chaque âme
  portée était un nom oublié — dont un sien.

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
| F09 | Épitaphes (pool mort, aléatoire) | The crypt keeps what it is given. / Another name forgotten. / The bell does not ring for you. / Sleep. The descent is patient. |
| F10 | Révélation (victoire) | Every soul you carried was a name you had forgotten. One of them was yours. |

Reste à écrire plus tard : lore des 27 objets restants, inscriptions supplémentaires,
fragments d'entre-étage. Volontairement court en v0 : le ton se valide avant la masse.

## 5. Mapping de distribution (câblage code ultérieur, périmètre N2)

- **Overlay « lore » générique** : un seul système (texte + minuterie + fondu) réutilisé
  par tous les canaux — ouverture, inscriptions, ligne de boss, révélation.
- **Épitaphes de mort** : ligne ajoutée sous « +X souls » sur l'écran de mort.
- **Lore d'objet** : ligne en petit caractère sous le nom dans le panneau d'inventaire.
- Salles marquées : flag par salle généré (`r.lore = "F0x"`), déclenché à la première
  entrée (le flag `r.entered` existe déjà).

## 6. Questions ouvertes (pour validation utilisateur)

1. Twist « culpabilité / pas le héros » accepté tel quel, ou autre direction ?
2. Protagoniste sans nom (« the nameless one ») ou un nom donné ?
3. Lore d'objet : les 30 objets d'un coup, ou les 6 d'abord puis le reste ?
4. Lecture diégétique « âmes = fragments de mémoire » acceptée (boucle roguelite
   narrative) ?