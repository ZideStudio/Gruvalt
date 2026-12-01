# Borne : collecteurs et livraison

- **Collecteur** : la bouche d'aspiration qui vend les pépites.
- **Stockage personnel** : rempli par le collecteur de stockage (colonne gauche de la borne du terminal, `Kiosk`) ; les achats du terminal
  qui demandent des pépites y puisent (`"fragments"` d'une amélioration dans `balance.json`, × `"fragment_growth"` par
  niveau ; `cost_fragments` d'une pioche). Tout déblocage en demande. Switch de l'onglet collecteur (`GameState.pull_storage`) : la
  puissance d'aspiration va au collecteur de vente ou à celui de stockage, jamais aux deux ; l'autre n'aspire que devant sa bouche.
