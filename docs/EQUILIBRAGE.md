# Équilibrage

Écrit par `python3 tools/balance_sim.py --recap` : **ne pas corriger à la main**, les réglages sont dans `data/balance.json`.
Durées d'un joueur moyen simulé, qui n'a pas encore été comparé à de vraies parties (`PLAYER`, `tools/balance_sim.py`).

## Les trois phases

|  | Durée | dont boss | Du premier au dernier étage | Argent gagné | Redescentes pour des pépites | Pénuries qui font redescendre |
|---|---|---|---|---|---|---|
| Phase 1 | 1 h 38 | 17 min | 5,1 → 12,7 min | 33,7K | 0 | 0,0 |
| Phase 2 | 3 h 06 | 42 min | 2,1 → 9,4 min | 2,29M | 1 | 5,2 |
| Phase 3 | 7 h 44 | 1 h 43 | 7,0 → 20,7 min | 17,2M | 7 | 10,3 |

## Déblocages

Étage où l'amélioration s'ouvre, puis moment où le joueur moyen l'achète (temps depuis le début de la phase, boss compris).

|  | Phases 1 et 2 | Phase 3 |
|---|---|---|
| Capacité des gants | phase 1, -13 : 1 min | phase 3, -33 : 1 min |
| Débloquer le seau | phase 1, -12 : 7 min | phase 3, -32 : 8 min |
| Capacité du seau | phase 1, -12 : 8 min | phase 3, -32 : 9 min |
| Vitesse de frappe | phase 1, -12 : 8 min | phase 3, -32 : 10 min |
| pioche cuivre | phase 1, -9 : 22 min | phase 3, -31 : 18 min |
| Ramassage assisté | phase 1, -9 : 23 min | phase 3, -33 : 4 min |
| pioche fer | phase 1, -8 : 30 min | phase 3, -28 : 50 min |
| Vitesse de vidage | phase 1, -8 : 30 min | phase 3, -29 : 41 min |
| Frappe continue | phase 1, -7 : 36 min | phase 3, -29 : 40 min |
| Débloquer l'aspistolet | phase 1, -4 : 56 min | phase 3, -28 : 48 min |
| Portée d'expulsion | phase 1, -4 : 57 min | phase 3, -28 : 51 min |
| Débloquer le sac à dos | phase 1, -3 : 1 h 05 | phase 3, -27 : 56 min |
| Capacité du sac à dos | phase 1, -3 : 1 h 06 | phase 3, -27 : 57 min |
| pioche cobalt | phase 1, -3 : 1 h 10 | phase 3, -27 : 59 min |
| Cadence d'expulsion | phase 1, -3 : 1 h 10 | phase 3, -27 : 59 min |
| Vitesse d'aspiration | phase 1, -3 : 1 h 10 | phase 3, -27 : 1 h 00 |
| Rayon d'écope | phase 1, -3 : 1 h 11 | phase 3, -27 : 1 h 02 |
| Portée d'aspiration | phase 1, -3 : 1 h 12 | phase 3, -27 : 1 h 01 |
| Pépites par écope | phase 1, -3 : 1 h 13 | phase 3, -27 : 1 h 03 |
| pioche thorium | phase 1, -2 : 1 h 19 | phase 3, -24 : 1 h 37 |
| Activer la machine à sous | phase 2, -21 : 10 min | phase 3, -28 : 46 min |
| Mise maximale | phase 2, -21 : 10 min | phase 3, -27 : 1 h 05 |
| Activer le Roombot | phase 2, -19 : 18 min | phase 3, -24 : 1 h 37 |
| Refroidissement | phase 2, -19 : 19 min | phase 3, -23 : 1 h 44 |
| pioche or | phase 2, -18 : 26 min | phase 3, -19 : 2 h 39 |
| Vitesse des rouleaux | phase 2, -18 : 27 min | phase 3, -23 : 1 h 45 |
| Fusion des pépites | phase 2, -16 : 41 min | phase 3, -14 : 3 h 44 |
| Frappe élargie | phase 2, -14 : 54 min | phase 3, -18 : 2 h 49 |
| Lancers avant surchauffe | phase 2, -14 : 54 min | phase 3, -23 : 1 h 45 |
| Vitesse des robots | phase 2, -14 : 55 min | phase 3, -18 : 2 h 49 |
| Vitesse de la cabine | phase 2, -13 : 1 h 01 | phase 3, -26 : 1 h 06 |
| Capacité des robots | phase 2, -13 : 1 h 03 | phase 3, -17 : 3 h 01 |
| Lunettes RA | phase 2, -13 : 1 h 04 | phase 3, -17 : 3 h 03 |
| Lunettes RA : alertes | phase 2, -13 : 1 h 05 | phase 3, -17 : 3 h 03 |
| Descente express | phase 2, -12 : 1 h 09 | phase 3, -22 : 1 h 56 |
| Lunettes RA : missions | phase 2, -12 : 1 h 09 | phase 3, -17 : 3 h 03 |
| Lunettes RA : bourse | phase 2, -12 : 1 h 13 | phase 3, -16 : 3 h 17 |
| Montée express | phase 2, -11 : 1 h 18 | phase 3, -19 : 2 h 39 |
| Lunettes RA : bonus | phase 2, -11 : 1 h 19 | phase 3, -13 : 3 h 58 |
| Nombre de robots | phase 2, -11 : 1 h 21 | phase 3, -13 : 3 h 58 |
| Intelligence des robots | phase 2, -11 : 1 h 22 | phase 3, -13 : 3 h 58 |
| pioche adamantite | phase 2, -9 : 1 h 33 | phase 3, -13 : 3 h 58 |
| Lunettes RA : besoins | phase 2, -9 : 1 h 33 | phase 3, -14 : 3 h 44 |
| Brise-colonne | phase 2, -8 : 1 h 42 | phase 3, -9 : 5 h 02 |
| Lunettes RA : boss | phase 2, -6 : 1 h 58 | phase 3, -16 : 3 h 15 |
| Brise-couche | phase 2, -3 : 2 h 27 | phase 3, -6 : 5 h 54 |
| pioche mithril | - | phase 3, -7 : 5 h 38 |

