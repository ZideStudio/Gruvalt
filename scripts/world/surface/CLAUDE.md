# Le 0

- **Le 0** (`Surface`, `Economy.is_surface`) : pas un étage de mine, rien n'y est sauvegardé. La cabine sort dans un abri au
  fond d'un cratère ; ses vitres montrent un cratère vert (monde à part dans un SubViewport, même cadrage que le joueur,
  `SurfaceShaders.PORTAL`), alors que le vrai paysage, vu par l'entrebâillement, est mort (terre grise, pierres, arbres
  brûlés, cendres, brume au sol et sur les crêtes : `SurfaceShaders.MIST` ; calque `Surface.OUTSIDE`, seul éclairé par le
  soleil). Cratère rectangulaire aux coins arrondis, trop large pour qu'on en voie les côtés ; trois arbres près de
  l'abri, les autres épars (on sortira dehors en phase 2). La porte force (7 %, trois à cinq fois ; dès la première, lumière rouge et orange et bouches d'aspiration de la cabine
  en marche), alarme et lumière rouge, puis chute très rapide au fond de la phase suivante (`ElevatorCrash` : le joueur flotte jusque sous le
  plafond, jamais au travers, plaqué au sol au choc, puis sonné ; par la vitre, les étages traversés en simple décor,
  portes palières et murs noirs des compartiments). Le terrain est troué à l'aplomb de la gaine.
  Préchauffe (`SurfaceWarm`) : au départ du -1, quelques images hors écran du paysage et du cratère vert (portail compris)
  compilent shaders et ombres pendant la montée, pas à l'arrivée. Le cratère vert se rend déjà `PRIME` m de montée avant que les vitres le
  montrent, à la bonne taille dès la construction : les vitres sont à jour dès leur première image.
