# Ascenseur

- **Objectif** : prix de l'étage suivant, sur l'écran de la cabine, et dessous les missions de l'étage finies (monter fait perdre les autres) ; sur un nouvel étage, caché tant que la porte ne s'est
  pas refermée derrière le joueur (`GameState.objective_seen`), et sur un boss tant qu'il n'est pas battu.
- **Vitesse** : `SPEED` × l'amélioration `elevator_speed` (onglet Ascenseur, phase 2) ; durée d'un trajet : `Shaft.trip` (16 s par
  étage, 3,5 de plus au-dessus d'un boss, à la vitesse 1), jamais la distance : changer une hauteur sous plafond ne change pas le temps.
- **Express** (`ElevatorExpress`, améliorations `elevator_down` / `elevator_up`) : au-delà de `elevator.express_after` étages,
  le trajet dure `express_floors` étages selon le niveau du sens (1, puis 0,5 au palier de phase 2) et accélère jusqu'au choc. Descente : le joueur flotte jusque sous le plafond ;
  montée : sa vue descend peu à peu jusqu'à l'écrasement, accroupi impossible (`PlayerMovement.squash`) ; pendant la
  chute de fin de phase (`ElevatorCrash`), flou et secousse légers qui montent jusqu'au choc. Arrivée : secousse, flou bref, porte ouverte à coup sûr.
- **Lumière** (`CabinLight`) : une seule couleur par phase pour le plafonnier, les écrans et le texte des touches (`CabinPower.TONES` :
  vert, rouge dès la chute vers la phase 2, jaune du jeu), reprise par le panneau EXIT des salles ; à 30 % en phases 1 et 2,
  le fusible de la lumière étant grillé depuis le début du jeu : il vacille au hasard, longs calmes et salves de creux
  (`CabinFlicker`), jamais en rythme ; le miroir est éclairé comme les murs. La cabine est à elle : parois au calque
  visuel `MineFloor.CABIN`, hors de `ROOM_LIGHTS` (lampes sans ombres : elles traverseraient les parois), sa lampe sur
  ce seul calque ; par la porte, la lumière passe peu à peu, à la mesure de son ouverture (lampes du seuil ; vers
  l'intérieur, faible et courte : le plafonnier garde sa couleur). Calques et
  masques de lampes posés à la construction seulement, jamais changés en cours de partie (le rendu garde des liens
  qu'il ne défait plus : crash à la fermeture). Toute lampe de salle près de la cabine prend `ROOM_LIGHTS`.
  Lumière posée dès la pose de la cabine (`Elevator.place`) : le jeu démarre en pause, sous le menu. Lampes du seuil
  cachées portes fermées (la visibilité, elle, se change sans risque).
- **Tableau électrique** (`FuseBox`, état dans `Fuses` et `GameState.fuses` / `broken` / `screws`) : fin de la phase 2
  seulement (`Fuses.open` : caisse du boss du -1 reçue), notre cabine sous tension. Vraie boîte grise
  fermée ; 4 vis (`FuseScrew`) au tournevis, qui passent par des trous du capot et entrent dans des entretoises,
  dévissées en tournant la vue autour d'elles (`TurnGesture`, sens antihoraire, flèches), restent où on les lâche,
  tombent une fois sorties ; capot (`FuseCover`, charnière à droite) ouvert vers la droite en suivant la vue comme la
  porte du micro-ondes, vissé : il vibre à peine ; vrais trous aux coins (sans vis, on voit au travers) ; cabine en
  route, ouvert et lâché, il se rabat de lui-même, peu à peu (on peut le rouvrir). 3 porte-fusibles (`FuseHolder`) : LUMIÈRE (le fusible grillé
  depuis le début du jeu : rouge aux bouts, puis noir, gris au milieu ; il fume ; phases 1 et 2, la cabine
  n'a que 30 % de sa lumière, vacillante), PORTES (bon fusible : leur verrou tient, au 0 elles forcent sans passer),
  MOTEUR (plombé : il ne se retire pas, l'aide le dit). Cartouches grises ; cabine à l'arrêt, E retire (le fusible
  passe dans l'inventaire et en main, `Player.Tool.FUSE`), pose ou échange ceux de la LUMIÈRE et des PORTES. Le grillé
  aux portes : leur verrou lâche, elles s'ouvrent en grand au 0 ; le bon à la lumière : pleine puissance. Rien ne se
  casse au tournevis : le fusible des portes cède de lui-même quand on les referme à la main au 0 (`FuseBox.blow`,
  `surface/`). Effets sur la cabine (`CabinPower`) : départ refusé fusible sur soi, ou vers le 0 tant que les portes
  ne s'ouvriront pas ; OK alors verrouillé (méta `locked`), l'aide dit
  pourquoi (`CabinPower.refusal`) ; textes de la cabine à la couleur de la phase (`TONES`). Jamais d'icône ni de message d'erreur sur les écrans : l'état se lit à la lumière, à la fumée,
  aux vitres, et l'aide de visée. Dès la phase 3 tout est figé (`Fuses.fixed` : fusibles échangés, pleine lumière, vitres vraies, capot
  cabossé resté ouvert, ni aide ni geste) ;
  au 0, les portes s'y ouvrent en grand, à refermer à la main (`surface/`). Voisins : tableau fermé, inerte.
- **Chute douce** (`ElevatorCrash` soft) : portes refermées à la main au 0 (phase 2 → 3, phase 3 → prestige) ; plus
  longue, décollage, secousses, flou et étourdissement atténués (`SOFT`). Perdue (doomed : sorti au 0 avant de les
  refermer) : aucune phase ne change, la cabine descend la gaine telle qu'elle est, ralentit et reste suspendue
  (`HANG`) jusqu'à sa mort ; le réveil (`DeathFall`) l'arrête.
- **Chute** : cabine éteinte jusqu'au choc (`CabinPower.blackout` : lumière, alarme, écrans, pavé). Par la vitre
  (`CrashShaft`), à toutes les chutes dès la fin de la phase 1 : les étages de maintenance tels qu'ils sont vraiment (salles
  de monitoring, `control/`) ; aux trajets des phases 1 et 2, les vitres les montrent noirs (`Maintenance`). Entre eux, un
  mur nu : ni porte, ni lampe, ni décor (voulu par le joueur). **Hauteurs et ouverture identiques** en chute et aux trajets, à
  toutes les phases (`Shaft`, `ControlRoom.BAY`) : ne jamais les changer d'un seul côté.
- **Fin de la dernière phase** : la chute recommence la phase 3 avec un prestige de plus (`GameState.climb_prestige` :
  jusqu'à `prestige.max`, 13, puis `prestige_extra`, affiché 13⁺ⁿ) ;
  « Bravo… » en petit sur l'écran du prix pendant la chute (`CabinPower.bravo`).
