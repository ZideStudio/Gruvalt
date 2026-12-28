# Roombot volant

`FlightTrial` : un Roombot à hélices (`FlyingBot`) porte le joueur, au-dessus du sol, qui vole, `Player.drive` : regard, sa pente comprise, saut pour monter, accroupi pour descendre ; cerceaux (`Hoops`) d'un parcours tracé (boucle autour du milieu, en vagues), tournés dans le sens de la route, bord solide, allumés un à un ; au-dessus du cerceau sans descendre, `CrouchHelp` ; temps tiré de la longueur du parcours ; redescendu, le robot rentre dans l'extracteur.
En épreuve commune : même parcours (`Hoops`, hasard de l'épreuve), parti de la porte palière, même temps pour tous ; porté, le joueur a `Pose.riding` (`FlightTrial.carries`) : son hologramme vole sur un Roombot agrandi, bras et hélices (`FlyingBot.wings`, `HologramBot.flying`).
