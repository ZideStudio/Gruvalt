# Ascenseur

- **Objectif** : prix de l'étage suivant, sur l'écran de la cabine ; sur un nouvel étage, caché tant que la porte ne s'est
  pas refermée derrière le joueur (`GameState.objective_seen`), et sur un boss tant qu'il n'est pas battu.
- **Vitesse** : `SPEED` × l'amélioration `elevator_speed` (onglet Ascenseur, phase 2).
- **Express** (`ElevatorExpress`, améliorations `elevator_down` / `elevator_up`) : au-delà de `elevator.express_after` étages,
  le trajet dure `express_floors` étages selon le niveau du sens (1, puis 0,5 au palier de phase 2) et accélère jusqu'au choc. Descente : le joueur flotte jusque sous le plafond ;
  montée : sa vue descend peu à peu jusqu'à l'écrasement, accroupi impossible (`PlayerMovement.squash`) ; pendant la
  chute de fin de phase (`ElevatorCrash`), flou et secousse légers qui montent jusqu'au choc. Arrivée : secousse, flou bref, porte ouverte à coup sûr.