## Phase 1, étage par étage

Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage.

| Étage | Durée (min) | Ascenseur | Revenu / min | Minerais | Achats du joueur moyen | Redescentes | Missions globales qui s'ouvrent |
|---|---|---|---|---|---|---|---|
| -13 | 5,1 | 10 | 16 | pierre 100 % | Capacité des gants + 4 niveaux |  |  |
| -12 | 5,5 | 86 | 50 | pierre 60 %, cuivre 40 % | Débloquer le seau, Capacité du seau, Vitesse de frappe |  |  |
| -11 | 6,1 | 350 | 85 | pierre 50 %, cuivre 35 %, fer 15 % | 2 niveaux |  |  |
| **-10** | 3,1 | boss |  |  |  |  |  |
| -9 | 6,0 | 380 | 144 | pierre 40 %, cuivre 30 %, fer 20 %, cobalt 10 % | pioche cuivre, Ramassage assisté + 1 niveau |  |  |
| -8 | 7,1 | 420 | 199 | pierre 30 %, cuivre 30 %, fer 25 %, cobalt 15 % | pioche fer, Vitesse de vidage + 1 niveau |  |  |
| -7 | 7,7 | 870 | 287 | fer 30 %, cuivre 25 %, cobalt 23 %, pierre 22 % | Frappe continue + 4 niveaux |  |  |
| -6 | 8,3 | 2 500 | 344 | fer 32 %, cobalt 32 %, cuivre 20 %, pierre 16 % | 1 niveau |  |  |
| **-5** | 5,7 | boss |  |  |  |  |  |
| -4 | 8,9 | 2 700 | 429 | cobalt 46 %, fer 30 %, cuivre 14 %, pierre 10 % | Débloquer l'aspistolet, Portée d'expulsion + 1 niveau |  | Casser 60 blocs<br>Réussir 1 épreuve<br>Ramasser 90 pépites au seau<br>Aspistolet plein |
| -3 | 14,0 | 2 900 | 692 | cobalt 57 %, fer 26 %, cuivre 10 %, pierre 7 % | Débloquer le sac à dos, Capacité du sac à dos, pioche cobalt, Cadence d'expulsion, Vitesse d'aspiration, Rayon d'écope, Portée d'aspiration, Pépites par écope + 2 niveaux |  | Vendre 280 pépites<br>Stocker 60 pépites<br>Acheter 4 améliorations<br>Réclamer 5 missions |
| -2 | 12,7 | 9 200 | 1 325 | cobalt 40 %, thorium 28 %, fer 20 %, cuivre 7 %, pierre 5 % | pioche thorium + 9 niveaux |  | Vider la grille 2 fois<br>Gagner 4 000 en ventes<br>1 tir de loin à l'aspistolet<br>Battre 1 boss |
| **-1** | 8,2 | boss |  |  |  |  | Boss expédié<br>Réussir chaque épreuve |

