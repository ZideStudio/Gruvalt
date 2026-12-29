# Bonus

- **Bonus** (`Bonuses`, dès le -23 de la phase 2 ; réglages : `bonuses` de `balance.json`) : pas de malus, pas d'inventaire (voulu par le
  joueur). Un **bloc bonus** (`BonusBlock`) tombe parfois avec la dalle ; cassé, ses étoiles tournent autour du joueur, puis l'effet part. Un seul à la fois, et aucun bloc bonus tant qu'un
  bonus est en cours, pendant une épreuve ou sur un étage de boss.
- **Bloc** : comme les autres (roche, coups), presque noir ; ce sont ses pépites qui sont des étoiles à cinq branches, plates, un peu épaisses (`Shapes.star`,
  pas de pixels : voulu par le joueur), à la couleur `Bonuses.COLOR` (qu'aucun minerai n'a). Du décor : le bloc cassé, `BonusStars` les emmène autour du joueur (1 s), puis
  en l'air, avec leurs petits sons ; le bonus ne part qu'ensuite (`busy` : en vol ou en cours). Interrompues (ascenseur, épreuve commune), le bloc revient. Il peut être enseveli,
  sauf le tout premier : garanti dès la première dalle du -23, en vue, à hauteur d'yeux, sans attendre leçons ni cartes ; il revient tant qu'il n'est pas cassé (carnet, `Bonuses.FIRST`). Les autres joueurs voient un bloc ordinaire.
- **Effets** : lus là où ils agissent (`w.bonuses.on(id)`, `mult(id)`) : pioche et marche (`Player`, `PlayerMovement`), vente (`Collector` : le ×1,5
  ne compte pas pour le cours de la Bourse), aspistolet et sac (`VacuumStream`, `GameState.overfill`), colonne (`BlockColumn`), extracteur (`Blocks.pour`, `Extractor.keep`) ;
  ici, la Grande aspiration (`BonusSweep`) et le Filon (`BonusVein` : nombre de blocs borné par leur valeur, ambiance de `mood` s, puis
  le décompte des blocs seul).
- **Offert** par une mission globale (`Missions.claim`, `start(id, 2.0)`) : sans bloc ni étoiles, deux fois plus long (Filon : deux fois plus de blocs) ; `refused` dit pourquoi il ne peut pas partir
  ici et maintenant. Seulement pour qui a déjà cassé un bloc bonus.
- **Fin** : temps écoulé, ascenseur, étage reconstruit. Une épreuve commune met en pause (`halted`), puis il reprend. Rien n'est sauvegardé.
- **Carte « Bonus »** (`InfoTips.bonus`, une fois par joueur) : à la fin de son premier bonus. Pendant celui-ci, toutes les cartes attendent (`InfoPanel.hold`) : celle qui était affichée
  s'efface, puis revient, après la carte « Bonus ».
- **En groupe** : `Pose.bonus` ; l'hologramme de qui a un bonus en cours s'enflamme comme le gagnant d'une épreuve (`HologramView.burn`), sans ses faisceaux.
- **Affichage** : grand écran pour tous (`BoardBonus`) ; HUD seulement avec les lunettes RA et leur module `ar_bonus` (`ArBonus`) : sans elles, rien d'un bonus en cours. Salle, musique et sons : `BonusShow`, qui tient l'éclairage comme `SlotShow` (`w.rig.show`).
- **Archives** : la première fois de chaque effet est notée au carnet (`bonus:<effet>`), ce qui ouvre sa fiche au terminal.
- Nouveau bonus : `Bonuses.IDS`, `bonuses` de `balance.json`, `IconBonus.MAPS`, textes `BONUS_<ID>` et `BONUS_<ID>_TEXT`, `tools/balance_bonus.py`.
- Essais : `bonus` à la console (`scripts/ui/console/CLAUDE.md`).
