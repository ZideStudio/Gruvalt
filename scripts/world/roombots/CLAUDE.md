# Roombots

- **Roombot** (`Roombots`, onglet du terminal entre la machine à sous et l'ascenseur, débloqué au -19 de la phase 2) : robots ronds qui
  ramassent les pépites au sol et les vident au collecteur (« explosion » : couvercle soufflé, gerbe de pépites qui filent
  ensuite à sa gueule ; les autres attendent en file derrière, dans l'ordre d'arrivée). Antenne verte, rouge clignotante
  une fois plein. Ils ramassent jusqu'au pied des murs, jamais en hauteur (meubles, blocs). Améliorations : nombre (chaque achat, le premier
  compris, sort de la livraison et rebondit), capacité, vitesse, intelligence (`RoombotBrain`, cumulative, nom et
  description de chaque niveau au terminal : 0 hasard, un tas au hasard ; 1 proche, la plus proche en distance réelle,
  détour des croix compris ; 2 équipe, jamais la pépite visée par un autre ; 3 précieux, minerais rares et gros tas
  d'abord ; 4 retour, presque plein, ce qui est sur le chemin du collecteur, sinon il rentre se vider). Une cible n'est
  remplacée que par une nettement meilleure. Jamais au-delà des croix au sol (les pépites dedans restent au joueur),
  contournées par un ou deux coins (`RoombotRoute`) ; rangés entre le terminal et le mur de l'ascenseur quand il n'y a rien à
  ramasser, pendant une épreuve et à chaque arrivée dans une salle, antenne éteinte ; sur un boss pas encore battu, éteints
  à leur place. Ils contournent le joueur en anticipant sa trajectoire (`RoombotAvoid`), et
  attendent à distance quand leur but est à ses pieds. On tient debout dessus, bord compris, en marchant dessus : un
  seul robot porte le joueur (`RoombotRide`). Un bloc qui lui tombe dessus
  l'éjecte (`BlockFall.crush`, `RoombotAir`). Son contenu se perd en changeant d'étage, comme les pépites au sol. Pépite hors
  d'atteinte (il bute seul contre un meuble, ou ne s'en rapproche plus) : abandonnée par toute la flotte tant qu'elle ne
  bouge pas (`Roombots.lost`) ; pris dans la grille, il en saute (`RoombotEscape`). Switch du terminal (`GameState.roombots_off`) :
  arrêtés, ils vont se ranger, antenne éteinte, brosse immobile, et ne ramassent plus rien.
