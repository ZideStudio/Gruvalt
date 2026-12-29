# Données pures

- **Édition** (`Edition`) : jeu complet, démo ou bêta fermée (`beta` dans le code, « bêta fermée » dans les textes affichés). `BUILT`, écrite par `make build` le temps de l'export, toujours vide dans le
  dépôt ; la console peut en forcer une (`DevFile`). Une fonction fermée est une ligne de `LOCKS` : le reste du code demande `Edition.locked(id)`, jamais l'édition. Où la partie
  s'arrête : `last_phase`, `over`. Missions infaisables dans une édition : dans `LOCKS` aussi (`Missions.feat_open`).
- **Missions** (`Missions`, `balance.json` « missions ») : à chaque nouvel étage atteint, `per_floor` (5) contrats (au plus `open_max`)
  et quelques missions globales (`feats` : id → genre `kind`, but `goal`, difficulté `tier` de 1 à 6, étage d'ouverture `from`,
  outil `needs`, `group` : seulement pour qui a déjà joué à plusieurs, `Missions.grouped` ; une fois chacune ; leur onglet s'ouvre d'abord s'il n'y a pas de contrat ; triées : à réclamer, épinglées,
  puis par `tier` (difficulté interne, jamais montrée au joueur) et ordre d'ouverture ; celles du prochain étage, brouillées ;
  les réclamées restent tout en bas, estompées (`Journal.feats`, ordre de réclamation ; contrats : `Journal.claimed`,
  avec ce qu'ils ont rapporté, vidé au tirage du nouvel étage), et une réclamation fait glisser les lignes ; buts calibrés sur `balance_sim.py --missions`, part de ce que fait le joueur moyen d'ici la fin de la
  phase : tier 1 ~20 %, 2 ~30 %, 3 ~40 %, 4 ~50 %, 5 ~60 %, jamais au-delà de ~65 % ; « Petit confort » (`props`)
  retirée, son compteur `record("prop")` gardé pour plus tard) ;
  **reset** (arrivée au fond de la phase 3, à chaque prestige : `Missions.restart`) : contrats et missions globales ouverts, finis ou non, disparaissent sans récompense ; une
  mission des phases 1 ou 2 jamais réclamée se rouvre, à zéro, au même étage de la phase 3 (ou à `again`), les réclamées le restent ;
  progression par `GameState.journal.record(quoi, détail, n)` aux endroits du jeu (missions du groupe : `group_trial`,
  `gold`, `podium`, à la fin d'un classement, `TrialRanking.record`, qui ouvre d'abord celles du groupe ; ni simulées ni calibrées) ; 3 épinglées (★) sur le grand
  écran (`BoardMissions`, compactes en spectate), jamais au HUD. Récompenses : contrat, part `share` du prix du prochain étage
  à la réclamation, en argent ou en pépites du minerai le plus rare croisé ; mission globale, fixe selon sa difficulté
  (`feat_rewards` : un peu d'argent pour les faciles, thorium, or, adamantite, mithril pour les dures) ou la sienne (`reward`, celles de la phase 3 :
  1 à 3 minutes du revenu de l'étage où le joueur moyen la finit). Pépites expulsées par
  la zone de livraison de la borne (`Dispenser.expel`) ; un clic sur la ligne réclame. `balance_sim.py` les compte
  (`contracts_done`, `feats_done` dans `PLAYER`).
- **Cours du marché** (« Bourse » dans le code : `Market`, réglages `balance.json` « market », état dans
  `GameState.market`, sauvegardé ; en groupe, tous les cours changent au même moment, au signal de l'hôte, `MarketSync`, mais chacun a les siens, ses ventes et ses pénuries) : cote x de -1 à 2 par minerai croisé, prix = valeur × (1 + amplitude × x, amplitude de baisse ou de hausse de la
  phase) ; à chaque cycle, lent retour vers 0, bruit (seulement pour ce qui s'est vendu : un minerai jamais vendu ne passe
  jamais sous sa valeur), hausse d'un minerai pas vendu du cycle (s'il sort d'un étage
  atteint de la phase : avec les fenêtres des minerais, celui du bas), baisse de celui qui pèse plus que `share` de
  l'argent encaissé. Ouverte par le Journal « market » (premier
  bloc de cuivre), d'office dès la phase 2 ; pépites rouges et dorées jamais cotées. Prix rond, jamais sous 1. Nouveau
  cours où un prix vu a changé : `GameState.market.news`, un signal sonore au prochain passage au collecteur.
- **Pénurie** (`Shortage`, réglages « market.shortage ») : de temps en temps dès la phase 2, un minerai se vend au moins `mult` fois sa valeur, pendant `last` cycles. Tirée
  seulement si redescendre pour lui vaut le coup : un étage atteint, `reach` plus bas au plus, rapporte alors `gain` fois l'étage le plus haut, trajet compris ; sinon, ou
  face à un boss, elle attend le cycle suivant. Elle suppose des étages voisins aux minerais bien différents (veines : `data/CLAUDE.md`).
- **Vente recommandée** (`MarketAdvice`, réglages « market.advice ») : l'étage et le minerai qui rapportent le plus maintenant : prix moyen d'une pépite de l'étage aux cours du
  moment, moins le temps d'ascenseur (aller et retour) ; l'étage de travail (le plus haut, hors boss) si rien ne le bat de `margin`. Affichage : `SaleBadge`.
- **Carrière** (`TrialHistory`, `Journal.history`, sauvegardée avec le carnet) : les 50 dernières épreuves de salle (hors boss), relevées à leur fin (`RoomTrial._finish`), avec le classement figé d'une épreuve commune (`TrialRanking.snapshot`) ; relue sans confiance (types forcés) ; « Général » : celles de toutes les sauvegardes, les plus récentes (`merge`).
- **Statistiques du groupe** (`GroupStats`, `Journal.group`, sauvegardées avec le carnet, nouvelle partie : à zéro) : affichage seul (Registre › Statistiques › Multijoueur) ; totaux (`KEYS`), joueurs croisés par id Steam (50 au plus, le moins côtoyé part ; pseudo passé par `SafeText`), meilleure place par épreuve commune. Relevés : `GroupWatch` (réseau), hologrammes (coups entendus, emotes vues), `Emotes`, `TrialRanking.record`. Jamais de classe du monde ici (`Trials`, … : dépendance circulaire au chargement).
- **Tableau électrique** (`Fuses`) : fusible de chaque porte-fusible, celui qui a cédé, et ce qui en découle
  (portes, lumière, vitres qui mentent, 0 permis) ; règles de jeu dans `scripts/world/elevator/CLAUDE.md`.
