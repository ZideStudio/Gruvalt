# Données pures

- **Missions** (`Missions`, `balance.json` « missions ») : à chaque nouvel étage atteint, `per_floor` (5) contrats (au plus `open_max`)
  et quelques missions globales (`feats` : id → genre `kind`, but `goal`, difficulté `tier` de 1 à 6, étage d'ouverture `from`,
  outil `needs` ; une fois chacune ; leur onglet s'ouvre d'abord s'il n'y a pas de contrat ; celles du prochain étage, brouillées) ;
  progression par `GameState.journal.record(quoi, détail, n)` aux endroits du jeu ; 3 épinglées (★) sur le grand
  écran (`BoardMissions`, compactes en spectate), jamais au HUD. Récompenses : contrat, part `share` du prix du prochain étage
  à la réclamation, en argent ou en pépites du minerai le plus rare croisé ; mission globale, fixe selon sa difficulté
  (`feat_rewards` : un peu d'argent pour les faciles, thorium, or, adamantite, mithril pour les dures). Pépites expulsées par
  la zone de livraison de la borne (`Dispenser.expel`) ; un clic sur la ligne réclame. `balance_sim.py` les compte
  (`contracts_done`, `feats_done` dans `PLAYER`).
