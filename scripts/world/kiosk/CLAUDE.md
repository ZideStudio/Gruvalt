# Borne : collecteurs et livraison

- **Collecteur** : la bouche d'aspiration qui vend les pépites. Machine industrielle (`CollectorModel`) : carcasse en
  panneaux rivetés (surface `machine`), montants, capot, gueule en retrait d'escalier avec dents, linteau barré de
  bandes « danger », voyants (vert sous tension, ambre à chaque vente, rouge coupé) ; teintes par skin de salle
  (`CollectorSkins.PALETTE`). Conduit (`CollectorPipe`) : tronçons carrés à bagues jusqu'au plafond. Un outil jeté dans sa bouche (ou celle du stockage) est
  avalé sans vente, jamais attiré (lourd) ; l'extracteur le rend (`Items`). Rien ne disparaît à l'entrée d'une
  bouche : une copie garde sa vitesse d'entrée, happée vers le centre de l'ouverture (`throat`) et rapetissée à sa
  mesure, puis droit au fond où seulement elle noircit (`Engulf`, un seul nœud pour toutes, sans tween) ; ensuite le
  conduit du collecteur se gonfle, tronçon par tronçon, par paliers d'un pixel de bloc (plus large et plus lent pour un outil).
- **Livraison** (`Dispenser`) : pépites des missions et objets achetés (seau, aspistolet au déblocage, pioche forgée,
  chaque Roombot), un à un. Repère ambre du HUD (`Hud.delivery`) dès la commande ; la trappe s'ouvre 1 à 2 s
  (`items.deliver_wait`) après que le joueur a quitté l'écran du terminal (`Hud.screen_view`) ; chaque outil sorti a
  son repère (`Hud.mark_item`) jusqu'à ce qu'on le ramasse, `items.mark_time` s au plus.
- **Stockage personnel** : rempli par le collecteur de stockage (colonne gauche de la borne du terminal, `Kiosk`) ; les achats du terminal
  qui demandent des pépites y puisent (`"fragments"` d'une amélioration dans `balance.json`, × `"fragment_growth"` par
  niveau ; `cost_fragments` d'une pioche). Tout déblocage en demande. Switch de l'onglet collecteur (`GameState.pull_storage`) : la
  puissance d'aspiration va au collecteur de vente ou à celui de stockage, jamais aux deux ; l'autre n'aspire que devant sa bouche.
