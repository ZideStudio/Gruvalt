# Machine à sous

- **Machine à sous** (`SlotMachine`) : activée au terminal, lancée seulement au levier ; quelques coups (`slot_heat`), puis surchauffe. Son état
  (`State`) se déduit de la partie (`_rest`) dès les rouleaux arrêtés.
- **Surchauffe : machine entièrement éteinte** (voulu par le joueur) : après le dernier coup (perdu : aussitôt ; gagné : une fois son spectacle fini),
  un jet de vapeur, puis plus rien, ni afficheur, ni néons, ni ampoules, ni signes des boutons. Aucun mot ni compte à rebours, nulle part : la durée
  ne se lit qu'au terminal, sur la ligne « Refroidissement » (`slot_cool`, comptée depuis le dernier coup). C'est le carillon du rallumage
  (`synth_slot_ready`, `Sfx.wide`) qui l'annonce, entendu de toute la salle, seulement si le joueur est à l'étage.
- **Mise** (`SlotKey`, `GameState.slot_stake`) : boutons − et + sur la tablette, un cran de `slot.stakes` chacun ; mise maximale selon l'étage le plus
  haut atteint (`slot_bets` de la phase) et l'amélioration « Mise maximale » (`SlotOdds.ceiling`).
- **Afficheur** : la mise, ou le montant du gain, seul : jamais de description de la combinaison (voulu par le joueur), ni de « perdu ». Le montant
  grimpe de zéro au total pendant la sonnerie, de plus en plus vite, et l'atteint sur l'accord final (`SlotShow.CLIMB`, à régler avec
  `sfx_slots.py`), où il bondit ; l'argent, lui, est versé dès l'arrêt des rouleaux.
- **Levier** (`SlotLever`) : saisi quand la machine ne peut pas jouer (surchauffe, rouleaux en marche, trop peu d'argent, éteinte), il bute au
  tiers de sa course (`jam`) : jamais un tirage complet sans effet.
- **Visuel** (`SlotCabinet`, `SlotReels`) : laque noire et brillante (surface `lacquer`), acier anthracite ; le rouge vif est réservé aux néons,
  aux flèches de la ligne de gain, à la mise, au pommeau et aux gros lots de la table. Haut de caisse arrondi (`Shapes.crown`, voulu par le joueur :
  exception aux arêtes vives), que le néon suit en arche. Aucune vitre plate : les rouleaux dépassent de la façade
  derrière une vitre courbe de même axe (elle n'ajoute que les reflets des bandeaux du plafond), entre deux joues ; collision en trois pavés le
  long de la courbe. Rouleaux presque jointifs sur un tambour noir (`CORE`) : on n'en voit jamais ni le revers ni l'intérieur.
- **Symboles** (`SlotSymbol`) : dessinés à la main, pixel par pixel (`MAPS`, une lettre par encre), contour sombre et aplats francs ; rouleaux et
  table des gains les impriment dans une texture affichée aux bords nets (shader `CRISP`), chiffres compris (aucune police n'est nette à cette taille).
  Jamais d'icône vectorielle réduite ni de SubViewport : c'est ce qui les rendait flous. Papier peu lumineux (`SlotShow.REELS`) : plus vif, le bloom
  voile les contours.
- **Lumières** (`SlotShow`) : une seule horloge pour les ampoules, les néons et la salle (`RoomLights`) ; son temps `BEAT` est aussi celui des
  sonneries (`tools/synth/sfx_slots.py`) : les changer ensemble. Salle tamisée pendant le tirage, puis selon le gain (`slot.shows` de
  `balance.json`) trois pulsations dorées, ou toutes les couleurs, plus longtemps pour un gros lot ; rien dans la salle pendant une épreuve, un bonus, un
  boss ou un étage encore éteint. Dans la salle, jamais plus de trois changements par seconde ni de passage au noir (risque épileptique).
- **Sons** : `synth_slot_*`, un cran par symbole qui passe (il ralentit avec les rouleaux) ; une défaite reste silencieuse. Aucun ne s'arrête net :
  chacun s'éteint dans la résonance de la salle (`_hall`, `_fade` de `sfx_slots.py`) et le moteur ralentit en se taisant (`stop_loop` avec un fondu).
- Essais : `slot` à la console (`scripts/ui/console/CLAUDE.md`).