## Phase 2, étage par étage

Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage.

| Étage | Durée (min) | Ascenseur | Revenu / min | Minerais | Achats du joueur moyen | Redescentes | Missions globales qui s'ouvrent |
|---|---|---|---|---|---|---|---|
| -23 | 2,1 | 3 400 | 603 | pierre 35 %, cuivre 25 %, fer 20 %, cobalt 15 %, thorium 5 % |  |  | Tous les minerais<br>Casser 1 500 blocs |
| -22 | 5,1 | 3 700 | 721 | fer 60 %, pierre 15 %, cuivre 10 %, cobalt 10 %, thorium 5 % |  |  | Vendre 15 000 pépites<br>Réussir 4 épreuves |
| -21 | 6,0 | 4 000 | 1 004 | pierre 30 %, cuivre 28 %, cobalt 22 %, thorium 14 %, fer 6 % | Activer la machine à sous, Mise maximale |  | Jouer 45 fois à la machine<br>1 gros lot<br>Gagner 850 000 en ventes<br>Acheter 25 améliorations |
| **-20** | 3,2 | boss |  |  |  |  | Battre 3 boss<br>Stocker 350 pépites |
| -19 | 6,4 | 4 300 | 1 510 | cobalt 60 %, fer 12 %, pierre 10 %, cuivre 10 %, thorium 5 %, or 3 % | Activer le Roombot, Refroidissement + 1 niveau |  | 1 500 pépites vidées par les Roombots<br>40 s sur un Roombot<br>Vider la grille 10 fois<br>Jouer 85 fois à la machine |
| -18 | 8,5 | 4 600 | 2 858 | fer 30 %, cuivre 20 %, thorium 17 %, pierre 16 %, or 11 %, cobalt 6 % | pioche or, Vitesse des rouleaux + 7 niveaux | 1 pour des pépites, pénurie 100 % | 2 000 pépites vidées par les Roombots<br>Ramasser 700 pépites au seau<br>Vendre 800 pépites en pénurie |
| -17 | 7,6 | 17K | 3 100 | thorium 55 %, fer 14 %, pierre 10 %, cuivre 10 %, cobalt 8 %, or 3 % | 2 niveaux |  | Réclamer 40 missions<br>Casser 1 500 blocs |
| -16 | 8,6 | 21K | 4 335 | cobalt 34 %, fer 24 %, or 24 %, thorium 8 %, cuivre 6 %, pierre 4 % | Fusion des pépites + 1 niveau | pénurie 33 % | 100 s sur un Roombot<br>2 gros lots |
| **-15** | 5,5 | boss |  |  |  |  | Réussir 4 épreuves<br>Vendre 15 000 pépites |
| -14 | 7,8 | 23K | 6 904 | cobalt 46 %, or 30 %, fer 16 %, thorium 8 % | Frappe élargie, Lancers avant surchauffe, Vitesse des robots, Vitesse de frappe + 5 niveaux | pénurie 50 % | Gagner 1 000 000 en ventes<br>4 tirs de loin à l'aspistolet |
| -13 | 8,0 | 25K | 7 942 | or 44 %, fer 30 %, cobalt 22 %, thorium 4 % | Vitesse de la cabine, Capacité des robots, Lunettes RA, Lunettes RA : alertes + 6 niveaux |  | Stocker 1 000 pépites<br>Acheter 24 améliorations |
| -12 | 8,7 | 36K | 10,1K | thorium 64 %, or 22 %, cobalt 12 %, fer 2 % | Descente express, Lunettes RA : missions, Lunettes RA : bourse + 7 niveaux | pénurie 50 % | Vider la grille 9 fois<br>Jouer 80 fois à la machine |
| -11 | 8,3 | 39K | 15,5K | or 50 %, cobalt 38 %, fer 6 %, thorium 6 % | Montée express, Lunettes RA : bonus, Nombre de robots, Intelligence des robots + 10 niveaux | pénurie 33 % | 2 000 pépites vidées par les Roombots<br>Réclamer 30 missions |
| **-10** | 6,0 | boss |  |  |  |  | Battre 2 boss<br>Casser 1 300 blocs |
| -9 | 8,3 | 80K | 15,5K | or 70 %, cobalt 22 %, thorium 6 %, adamantite 2 % | pioche adamantite, Lunettes RA : besoins + 4 niveaux | pénurie 50 % | Réussir 3 épreuves<br>Vendre 15 000 pépites |
| -8 | 9,1 | 86K | 22,4K | thorium 62 %, adamantite 26 %, or 8 %, cobalt 4 % | Brise-colonne, Vitesse de frappe + 10 niveaux | pénurie 33 % | Gagner 950 000 en ventes<br>Ramasser 1 800 pépites au seau |
| -7 | 8,8 | 150K | 26,6K | or 72 %, adamantite 14 %, cobalt 8 %, thorium 6 % | 8 niveaux | pénurie 50 % | Stocker 900 pépites<br>300 s sur un Roombot<br>Réussir 2 épreuves |
| -6 | 9,0 | 210K | 27,6K | thorium 46 %, adamantite 40 %, or 14 % | Lunettes RA : boss + 2 niveaux | pénurie 17 % | Vider la grille 4 fois<br>9 tirs de loin à l'aspistolet |
| **-5** | 6,4 | boss |  |  |  |  | Réclamer 15 missions |
| -4 | 10,5 | 250K | 25,2K | or 68 %, adamantite 30 %, thorium 2 % |  |  | Gagner 600 000 en ventes |
| -3 | 12,0 | 270K | 44,7K | adamantite 52 %, or 26 %, thorium 22 % | Brise-couche + 14 niveaux | pénurie 100 % |  |
| -2 | 9,4 | 390K | 42,4K | or 54 %, adamantite 46 % |  |  | Casser 200 blocs |
| **-1** | 20,5 | boss |  |  |  |  | Boss expédié |

