# Salle de monitoring (phase 3)

- **Quoi** : en phase 3 (`ControlRoom.on`), l'étage de maintenance de chaque étage (`Maintenance`, tapis noirs des phases 1
  et 2) montre ce qu'il est : une salle de surveillance allumée et déserte. Vue par la baie à chaque trajet de la phase 3, et
  pendant toutes les chutes, dès la fin de la phase 1 (`CrashShaft` : une salle par image, de haut en bas, avec ses murs, `shell`). Pur décor, sans collision.
- **Plan**, vu de la cabine : au centre la trappe fermée et la pile (`ControlPile` : `Economy.heights` de l'étage du dessous,
  à la même taille) ; à gauche (+x) le convoyeur (`ControlBelt`) et sa machine ; à droite (-x) le grand écran de suivi ; des bureaux
  partout où il reste de la place (`ControlDesks._free`). Écrans tournés vers la gaine (-z).
- **Cycle** : les têtes impriment une rangée (hologramme, rayon), la rangée arrivée à la trappe se reforme sur la pile, la
  bande avance ; pile complète : arrêt, voyants verts. Boss, tant qu'il n'est pas battu : le
  bloc du combat lui-même (`BossBlock.statue`, même graine que `BossBlock.make` : roche, pépites, visages, premières rouges) ; convoyeur vide, lumière rougie.
- **Géométrie** : exactement la hauteur de l'étage de maintenance des phases 1 et 2 (`Shaft.roof` : 7 m, 14,5 m au-dessus d'un boss) ;
  même baie aussi (`BAY` : la largeur de la porte palière, 2 m ; `RoomBuilder`).
- **Grand écran** (`ControlScreen`, `ControlPeople`) : argent, titre, prestige, étage en direct, plus haut étage. En groupe : les vrais
  membres (données de membre `u`, `g`, `x` en plus de celles de la liste ; absentes : « — »). Seul : nous, les deux voisins et des
  prisonniers inventés, toujours les mêmes pour une partie.
- **Coût** : tout décor fixe passe par `ControlBatch` (un MultiMesh par matériau), gardé par taille de trappe dans `ControlKit` et
  partagé entre les salles ; les écrans des bureaux sont un shader (`MONITOR`), un seul SubViewport pour le grand écran, rendu
  quand une salle est en vue et qu'il change. Une salle n'est visible et animée que cabine devant (`NEAR`), ou joueur dedans (console `maintenance`). Tout est sur le calque
  `MineFloor.DARK`, matériaux `dark`.
