# Couleurs

Se placer sur sa couleur au sol (`ColorsTrial`, carrés de 2 × 2 dalles ; 5, 10 ou 15 manches, `colors` couleurs selon le niveau : 4, 5 ou 6, distinctes pour un daltonien ; musique reprise au début si elle finirait pendant une manche : `Music.replay`) ; plafond à 0 (`RoomTrial.dim`).
Les manches s'enchaînent sans noir ni replacement, même au départ : le motif change sous les pieds du joueur. Motif et couleur tirés d'après sa position (`_pick`) : la case la plus proche de la couleur demandée est entre `away` et `far` m ; à défaut, la plus éloignée, jamais celle sous ses pieds. `far` doit rester atteignable à la course dans le temps de la manche.
`misses` manches ratées pardonnées (une, au niveau 1 seulement) : « RATÉ ! » en rouge (`TRIAL_COLORS_MISS`), puis la suivante.
En épreuve commune : chacun son sol (motifs au hasard local, exception à la graine commune), mais le même rythme : la manche dure son décompte pour tous (tenue `hold` s : validée, `TRIAL_COLORS_DONE` ; ou sur la couleur à la fin), la suivante part au même instant chez tous, les autres restent visibles.