## Phase 3, étage par étage

Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage.

| Étage | Durée (min) | Ascenseur | Revenu / min | Minerais | Achats du joueur moyen | Redescentes | Missions globales qui s'ouvrent |
|---|---|---|---|---|---|---|---|
| -33 | 7,0 | 63 | 27 | pierre 100 % | Capacité des gants, Ramassage assisté + 6 niveaux |  |  |
| -32 | 7,8 | 230 | 51 | pierre 72 %, cuivre 28 % | Débloquer le seau, Capacité du seau, Vitesse de frappe |  | Ramasser 150 pépites au seau |
| -31 | 8,4 | 400 | 114 | cuivre 47 %, pierre 37 %, fer 16 % | pioche cuivre + 1 niveau |  | Casser 100 blocs |
| **-30** | 13,3 | boss |  |  |  |  |  |
| -29 | 8,9 | 430 | 148 | cuivre 62 %, fer 22 %, pierre 16 % | Frappe continue, Vitesse de vidage |  | Réussir 2 épreuves |
| -28 | 9,8 | 870 | 328 | fer 58 %, pierre 24 %, cuivre 11 %, cobalt 7 % | Activer la machine à sous, Débloquer l'aspistolet, pioche fer, Portée d'expulsion + 3 niveaux |  | Jouer 20 fois à la machine |
| -27 | 10,6 | 940 | 1 032 | cuivre 42 %, cobalt 30 %, pierre 20 %, fer 8 % | Débloquer le sac à dos, Capacité du sac à dos, pioche cobalt, Cadence d'expulsion, Vitesse d'aspiration, Portée d'aspiration, Rayon d'écope, Pépites par écope, Mise maximale + 7 niveaux | pénurie 100 % | Vendre 2 500 pépites |
| -26 | 9,6 | 5 500 | 727 | fer 42 %, cobalt 26 %, cuivre 18 %, pierre 14 % | Vitesse de la cabine + 1 niveau |  | Vider la grille 3 fois |
| **-25** | 13,4 | boss |  |  |  |  |  |
| -24 | 14,3 | 5 900 | 1 218 | cobalt 58 %, cuivre 18 %, fer 14 %, pierre 6 %, thorium 4 % | pioche thorium, Activer le Roombot + 4 niveaux |  | 150 pépites vidées par les Roombots |
| -23 | 11,6 | 20K | 2 993 | thorium 34 %, fer 28 %, cuivre 24 %, cobalt 14 % | Refroidissement, Vitesse des rouleaux, Lancers avant surchauffe, Vitesse de frappe + 12 niveaux | pénurie 100 % | Vendre 850 pépites en pénurie |
| -22 | 14,4 | 27K | 2 127 | cobalt 64 %, thorium 21 %, fer 15 % | Descente express |  | Stocker 500 pépites |
| -21 | 13,0 | 32K | 3 175 | thorium 58 %, fer 32 %, cobalt 10 % | 1 niveau | pénurie 83 % | Réclamer 15 missions |
| **-20** | 13,8 | boss |  |  |  |  |  |
| -19 | 12,9 | 35K | 5 455 | cobalt 56 %, or 36 %, thorium 8 % | pioche or, Montée express + 6 niveaux | 2 pour des pépites, pénurie 67 % | Battre 1 boss |
| -18 | 11,2 | 51K | 7 114 | thorium 66 %, or 19 %, cobalt 15 % | Frappe élargie, Vitesse des robots, Vitesse de frappe + 5 niveaux | pénurie 50 % | 12 tirs de loin à l'aspistolet |
| -17 | 15,1 | 88K | 8 557 | or 52 %, cobalt 40 %, thorium 8 % | Capacité des robots, Lunettes RA, Lunettes RA : missions, Lunettes RA : alertes + 3 niveaux | pénurie 50 % | Casser 650 blocs |
| -16 | 14,7 | 95K | 8 461 | thorium 50 %, or 46 %, cobalt 4 % | Lunettes RA : boss, Lunettes RA : bourse |  | 300 s sur un Roombot |
| **-15** | 13,7 | boss |  |  |  |  |  |
| -14 | 12,3 | 100K | 12,7K | or 74 %, thorium 14 %, cobalt 12 % | Fusion des pépites, Lunettes RA : besoins + 16 niveaux |  | Réussir 3 épreuves |
| -13 | 18,2 | 110K | 41,7K | thorium 56 %, adamantite 35 %, or 9 % | pioche adamantite, Nombre de robots, Lunettes RA : bonus, Intelligence des robots, Vitesse de frappe + 38 niveaux | 2 pour des pépites, pénurie 100 % | Gagner 1 500 000 en ventes |
| -12 | 16,0 | 470K | 35,9K | or 76 %, adamantite 22 %, thorium 2 % | 1 niveau | pénurie 50 % | Vendre 4 000 pépites en pénurie |
| -11 | 16,6 | 680K | 58,9K | adamantite 63 %, thorium 37 % | 11 niveaux | pénurie 50 % | 6 000 pépites vidées par les Roombots |
| **-10** | 13,8 | boss |  |  |  |  |  |
| -9 | 16,8 | 790K | 52K | or 50 %, adamantite 50 % | Brise-colonne + 6 niveaux | 1 pour des pépites | Vendre 25 000 pépites |
| -8 | 20,3 | 850K | 75,2K | adamantite 77 %, thorium 23 % | 19 niveaux | pénurie 100 % | Jouer 100 fois à la machine |
| -7 | 16,5 | 1,2M | 108K | or 50 %, mithril 36 %, adamantite 14 % | pioche mithril, Vitesse de frappe + 10 niveaux | pénurie 83 % | Vider la grille 4 fois |
| -6 | 17,5 | 1,9M | 125K | adamantite 72 %, mithril 28 % | Brise-couche + 5 niveaux |  | Stocker 1 500 pépites |
| **-5** | 14,2 | boss |  |  |  |  |  |
| -4 | 19,0 | 2,1M | 162K | mithril 62 %, or 38 % | 24 niveaux | 2 pour des pépites, pénurie 100 % | Casser 1 500 blocs |
| -3 | 18,1 | 2,3M | 130K | mithril 52 %, adamantite 48 % |  |  |  |
| -2 | 20,7 | 3M | 175K | mithril 72 %, or 26 %, adamantite 2 % | 2 niveaux | pénurie 100 % |  |
| **-1** | 20,8 | boss |  |  |  |  |  |

