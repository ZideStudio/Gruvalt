# Couleurs

Se placer sur sa couleur au sol (`ColorsTrial`, carrés de 2 × 2 dalles ; 5, 10 ou 15 manches enchaînées, musique reprise au début si elle finirait pendant une manche : `Music.replay`) ; plafond à 0 (`RoomTrial.dim`).
Avant chaque manche, même en solo : noir, dalles éteintes (`TrialRoom.place`), joueur posé à un départ tiré (`TrialRoom.spawn` : case libre, loin des murs et de la porte palière), face au centre de la salle, ou au grand écran tout près du centre, jamais le dos à l'écran (il reste en vue) ; aucune case de la couleur à moins de `away` m du départ si possible, jamais sous ses pieds, sans limite plus loin.
En épreuve commune synchrone : départs, motifs et couleurs tirés de la graine, les mêmes pour tous ; la manche dure son décompte pour tous (tenue `hold` s : validée, `TRIAL_COLORS_DONE` ; ou sur la couleur à la fin), puis le noir du replacement, la suivante part au même instant chez tous.
