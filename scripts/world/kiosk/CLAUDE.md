# Borne : collecteurs et livraison

- **Collecteur** : la bouche d'aspiration qui vend les pépites. Machine industrielle (`CollectorModel`) : carcasse en
  panneaux rivetés (surface `machine`), montants, capot, gueule en retrait d'escalier avec dents, linteau barré de
  bandes « danger », voyants (vert sous tension, ambre à chaque vente, rouge coupé) ; teintes par skin de salle
  (`CollectorSkins.PALETTE`). Conduit (`CollectorPipe`) : tronçons carrés à bagues jusqu'au plafond. Un outil jeté dans sa bouche (ou celle du stockage) est
  avalé sans vente, jamais attiré (lourd) ; l'extracteur le rend (`Items`). Rien ne disparaît à l'entrée d'une
  bouche : une copie garde sa vitesse d'entrée, happée vers le centre de l'ouverture (`throat`) et rapetissée à sa
  mesure, puis droit au fond où seulement elle noircit (`Engulf`, un seul nœud pour toutes, sans tween) ; ensuite le
  conduit du collecteur se gonfle, tronçon par tronçon, par paliers d'un pixel de bloc (plus large et plus lent pour un outil).
  Petit écran de façade (`CollectorTally`), au-dessus de la gueule, à droite des ouïes : somme des ventes en cours, qui
  roule (`Roll`), éteint et remis à zéro après `collector_tally` s sans vente. Missions d'adresse (`_count_shot`) : ventes de loin, à l'aspistolet (`missions.trick_range` m)
  ou lancées à la main (`throw_range` m, `Fragment.thrown`).
- **Cours du marché** (« Bourse » dans le code : `Market`, données ; horloge : `MarketSync`, la même pour tout le groupe, chacun gardant ses cours ; écrans `MarketScreens`, droits, centrés en largeur et en haut des deux flancs du collecteur, à
  son échelle : exception au mobilier de travers) : cours de chaque minerai croisé (prix rond d'une pépite, flèche
  verte ou rouge, double pour un changement brusque : `MarketChart` ; ni en-tête, ni courbe, ni pourcentage, jamais de centimes : `Market.price`, aussi pour la vente) ; jusqu'à 4 minerais, les deux écrans sont pareils ; au-delà, page 1 à gauche, page 2 à droite. Une pépite
  qui vaut plus que sa valeur de base tourne lentement (`NuggetView.spin`). Une pénurie (`Shortage`) n'est jamais mise en avant ici ni dans les lunettes RA : flèche et pépite qui tourne,
  comme toute hausse, et les conseils du terminal (`SaleBadge`) ; la première a sa carte (`InfoTips` « shortage », « Cours du marché impactant »). Ouvert au premier bloc de cuivre (au -12, carte `InfoTips` « copper », repère du HUD sur le premier écran le temps de la carte),
  écrans noirs avant et dans les salles voisines ; la vente encaisse valeur × cours (`Collector`), avec un des 5 sons de vente selon le prix rapporté à la valeur
  (`synth_sell_1` à `5`, seuils `market.tiers`) ; cours changé : `synth_market_news` à l'approche (`market.notice` m) ou à la vente.
- **Livraison** (`Dispenser`) : pépites des missions et objets achetés (seau, aspistolet au déblocage, pioche forgée,
  chaque Roombot), un à un. Repère ambre du HUD (`Hud.delivery`) dès la commande ; la trappe s'ouvre 1 à 2 s
  (`items.deliver_wait`) après que le joueur a quitté l'écran du terminal (`Hud.screen_view`) ; chaque outil sorti a
  son repère (`Hud.mark_item`) jusqu'à ce qu'on le ramasse, `items.mark_time` s au plus.
- **Stockage personnel** : rempli par le collecteur de stockage (colonne gauche de la borne du terminal, `Kiosk`) ; les achats du terminal
  qui demandent des pépites y puisent (`"fragments"` d'une amélioration dans `balance.json`, × `"fragment_growth"` par
  niveau ; `cost_fragments` d'une pioche). Tout déblocage en demande. Les deux collecteurs n'aspirent que devant leur
  bouche, sans amélioration (taille et puissance du collecteur reviendront en prestige).
