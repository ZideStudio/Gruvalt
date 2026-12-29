# Données et équilibrage

- `balance.json` (toutes les valeurs d'équilibrage), `lang/<code>.json` (une langue par fichier, `"_language"` : son nom dans la liste des paramètres ; chaque clé d'`en.json` traduite dans les autres), `piano_songs.json` (partitions d'Écho et de ses versions électro), `cosmetics.json` (saisons et leurs périodes, skins de chaque onglet : `season`, `dlc` ; animations de déploiement des outils : `<outil>_deploy`), `dev_states.json` et `music_levels.json` (écrits par `tools/`, voir `tools/CLAUDE.md`).
- Export : `include_filter` (`export_presets.cfg`) emporte `data/*.json` ; tout autre fichier lu par `FileAccess` doit y être ajouté.
- **Équilibrage dans `data/balance.json`** : jamais de chiffre de jeu en dur dans le code. Une pépite vaut la valeur de
  son matériau à tous les étages : les plus profonds paient par leurs minerais rares. Valeurs à peu près ×2 d'un minerai
  au suivant (pierre 1 → mithril 250) : l'argent reste modeste (≈ 5 millions gagnés en phase 2, ≈ 35 millions en
  phase 3, dont près de 60 % par les missions ; jamais plus de 1 000 milliards en fin de jeu). **Veines** : dès le -22 de la phase 2 et le -29 de la phase 3, un ou deux minerais font
  plus de la moitié de chaque étage et se font rares juste au-dessus : c'est ce qui rend une pénurie de la Bourse utile (redescendre vendre là où il abonde). Garder la valeur moyenne
  d'une pépite de l'étage et la première apparition de chaque minerai. **Pépites demandées par un achat** : un minerai qui abonde là où il s'ouvre (au moins 15 %
  de l'étage), sinon quelques pépites forcent un aller-retour de plusieurs minutes. Par étage (`floors`) : grille,
  carte des hauteurs `heights` (une chaîne par rangée, un chiffre par case : blocs empilés, de 0, case vide, à 5 ; sans carte, un bloc partout ; formes : `tools/floor_shapes.py`), boss, minerais, `trials` (ceux qu'il tire, sinon `trial_kinds` de la phase) ; boss (`bosses`) : temps, pépites rouges par face, malus d'un
  épreuve ratée, difficulté des épreuves, `rounds` (tours des quatre faces), `size` (côté du bloc), `trials` (ceux qu'il peut lancer),
  `gold` (pépites dorées par face), `loot` (pépites lâchées à l'explosion), `frenzy` (épreuves par salve : quatre faces à la suite, puis `blocks` blocs
  rouges dans la salle, de `boss_block_hits` coups) ; `boss_retry` : prix de la remontée vers un boss raté, à chaque échec, en part de ce que paient les ventes (`FloorPay.sales`).
  `trials` (racine) : réglages de chaque épreuve par niveau (`scripts/world/trials/CLAUDE.md`) ; `trials.frenzy` : la frénésie de salle (chance, nombre d'épreuves), à part du `frenzy` d'un boss et du bonus « Frénésie ».
  **Phases** : chacune dans `phases.<n>`, la 1 comprise (ses propres `floor_min`, `last_floor`,
  `elevator_prices`, `work`, `block_loot`, `bosses`, `floors`, `single_red`, `gold_time`, `trial_kinds`), le commun à la racine ; `Economy.data` : la racine fusionnée avec la phase en cours. Amélioration : `tiers`
  (un palier par phase suivante : `max`, son propre prix de départ, croissance, pépites), `per_pickaxe` (la cadence,
  `swing` : réglages complétés par ceux de la pioche en main, `pickaxes[].swing` ; la forge remet son niveau à 0), `steps` (valeur de chaque
  niveau) ; plafonds par étage dans la phase (`phases.<n>.caps` : id → {étage atteint : niveau maximal}, crans rouges du
  terminal ; avant le premier, le maximum de la phase d'avant, rien après un reset ; en phases 2 et 3, ils étalent les achats jusqu'en haut : sans eux,
  tout s'achète au milieu de la phase, et ses derniers étages n'ont plus qu'un prix d'ascenseur à attendre) ; `unlocks` : un étage de la phase 1, ou `[phase, étage]`.
- **Besoins vitaux** (`needs`, `Needs`) : par besoin (`food`, `drink`, `sleep`, `bladder`, `bowel`) `start` et `max` (temps de jeu depuis le dernier soulagement, s : la jauge monte de l'un à l'autre), `floor` (étage de la phase 2 qui l'éveille), `relief` (part de jauge rendue), `sit` (durée aux toilettes, s), `gap` (écart [début, jauge pleine] entre deux gargouillis, prouts, flous ou paupières, s), `blur` (durée d'un flou, s), `slow` (marche ralentie de cette part, jauge pleine) ; `critical` (seuil de clignotement), `nap_gap` (attente entre deux dodos, s), `sleep_game_time` (durée d'un mini-jeu du lit, s).
- **Étages** : phase 1 du -13 au -1 (`last_floor`) ; pierre seule au -13, cuivre dès le -12, thorium dès le -2. Coups
  (`materials.hits`, moins un par pioche forgée) : pierre 5 à la pioche en bois ; pépites par bloc `block_loot` (4 à 8,
  une de plus à chaque phase). Durées visées (`TARGETS` du simulateur, joueur moyen) : croissantes, jamais un étage plus court que celui d'en dessous (à 1 min près) ;
  phase 1 ~1 h 30, phase 2 ~3 h, phase 3 de 7 h à 8 h, boss compris. Résultat étage par étage : `docs/EQUILIBRAGE.md`. Ce qui fait des
  bosses, ce sont les rafales d'achats (pioche et déblocages au même étage) : les étaler (`unlocks`, coûts) avant de toucher aux prix d'ascenseur, que
  `python3 tools/balance_sim.py --solve --write` recale ensuite (avec `slot_bets` et `work`).
- **Fenêtres des minerais** (phases 2 et 3) : chaque minerai sort sur une bande d'étages, puis disparaît (part 0). Phase 2 : pierre et cuivre jusqu'au -16, fer -11,
  cobalt -7, thorium -3 (en haut : or et adamantite). Phase 3 : pierre -24, cuivre -23, fer -21, cobalt -14, thorium -8, or -2 (en haut : mithril, or
  et adamantite en alternance). Le boss du -1 débloque le 0. **Boss** : le premier de
  chaque phase en 1 tour (`rounds`, les 4 faces), celui du -1 en 3, tous les autres en 2.
- **Machine à sous** (`slot`, `SlotOdds`) : `symbols` (poids et gain de trois pareils, × la mise), `any_bars`, `cherries` : retour moyen de 1,49 fois la mise ; `stakes` : crans des
  boutons − et +, en parts de la mise maximale ; `phases.<n>.slot_bets` : mise maximale par lancer selon l'étage le plus haut atteint (le simulateur la fixe
  pour que la machine rapporte ~13 % de plus que miner, temps passé devant compris) ; améliorations `slot_heat` (lancers avant surchauffe), `slot_cool` (recharge : 300 s, 120 à fond),
  `slot_bet` (× la mise maximale), `slot_speed`. `shows` : gains (× la mise) à partir desquels la salle fête : trois pulsations dorées, toutes les
  couleurs, gros lot (celui que comptent les missions).
- **Missions** (`missions` ; règles : `scripts/core/CLAUDE.md`) : `phases.<n>.work` : ce qu'un joueur moyen fait à chaque étage (colonnes : `missions.work`), d'où viennent buts et montants ; écrite
  par le simulateur avec les prix, jamais corrigée à la main. `pay` (ce que paient les missions d'étage, × les ventes), `prime` (part de la prime), `goal`, `goal_max`, `ore_min` (part des blocs d'un
  minerai pour en demander), `goals` par genre (`of` : colonne suivie, `share`, `least`, `most`, `needs`, `time`), `families`, `rain_chance` et `rain_max` (récompense en pépites, leur nombre au plus) ;
  globales : `feats` (paliers), `feats_pay` (ce qu'elles paient en moyenne, × les missions de l'étage : sert aux prix), `bonus_time`. Changer un but ou un gain : `balance_sim.py --missions` ; `pay`,
  `feats_pay` ou `prime` : `--solve --write`, puis `--lazy`.
- **Bonus** (`bonuses`, `Bonuses`) : `chances` ([temps sans bonus en s, probabilité par dalle]), `first` (le premier, garanti) ; par bonus `at` ([phase, étage]
  d'ouverture), `weight`, `time` (s), `power` (multiplicateur ; Grande aspiration : vitesse des pépites, `batch` par frame) ; `pour` : `delay` avant qu'une case se remplisse, `away` (distance au
  joueur) ; `column` : `every` (s entre deux colonnes) ; `vein` : `share` (valeur ajoutée au plus, en part d'une dalle), `mood` (s d'ambiance), `light` (plafond).
- **Bourse** (`market`, `Market`) : `cycle` (s de jeu entre deux cours), `amplitude` par phase ([baisse, hausse] : écart
  de prix pour une cote de -1, de +1 ; hausse plus forte, sans quoi un minerai du bas ne vaudrait jamais celui du
  haut), `recovery` (retour vers le cours de base à chaque cycle : lent, une baisse dure), `demand` (hausse d'un
  minerai pas vendu du cycle, s'il sort d'un étage atteint de la phase), `noise`, `saturation` (baisse par point de part
  de l'argent du cycle au-delà de `share`), le tout si le cycle a vu au moins `min_sold` pépites vendues ; écrans : pas de flèche sous `steady` de variation, flèche double dès `sharp` ; `tiers` (seuils prix / valeur des 5
  sons de vente), `notice` (m du collecteur où sonne un cours changé) ; `shortage` (`Shortage`, une valeur par
  phase) : `mult` (× la valeur), `every` (cycles d'une pénurie à la suivante), `reach` (étages plus bas au plus), `last` (cycles qu'elle dure), `gain` (ce que doit rapporter la
  redescente, trajet compris) ; `advice` (`MarketAdvice`) : `span` (s de minage sur lesquelles se juge une redescente), `doors` (s de portes et de marche par trajet), `margin`, `reach`. Aspistolet : `send_start`, `send_ramp`
  (`Player.send_gap`) ; pioche : `pick_auto_grace` (s sans bloc visé avant l'arrêt de la frappe continue) ; fusion : `fuse_grow` (grossit la pépite
  fusionnée, en log : `Fragment.grown`) ; pépites au sol : `fragment_cap` (`scripts/world/blocks/CLAUDE.md`) ; seau :
  `bucket_shake` ([rad d'un aller de la vue, s où il compte, s pour que l'efficacité monte de 0 à 1 en secouant, s pour qu'elle retombe] : `BucketShake`, `Bucket.rate`) ; collecteur : `collector_tally`
  (s sans vente avant que son petit écran s'éteigne) ; pioche : `pick_column` (brise-colonne) et `pick_layer` (brise-couche), chance
  par coup, phases 2 et 3. Amélioration `"toggle": true` (frappe continue, lunettes RA `ar_*`) : au maximum, le terminal la coupe ou la
  rend (`GameState.enabled`, `switched_off`).
- **Phases** (`GameState.phase`, trois) : chacune remonte sa propre mine jusqu'au 0 ;
  l'argent, les améliorations et les pépites restent, boss et étages repartent de zéro (`GameState.start_phase`) ; une
  phase `"reset"` (la 3) remet aussi toute la progression à zéro (`GameState._reset_progress`), le connu reste.
  Phase 2 : du -23 au -1, grille 5 × 5, 7 × 7 dès le -18, 9 × 9 dès le -11, structures de 3 blocs au plus, boss au -20, -15, -10, -5 et -1 ; or
  dès le -19, adamantite dès le -9, mithril lâché par le boss du -1 (`loot`) ; paliers d'améliorations (`tiers`) et
  onglet Ascenseur (`elevator_speed` : ×2 au plus ; descente et montée express `elevator_down`, `elevator_up` : au-delà
  de `elevator.express_after` étages, le trajet dure `express_floors[niveau - 1]` étages : 2, puis 1 au palier de phase 2) ; à l'arrivée, « Déjà de retour ? » (`Comeback`).
  Phase 3 (prestige à venir, pas encore de bonus) : du -33 au -1, `"dev": true` (seulement par la console, `floor [auto]
  <étage> 3` ; `Economy.playable`), `"reset"` : pioche en bois, outils à racheter, épreuves de retour au niveau 0 (aucune
  du -33 au -31, puis 1, 2, 3 ; toutes les épreuves dès le -29 : `trial_kinds` de la phase), déblocages propres
  (`unlocks` de la phase, en `[3, étage]`), toute l'échelle des améliorations (niveaux de phase 1 puis paliers `tiers` ; aucun pour le seau : l'aspistolet le relaie).
  Grille 3 × 3, puis 5 (-29), 7 (-24), 9 (-19), 11 (-14), 13 (-6), structures de plus en plus hautes (jusqu'à la dalle
  pleine 13 × 13 × 5 du -2 : 845 blocs, ~6 800 pépites ; salle de taille fixe, les blocs y prennent de la place) ; minerais de la pierre (-33) au mithril (-7) ; boss au -30, -25, -20, -15, -10, -5, -1. TODO (`Elevator.press`) : le boss du -1 de la phase 2 donnera le kit de
  réparation de l'ascenseur, et le 0 de la phase 2 mènera à la phase 3.
