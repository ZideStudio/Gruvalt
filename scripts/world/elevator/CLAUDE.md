# Ascenseur

- **Objectif** : prix de l'étage suivant, sur l'écran de la cabine ; sur un nouvel étage, caché tant que la porte ne s'est
  pas refermée derrière le joueur (`GameState.objective_seen`), et sur un boss tant qu'il n'est pas battu.
- **Vitesse** : `SPEED` × l'amélioration `elevator_speed` (onglet Ascenseur, phase 2).
- **Express** (`ElevatorExpress`, améliorations `elevator_down` / `elevator_up`) : au-delà de `elevator.express_after` étages,
  le trajet dure `express_floors` étages selon le niveau du sens (1, puis 0,5 au palier de phase 2) et accélère jusqu'au choc. Descente : le joueur flotte jusque sous le plafond ;
  montée : sa vue descend peu à peu jusqu'à l'écrasement, accroupi impossible (`PlayerMovement.squash`) ; pendant la
  chute de fin de phase (`ElevatorCrash`), flou et secousse légers qui montent jusqu'au choc. Arrivée : secousse, flou bref, porte ouverte à coup sûr.
- **Lumière** (`CabinLight`) : plafonnier selon la phase (`LAMP` : jaune tamisé, rouge tamisé dès la chute vers la
  phase 2, jaune franc), repris par le panneau EXIT des salles ; le miroir est éclairé comme les murs. La cabine est à elle : parois au calque
  visuel `MineFloor.CABIN`, hors de `ROOM_LIGHTS` (lampes sans ombres : elles traverseraient les parois), sa lampe sur
  ce seul calque ; par la porte, la lumière passe peu à peu, à la mesure de son ouverture (lampes du seuil ; vers
  l'intérieur, faible et courte : le plafonnier garde sa couleur). Calques et
  masques de lampes posés à la construction seulement, jamais changés en cours de partie (le rendu garde des liens
  qu'il ne défait plus : crash à la fermeture). Toute lampe de salle près de la cabine prend `ROOM_LIGHTS`.
  Lumière posée dès la pose de la cabine (`Elevator.place`) : le jeu démarre en pause, sous le menu. Lampes du seuil
  cachées portes fermées (la visibilité, elle, se change sans risque).
- **Tableau électrique** (`FuseBox`) : il fume en phase 2 seulement (cabine abîmée par la chute).
