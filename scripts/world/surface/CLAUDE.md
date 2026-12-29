# Le 0

- **Le 0** (`Surface`, `Economy.is_surface`) : pas un étage de mine, rien n'y est sauvegardé. La cabine sort dans un abri au
  fond d'un cratère ; ses vitres montrent un cratère vert (monde à part dans un SubViewport, même cadrage que le joueur,
  `SurfaceShaders.PORTAL`), alors que le vrai paysage, vu par l'entrebâillement, est mort (terre grise, pierres, arbres
  brûlés, cendres, brume au sol et sur les crêtes, tout autour : `SurfaceShaders.MIST` ; calque `Surface.OUTSIDE`, seul
  éclairé par le soleil). Cratère rectangulaire aux coins arrondis, trop large pour qu'on en voie les côtés ; trois
  arbres près de l'abri, les autres épars. Tout le décor est tiré tout autour de l'abri (derrière aussi, la même
  colline que devant) et aux mêmes places dans les deux mondes : vivant dans le cratère vert, mort dans le vrai. Tout
  ce qui est posé dehors l'est sur la hauteur du maillage (`SurfaceGround.at`), jamais sur la hauteur exacte (au loin,
  elle passe des mètres au-dessus du maillage : objets qui flottent). Herbe (`SurfaceFlora`, sa propre graine) : dense
  près de l'abri, puis jusqu'à la crête en touffes de plus en plus grandes (plus nombreuses en graphismes hauts) ;
  normale vers le ciel et ombre toon adoucie (`SurfaceShaders.GRASS`) ; dans le vrai paysage, brins noirs à peine plus
  rares. Forêt (`SurfaceForest`, tirée après le reste) : arbres épars, une vraie forêt sur les pentes jusqu'au-delà de
  la crête avec ses broussailles (plus dense dès les graphismes moyens), plus de pierres ; feuillus et buissons verts
  dans le cratère vert, arbres nus et épines noires dans le vrai, rien de coloré.
- **Construction** : le paysage des deux mondes (nuages compris) et la forme du sol qu'on foule sont préparés d'avance,
  hors de l'arbre, par tranches de quelques ms par image (`SurfacePrep` : dès 2 s après l'arrivée au -1, `CALM` ; plus
  vite dès que le 0 est demandé à l'ascenseur, `HURRY` ; d'une traite s'il n'y en a pas, console). Toute longue boucle
  de construction du dehors appelle `await n.tick()`. `Surface` n'a plus qu'à les accrocher, une image après l'autre
  (`_land`) ; l'arrivée attend `landed`, les vitres ne mentent pas avant. Dans le monde des vitres, les abris voisins
  n'ont pas de collision (on n'y marche pas).
