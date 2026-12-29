# Salle

- **Étage découvert** (`Arrival`, `Arrival.pending` : pas encore atteint, ou atteint sans que la porte se soit refermée
  derrière le joueur) : comme au tutoriel, salle éteinte (sauf EXIT), sans bloc, grand écran, collecteurs et terminal
  coupés ; à la sortie de la cabine, lumières relancées par à-coups (`RoomLights.ignite`), puis les blocs tombent. Un boss
  fait de même en rouge : seule la couleur des lumières le trahit.
- **Éclairage** (`RoomLights`, `w.rig`) : ses couleurs d'origine sont celles du moment de sa création. Un gain à la machine à sous tient la salle
  (`w.rig.show`, `SlotShow`) : ce qui prend ou change l'éclairage l'arrête d'abord (déjà fait par `RoomLights._init` et `RoomSkin._lights`).
- **Panneau EXIT** : à la couleur de la phase (`CabinLight.tone`), texte blanc, au-dessus des portes palières, côté salle (`RoomBuilder`) ; une faible lampe assortie
  éclaire le mur et le sol autour (notre salle seulement), restée allumée pendant les épreuves (éclairage de secours).
- **Balisage** (`FloorLights`) : croix au sol autour de la grille.
- **Tapis** (`Carpet`) : de la porte palière aux croix, au premier étage de chaque phase (`floor_min`) et aux boss : rouge à celui de
  la phase en cours, bleu à ceux des phases passées (phase 2 : -23 rouge, -13 bleu), noir et rouge aux étages de boss. À peine surélevé, sans collision
  pour le joueur ni les Roombots ; les pépites s'y posent. Galon doré, losanges, franges (graphismes hauts).