## Machine à sous

Mise maximale par lancer, selon l'étage le plus haut atteint, et ce que la machine ajoute au revenu quand on y joue à chaque recharge.

| Étage | Mise maximale | Gain net |
|---|---|---|
| phase 2, -21 | 420 | +14 % |
| phase 2, -19 | 570 | +13 % |
| phase 2, -18 | 630 | +13 % |
| phase 2, -17 | 840 | +13 % |
| phase 2, -16 | 1 200 | +14 % |
| phase 2, -14 | 1 600 | +14 % |
| phase 2, -13 | 1 800 | +13 % |
| phase 2, -12 | 1 900 | +13 % |
| phase 2, -11 | 2 200 | +13 % |
| phase 2, -9 | 3 000 | +13 % |
| phase 2, -8 | 3 400 | +13 % |
| phase 2, -7 | 3 900 | +13 % |
| phase 2, -6 | 4 500 | +13 % |
| phase 2, -4 | 5 000 | +13 % |
| phase 2, -3 | 5 900 | +13 % |
| phase 2, -2 | 6 800 | +14 % |
| phase 3, -28 | 130 | +11 % |
| phase 3, -27 | 210 | +14 % |
| phase 3, -26 | 300 | +14 % |
| phase 3, -24 | 470 | +13 % |
| phase 3, -23 | 600 | +13 % |
| phase 3, -22 | 620 | +13 % |
| phase 3, -21 | 750 | +13 % |
| phase 3, -19 | 1 100 | +13 % |
| phase 3, -18 | 1 200 | +14 % |
| phase 3, -17 | 1 500 | +13 % |
| phase 3, -16 | 1 700 | +13 % |
| phase 3, -14 | 2 300 | +14 % |
| phase 3, -13 | 4 200 | +16 % |
| phase 3, -12 | 6 000 | +17 % |
| phase 3, -11 | 7 000 | +16 % |
| phase 3, -9 | 7 000 | +15 % |
| phase 3, -8 | 8 100 | +14 % |
| phase 3, -7 | 12K | +14 % |
| phase 3, -6 | 14K | +13 % |
| phase 3, -4 | 17K | +14 % |
| phase 3, -3 | 18K | +13 % |
| phase 3, -2 | 19K | +13 % |

## Bonus

Tirage à chaque dalle ; le premier, garanti, n'est pas compté. Dernière colonne : le plus que rapporte une Bonne affaire à qui a gardé
au stockage les pépites de l'étage entier, vendues à l'aspistolet pendant sa durée.

|  | Un bonus toutes les | Revenu en plus | Vente gardée, au plus |
|---|---|---|---|
| Phase 2 | 18 min | +1.2 % | 37 % du prix de l'étage |
| Phase 3 | 25 min | +1.7 % | 56 % du prix de l'étage |
