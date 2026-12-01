# Salles voisines et vue des autres

- **Salles voisines** : construites par les mêmes constructeurs, `w.rival` rempli. Tout poste qui tourne (process,
  écran, lumières) s'y fige de lui-même (voir `Board`, `Terminal`, `Collector`, `SlotMachine`, `FloorLights`).
- **Salles voisines** (`Neighbors`) : la même salle de chaque côté, devinée par les vitres sales ; son grand écran
  montre un autre joueur, le même toute la partie (`GameState.rivals`). En groupe : le vrai voisin de l'anneau, sa salle à
  sa vraie taille (réglages de sa phase, `Economy.within`), allumée seulement s'il est à notre numéro d'étage (toute
  phase) : sa silhouette noire (`RemoteAvatar`) devant un contre-jour, son grand écran, sa grille ; sinon éteinte.