- **Dehors**, on marche sur le sol tel qu'on le voit : une seule forme, les triangles du terrain jusqu'à la crête, avec
  un pavé à chaque tronc et grosse pierre (`SurfaceGround.shape`, tout en triangles : des milliers de formes à part
  figeraient l'arrivée ; seule exception aux `BoxShape3D`), posée seulement si les portes s'ouvriront en grand
  (`Fuses`) ; murs invisibles juste au-delà de la crête, tout autour (`_rim`) : on peut grimper les pentes, pas les
  passer. Le terrain est troué à l'aplomb de la gaine.
- **Bêta fermée** : la partie s'arrête ici, en phase 2, « Vous n'auriez PAS dû » finie, portes encore closes (`SurfaceArrival._plan` → `EditionEnd`, `scripts/world/ending/CLAUDE.md`).
- **Arrivée** (`SurfaceArrival`) selon le fusible des portes (`Fuses.doors`) : le bon (phase 1, et phase 2 avant
  l'échange) : la porte force (7 %, trois à cinq fois ; dès la première, lumière rouge et orange et bouches
  d'aspiration en marche), alarme, chute très rapide au fond de la phase suivante (`ElevatorCrash` : le joueur flotte
  jusque sous le plafond, jamais au travers, plaqué au sol au choc, puis sonné ; par la vitre, les étages traversés en
  simple décor). Le grillé (échangé en fin de phase 2), et toujours en phase 3 : la phrase des vitres écrite et partie,
  elles s'ouvrent à 85 % (le bord des panneaux du milieu reste à saisir), cabine éteinte (pavé, écrans, tableau),
  bouches qui chassent l'air du dehors (à l'intérieur, rien) et aspirent tout ce que le joueur
  porte vers la plus proche (`ToolStrip`, `items/`). Dehors (`OutsideAir`), décompte caché `surface.outside_death` s,
  irréversible, noir et blanc, flou, paupières, cœur et souffle, puis mort (`DeathFall` : chute sur le côté, yeux
  fermés, « VOUS ÊTES MORT » `DeathScreen`, réveil couché au lit du -1 de sa phase, il se redresse et se lève ;
  tournevis rendu à la caisse refermée, tableau revissé et fusibles à leur place de départ (`Fuses.reset`),
  `outside_deaths` + 1). Dès qu'elles sont ouvertes, de l'intérieur, on les
  referme à la main (`DoorPull` : E ou clic maintenus sur l'embrasure, la vue balayée vers le milieu, en plusieurs coups : elles
  résistent et se rouvrent lentement ; l'aide, la surbrillance et le rappel des boutons du pavé, `CabinPower.by_hand`,
  n'apparaissent qu'après une première mort, mais le geste marche dès la première fois) : verrouillées, leur fusible
  cède (`FuseBox.blow`, phase 2), courant rendu, vitres vraies, fin de la phrase, alarme, chute douce (`ElevatorCrash`
  soft) : phase 2 → phase 3, phase 3 → prestige + 1. Sorti avant de les refermer, il est perdu : le dehors se tait
  (`OutsideAir.shut`) mais le décompte court, la cabine tombe sans fin ni changement de phase (`ElevatorCrash`
  doomed), il y meurt et se réveille au -1 de sa phase, jamais dans la suivante. Sans courant aux portes (partie
  quittée pendant la chute douce) : rien ne bouge, « Sage décision », chute douce.
- **Mots des vitres** (`GlassWords`, dès la phase 2) : une phrase sur les deux panneaux, un bout après l'autre, un
  peu les uns sur les autres (`OVERLAP`), sur une ligne : en flash (d'un coup, au centre, le plus gros possible dans la largeur des portes) ou en défilement (il
  traverse de droite à gauche), durées selon le nombre de mots ; « big » : encore plus gros. Phase 2, toujours les mêmes : « Vous n'auriez » défilé,
  « PAS » en flash et en gros, « dû » défilé avant que les portes s'ouvrent (`say`) ; « Sage » en flash, « décision »
  défilé une fois refermées (`after`). Phase 3 : un message tiré au hasard, jamais deux fois de suite (`MESSAGES`,
  `GameState.glass_said`), sa première moitié avant l'ouverture, la seconde après la fermeture. La phrase est partie
  avant que les portes s'ouvrent (`duration`). Phase 2 : tant qu'elle s'écrit, les vitres scintillent entre le cratère
  vert et le vrai dehors (`lying`), puis ne montrent plus que le vrai ; phase 3 : toujours le vrai. Bordure des lettres : une image figée du cratère vert (prise une fois
  depuis la cabine, ne suit pas la vue).
- **Abris des salles voisines** (`SurfaceShelters`) : en rang de part et d'autre du nôtre, sur son axe et au pas des
  salles de la mine (`Neighbors`), bâtis comme lui (`Surface.housing`), portes palières fermées, rouillées dans le
  vrai paysage ; rien ne pousse sur leurs seuils (`covers`).
- **Ciel** (`SurfaceSky`) : nuages ronds (boules aplaties en amas, plus hautes au milieu) qui dérivent, blancs dans le
  cratère vert, gris d'orage et bas dans le vrai ; orage (`SurfaceStorm`, vrai paysage) : éclairs dans les nuages par
  à-coups (nuages et sol illuminés, tonnerre `synth_thunder_far`), plus rarement un vrai éclair en zigzag qui tombe au
  loin (pied éclairé, claquement `synth_thunder` au retard du son) ; jamais par l'environnement du jeu. Sons du dehors
  (vent, tonnerre : `OutsideAir.heard`) : seulement portes grandes ouvertes, coupés à la fermeture, fondus à la mort.
- **Préchauffe** (`SurfaceWarm`) : une fois le paysage accroché, quelques images hors écran du paysage et du cratère
  vert (portail compris) compilent shaders et ombres pendant la montée, pas à l'arrivée. Le cratère vert se rend déjà
  `PRIME` m de montée avant que les vitres le montrent, à la bonne taille dès la construction.
