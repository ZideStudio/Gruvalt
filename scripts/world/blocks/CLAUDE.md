# Blocs et pépites

- **Pépites** : les petits carrés qui sortent des blocs. Classe `Fragment`.
- **Pépites** : jamais plus que `fragment_cap` dans le monde : au plafond, la plus ancienne disparaît (file des
  sorties de `FragmentPool`, en poussière si le joueur est près) ; elles ne
  changent pas d'étage (la cabine avale les siennes au départ, l'étage quitté décharge les autres).
- **Plafond de pépites** : `fragment_cap` par niveau de graphismes (1500, 3500, 5000 : `Economy.fragment_cap()` ; une
  dalle 13×13×5 en donne ~6 800 : les premières cassées partent si on n'aspire pas) ; le réseau accepte le plus haut. Jamais de parcours de tout le pool à chaque image :
  requêtes physiques (`MineFloor.frags` : `in_sphere`, `in_box` ; `fragments_near`), compteur `Fragment.live`, places
  libres `MineFloor.free_slots` (`pool[slot]` stable).
- **Roche des blocs** : elle fonce légèrement avec la rareté de leur minerai, détail discret (`ArtStyle.ROCK_SHADE`, rang dans `balance.json`) ;
  faite de pixels (`ArtStyle.ROCK_PIXELS` par côté : taches, stries et franges, `RockShader`) ; à chaque joint avec un voisin collé, sur chaque face
  visible, l'un déborde sur l'autre, sa texture et son éclat en colonnes de pixels jamais droites, pliées dans les coins rentrants (`RockFringes`,
  via `Blocks.blend` : à rappeler dès que la grille change et quand un bloc se pose ; instance uniforms) ; une frange avance ou recule pixel par
  pixel quand un voisin arrive, casse ou change.
- **Largage** : chaque case reçoit `Economy.heights(f)` blocs (carte `heights` de l'étage, de 0 à `Blocks.MAX_H` = 5 :
  pyramides, croix, anneaux… ; `Wire.MAX_STACK` pareil) ; salle et mobilier de taille fixe (`MineFloor.ROOM_HALF`),
  seul l'extracteur suit la grille (13 × 13 au plus, `Wire.MAX_GRID`). Un bloc enfermé de toutes parts n'est pas rendu
  (`RockFringes.blend`) ; un coup ou une chute ne revoit que le carré 3 × 3 autour de sa cellule (`Blocks.blend(i)`).
- **Pépites endormies** : le moteur ne réveille pas une pépite qui dort quand son appui disparaît ; tout ce qui retire
  ou déplace un bloc réveille celles de sa colonne (`Blocks.wake(i)` : bloc cassé, bloc posé) ou de toute la grille
  (`wake_all` : effondrement, vidage, rechargement).
- **Écrasées** (`BlockFall.crush`) : sous un bloc seul, elles traversent un instant sa colonne (exceptions de
  collision, `Fragment.GHOST`) ; sous la dalle entière, elles ressortent au haut de leur colonne, sans exception (des
  milliers à la fois). En vol (`Fragment.fling`), elles ne heurtent pas les autres pépites.
- **Joueur pris dessous** (`BlockFall.strike`, `blast`) : au contact d'un bloc du largage, il file à l'opposé du centre, au travers
  des blocs, puis garde son élan jusqu'aux murs, où il rebondit (`PlayerMovement.hurl`, `rebound`) ; aucun contrôle
  avant l'atterrissage. Pareil sous un boss et sous la pluie de blocs ; le piano d'Écho repousse seulement (`repel`).
- **Frappe élargie** (`BlockSplash`, amélioration `splash`, phase 2) : un coup frappe aussi les 4 voisins de même hauteur
  (chance jusqu'à 100 %), puis les 4 diagonales en phase 3 ; ces coups-là ne se propagent pas.
- **Brise-colonne** (`BlockColumn`, amélioration `pick_column`, phases 2 et 3) : un coup porté (pas ceux de la frappe élargie) brise
  parfois toute la colonne du bloc frappé (1, 2, 3 %), de haut en bas. **Brise-couche** (`BlockLayer`, `pick_layer`, plus
  rare et plus cher : 0,2, 0,4, 0,6 %) : toute la couche à sa hauteur, en onde depuis lui, `PER_FRAME` blocs par frame
  physique au plus (chaque bloc cassé coûte : une couche 13 × 13 en ~0,5 s). Le brise-couche est tiré avant le brise-colonne.
- **Bonus** (`scripts/world/bonus/CLAUDE.md`) : `drop` y prend le bloc bonus d'une dalle entière (pas `reload` : épreuves), `_break` lance l'effet, une fois la grille à
  jour ; extracteur ouvert : `pour`, chaque case vidée se remplit, sauf si le joueur est dessus ou juste à côté.
- **Outils perdus** (`Items.follow`) : à chaque largage, ils tombent après les blocs, trappes restées ouvertes.
  Un bloc qui tombe sur un outil le projette comme les pépites.
