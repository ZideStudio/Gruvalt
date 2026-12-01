# Données et équilibrage

- `balance.json` (toutes les valeurs d'équilibrage), `lang/<code>.json` (une langue par fichier, `"_language"` : son nom dans la liste des paramètres ; chaque clé d'`en.json` traduite dans les autres), `piano_songs.json` (partitions d'Écho et de ses versions électro), `cosmetics.json` (saisons et leurs périodes, skins de chaque onglet : `season`, `dlc` ; animations de déploiement des outils : `<outil>_deploy`), `dev_states.json` et `music_levels.json` (écrits par `tools/`, voir `tools/CLAUDE.md`).
- Export : `include_filter` (`export_presets.cfg`) emporte `data/*.json` ; tout autre fichier lu par `FileAccess` doit y être ajouté.
- **Équilibrage dans `data/balance.json`** : jamais de chiffre de jeu en dur dans le code. Une pépite vaut la valeur de
  son matériau à tous les étages : les plus profonds paient par leurs minerais rares. Par étage (`floors`) : grille,
  cellules à deux blocs (`top`) et à trois (`high`, parmi les `top` ; `"all"` : toutes), boss, minerais, `events` (ceux qu'il tire, sinon `event_kinds` de la phase) ; boss (`bosses`) : temps, pépites rouges par face, malus d'un
  événement raté, difficulté des événements, `rounds` (tours des quatre faces), `size` (côté du bloc), `events` (ceux qu'il peut lancer),
  `gold` (pépites dorées par face), `loot` (pépites lâchées à l'explosion) ; `boss_retry` : prix de la remontée vers un boss raté, à chaque échec.
  **Phases** : la phase 1 à la racine, chaque suivante dans `phases.<n>` (ses propres `floor_min`, `last_floor`,
  `elevator_prices`, `bosses`, `floors`, `single_red`, `gold_time`, `event_kinds`) ; `Economy.data` est la vue de la phase en cours. Amélioration : `tiers`
  (un palier par phase suivante : `max`, son propre prix de départ, croissance, pépites), `caps` (étage atteint → niveau
  maximal, dans sa phase de déblocage) ; `unlocks` : un étage de la phase 1, ou `[phase, étage]`.
- **Étages** : phase 1 du -13 au -1 (`last_floor`) ; thorium dès le -2. Durées visées (au plus, joueur moyen) : -13 5 min,
  -12 7 min, -11 10 min, puis 15 min ; phase 2 : 20 min par étage. Tout changement d'équilibrage se vérifie avec
  `python3 tools/balance_sim.py --buys` ; `--solve --write` réécrit les prix d'ascenseur. Le boss du -1 débloque le 0.
- **Phases** (`GameState.phase`, trois prévues, la 3 pas encore faite) : chacune remonte sa propre mine jusqu'au 0 ;
  l'argent, les améliorations et les pépites restent, boss et étages repartent de zéro (`GameState.start_phase`).
  Phase 2 : du -23 au -1, grille 5 × 5 puis volume croissant (`top`, `high`), boss au -20, -15, -10, -5 et -1 ; or
  dès le -19, adamantite dès le -9, mithril lâché par le boss du -1 (`loot`) ; paliers d'améliorations (`tiers`) et
  extracteur (onglet du terminal, `caps` : au maximum dès le -4) ; à l'arrivée, « Déjà de retour ? » (`Comeback`).
  TODO phase 3 (`Elevator.press`) : le boss du -1 de la phase 2 donnera le kit de réparation de l'ascenseur.
