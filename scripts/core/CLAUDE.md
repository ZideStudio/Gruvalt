# Données pures

- **Édition** (`Edition`) : jeu complet, démo ou bêta fermée (`beta` dans le code, « bêta fermée » dans les textes affichés). `BUILT`, écrite par `make build` le temps de l'export, toujours vide dans le
  dépôt ; la console peut en forcer une (`DevFile`). Une fonction fermée est une ligne de `LOCKS` : le reste du code demande `Edition.locked(id)`, jamais l'édition. Où la partie
  s'arrête : `last_phase`, `over`. Missions globales infaisables dans une édition : dans `LOCKS` aussi (`Feats`).
- **Missions** (`Missions` : progression, réclamation ; réglages `balance.json` « missions » ; dès le -8 de la phase 1), rangées dans `Journal.missions`. Elles avancent par
  `GameState.journal.record(quoi, détail, n)` aux endroits du jeu (une pépite fusionnée compte pour toutes les siennes). 3 épinglées (★) sur le grand écran (`BoardMissions`), au HUD seulement avec
  les lunettes RA (`ArMissions`). Pépites d'une récompense : expulsées par la zone de livraison de la borne (`Dispenser.expel`).
  - **Missions d'étage** (`FloorMissions`) : celles du plus haut étage de mine atteint, hors boss (`Missions.home_floor`) : redescendre, remonter, recharger, affronter un boss ou le rater n'y change
    rien. Un nouvel étage de mine en tire cinq, une par famille (`families`) et une libre, plus la prime de qui les finit toutes (`prime`) ; celles d'avant pas finies s'en vont, les finies restent à
    réclamer. But : la part `goal` de ce qu'un joueur moyen fait à l'étage (table `work`), jamais plus de `goal_max` ; chronométrée (`MissionPace`) : la part `share` du mieux que ses outils
    permettent, le meilleur essai est gardé. **Aucune ne doit pouvoir bloquer** : rien qui dépende de la chance ni d'une épreuve.
  - **Presque obligatoires** (voulu par le joueur) : elles paient ensemble autant que les ventes de l'étage (`pay`, `FloorPay.missions`), et les prix d'ascenseur en tiennent compte : les ignorer rend
    l'étage deux fois plus long. Ce qui ne doit pas grossir avec elles se mesure à la seule part des ventes (`FloorPay.share`, `sales`) : gain et perte d'une épreuve, remontée vers un boss raté.
  - **Missions globales** (`Feats`, `feats` : id → `steps`, [phase, étage d'ouverture, but, récompense, bonus offert]) : séries à paliers (`kind` : ce qu'elles comptent, sur toute la partie,
    `Journal.totals`) et exploits (un nom, un défi). Un palier à la fois ; le suivant s'ouvre une fois le précédent réclamé (`Journal.feats` : id → paliers réclamés) et son étage atteint, brouillé
    d'ici là. `needs` : outil à posséder ; `group` : seulement pour qui a déjà joué à plusieurs (relevées à la fin d'un classement, `TrialRanking.record` ; ni simulées ni calibrées). Au moins une
    ouverture par étage de mine jusqu'au 0 ; un palier demande au plus les deux tiers de ce qui reste à faire dans la phase, sauf le dernier d'une série, prévu pour les prestiges.
  - **Récompense** figée (`pay`) au tirage, ou une fois finie pour une globale (part de ce que paient les missions de l'étage) : rien à gagner à attendre. En argent ou en pépites du minerai le plus rare
    croisé (`Missions.purse`).
  - **Bonus offert** (cinquième valeur d'un palier) : le bonus de la salle, `bonus_time` fois plus long, si le joueur a déjà cassé un bloc bonus et que celui-là est ouvert (`Feats.bonus`). Il choisit son
    moment : « RÉCLAMER » est grisé, avec sa raison (`Missions.blocked`), pendant une épreuve, un boss ou un autre bonus. « Bonne affaire » sur deux paliers au plus : on peut stocker avant de réclamer.
  - **Reset** (fond de la phase 3, chaque prestige : `Missions.restart`) : les missions d'étage s'en vont ; compteurs et paliers restent, une globale finie est rechiffrée au nouvel étage, une globale dont
    l'outil est à racheter se referme jusque-là.
  - « Petit confort » (`props`) retirée, son compteur `record("prop")` gardé pour plus tard. Calage : `balance_sim.py --missions` et `--lazy` (`tools/CLAUDE.md`).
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
