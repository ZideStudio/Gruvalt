# Données et équilibrage

- `balance.json` (toutes les valeurs d'équilibrage), `lang/<code>.json` (une langue par fichier, `"_language"` : son nom dans la liste des paramètres ; chaque clé d'`en.json` traduite dans les autres), `piano_songs.json` (partitions d'Écho et de ses versions électro), `cosmetics.json` (saisons et leurs périodes, skins de chaque onglet : `season`, `dlc` ; animations de déploiement des outils : `<outil>_deploy`), `dev_states.json` et `music_levels.json` (écrits par `tools/`, voir `tools/CLAUDE.md`).
- Export : `include_filter` (`export_presets.cfg`) emporte `data/*.json` ; tout autre fichier lu par `FileAccess` doit y être ajouté.
- **Équilibrage dans `data/balance.json`** : jamais de chiffre de jeu en dur dans le code. Une pépite vaut la valeur de
  son matériau à tous les étages : les plus profonds paient par leurs minerais rares. Valeurs à peu près ×2 d'un minerai
  au suivant (pierre 1 → mithril 250) : l'argent reste modeste (≈ 450 000 cumulés à la fin de la phase 2, jamais plus de
  1 000 milliards en fin de jeu). **Les minerais communs abondent en bas** : la part de chaque minerai décroît en montant,
  et les améliorations (paliers de phase 2, forges, ascenseur) demandent des minerais communs en quantité : le joueur
  redescend les chercher, d'où l'onglet Ascenseur. Par étage (`floors`) : grille,
  cellules à deux blocs (`top`) et à trois (`high`, parmi les `top` ; `"all"` : toutes), boss, minerais, `trials` (ceux qu'il tire, sinon `trial_kinds` de la phase) ; boss (`bosses`) : temps, pépites rouges par face, malus d'un
  épreuve ratée, difficulté des épreuves, `rounds` (tours des quatre faces), `size` (côté du bloc), `trials` (ceux qu'il peut lancer),
  `gold` (pépites dorées par face), `loot` (pépites lâchées à l'explosion) ; `boss_retry` : prix de la remontée vers un boss raté, à chaque échec.
  **Phases** : la phase 1 à la racine, chaque suivante dans `phases.<n>` (ses propres `floor_min`, `last_floor`,
  `elevator_prices`, `bosses`, `floors`, `single_red`, `gold_time`, `trial_kinds`) ; `Economy.data` est la vue de la phase en cours. Amélioration : `tiers`
  (un palier par phase suivante : `max`, son propre prix de départ, croissance, pépites), `per_pickaxe` (la cadence,
  `swing` : réglages complétés par ceux de la pioche en main, `pickaxes[].swing` ; la forge remet son niveau à 0), `caps` (étage atteint → niveau
  maximal, dans sa phase de déblocage) ; `unlocks` : un étage de la phase 1, ou `[phase, étage]`.
- **Besoins vitaux** (`needs`, `Needs`) : par besoin (`food`, `drink`, `sleep`, `bladder`, `bowel`) `start` et `max` (temps de jeu depuis le dernier soulagement, s : la jauge monte de l'un à l'autre), `floor` (étage de la phase 2 qui l'éveille), `relief` (part de jauge rendue), `sit` (durée aux toilettes, s), `gap` (écart [début, jauge pleine] entre deux gargouillis, prouts, flous ou paupières, s), `blur` (durée d'un flou, s), `slow` (marche ralentie de cette part, jauge pleine) ; `critical` (seuil de clignotement), `nap_gap` (attente entre deux dodos, s), `sleep_game_time` (durée d'un mini-jeu du lit, s).
- **Étages** : phase 1 du -13 au -1 (`last_floor`) ; thorium dès le -2. Durées visées (joueur moyen) : phase 1 de 1 h à
  1 h 30 (-13 et -12 4 min, -11 5 min, puis 6), phase 2 de 1 h 30 à 2 h (4,5 min par étage, redescentes comprises), phase
  3 de 2 h à 2 h 30. Tout changement d'équilibrage se vérifie avec
  `python3 tools/balance_sim.py --buys` ; `--solve --write` réécrit les prix d'ascenseur. Le boss du -1 débloque le 0.
- **Phases** (`GameState.phase`, trois prévues, la 3 pas encore faite) : chacune remonte sa propre mine jusqu'au 0 ;
  l'argent, les améliorations et les pépites restent, boss et étages repartent de zéro (`GameState.start_phase`).
  Phase 2 : du -23 au -1, grille 5 × 5 puis volume croissant (`top`, `high`), boss au -20, -15, -10, -5 et -1 ; or
  dès le -19, adamantite dès le -9, mithril lâché par le boss du -1 (`loot`) ; paliers d'améliorations (`tiers`) et
  onglet Ascenseur (`elevator_speed` : ×2 au plus ; descente et montée express `elevator_down`, `elevator_up` : au-delà
  de `elevator.express_after` étages, le trajet dure `express_floors` étages) ; à l'arrivée, « Déjà de retour ? » (`Comeback`).
  TODO phase 3 (`Elevator.press`) : le boss du -1 de la phase 2 donnera le kit de réparation de l'ascenseur.
