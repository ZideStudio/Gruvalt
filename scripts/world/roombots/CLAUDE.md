# Roombots

- **Roombot** (`Roombots`, onglet du terminal entre la machine à sous et l'ascenseur, débloqué au -19 de la phase 2) : robots ronds qui
  ramassent les pépites au sol et les vident au collecteur (« explosion » : couvercle soufflé, gerbe de pépites qui filent
  ensuite à sa gueule ; les autres attendent en file derrière, dans l'ordre d'arrivée). Antenne verte, rouge clignotante
  une fois plein. Ils ramassent jusqu'au pied des murs, jamais en hauteur (meubles, blocs). Améliorations : nombre (5 au plus, chaque achat
  tombe de l'extracteur et rebondit), capacité, vitesse, intelligence (0 : un amas au hasard ; 1 : la plus proche ; 2 :
  proche et précieuse ; 3 : chacun son secteur, sans viser la pépite d'un autre). Jamais au-delà des croix au sol
  (les pépites dedans restent au joueur) ; rangés entre le terminal et le mur de l'ascenseur quand il n'y a rien à
  ramasser, pendant une épreuve et à chaque arrivée dans une salle, antenne éteinte ; sur un boss pas encore battu, éteints
  à leur place. On tient debout dessus, bord compris : un seul robot porte le joueur (`RoombotRide`), et passe sous lui
  s'il est sur sa route (le joueur y monte de lui-même). Un bloc qui lui tombe dessus
  l'éjecte (`BlockFall.crush`). Son contenu se perd en changeant d'étage, comme les pépites au sol. Pépite hors
  d'atteinte (il bute seul contre un meuble, ou ne s'en rapproche plus) : abandonnée par toute la flotte tant qu'elle ne
  bouge pas (`Roombots.lost`) ; pris dans la grille, il en saute (`RoombotEscape`). Switch du terminal (`GameState.roombots_off`) :
  arrêtés, ils vont se ranger, antenne éteinte, brosse immobile, et ne ramassent plus rien.
