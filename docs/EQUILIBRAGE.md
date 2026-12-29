# Équilibrage

Écrit par `python3 tools/balance_sim.py --recap` : **ne pas corriger à la main**, les réglages sont dans `data/balance.json`.
Durées d'un joueur moyen simulé, qui n'a pas encore été comparé à de vraies parties (`PLAYER`, `tools/balance_sim.py`).

## Les trois phases

|  | Durée | dont boss | Du premier au dernier étage | Argent gagné | dont missions | Redescentes pour des pépites | Pénuries qui font redescendre |
|---|---|---|---|---|---|---|---|
| Phase 1 | 1 h 39 | 17 min | 5,1 → 12,1 min | 69K | 38,5K | 0 | 0,0 |
| Phase 2 | 2 h 56 | 42 min | 3,9 → 9,5 min | 4,99M | 2,96M | 1 | 5,2 |
| Phase 3 | 7 h 17 | 1 h 43 | 5,7 → 17,4 min | 34,9M | 20,7M | 7 | 10,3 |

## Sans les missions

La même partie, sans réclamer les missions d'étage, puis sans aucune. Entre parenthèses : ce que devient un étage de mine, en médiane, dès
l'ouverture des missions.

|  | Missions faites | Sans celles d'étage | Sans aucune |
|---|---|---|---|
| Phase 1 | 1 h 39 | 2 h 24 (×1,8) | 2 h 44 (×2,1) |
| Phase 2 | 2 h 56 | 5 h 00 (×2,0) | 5 h 55 (×2,3) |
| Phase 3 | 7 h 17 | 12 h 21 (×1,9) | 14 h 23 (×2,4) |

## Déblocages

Étage où l'amélioration s'ouvre, puis moment où le joueur moyen l'achète (temps depuis le début de la phase, boss compris).

|  | Phases 1 et 2 | Phase 3 |
|---|---|---|
| Capacité des gants | phase 1, -13 : 1 min | phase 3, -33 : 1 min |
| Débloquer le seau | phase 1, -12 : 7 min | phase 3, -32 : 7 min |
| Capacité du seau | phase 1, -12 : 8 min | phase 3, -32 : 8 min |
| Vitesse de frappe | phase 1, -12 : 8 min | phase 3, -32 : 9 min |
| pioche cuivre | phase 1, -9 : 22 min | phase 3, -31 : 16 min |
| Ramassage assisté | phase 1, -9 : 23 min | phase 3, -33 : 3 min |
| pioche fer | phase 1, -8 : 30 min | phase 3, -28 : 46 min |
| Vitesse de vidage | phase 1, -8 : 30 min | phase 3, -31 : 16 min |
| Frappe continue | phase 1, -7 : 36 min | phase 3, -29 : 37 min |
| Débloquer l'aspistolet | phase 1, -4 : 57 min | phase 3, -28 : 45 min |
| Portée d'expulsion | phase 1, -4 : 58 min | phase 3, -28 : 48 min |
| Cadence d'expulsion | phase 1, -4 : 58 min | phase 3, -27 : 56 min |
| pioche cobalt | phase 1, -4 : 1 h 00 | phase 3, -27 : 55 min |
| Vitesse d'aspiration | phase 1, -4 : 1 h 00 | phase 3, -27 : 57 min |
| Rayon d'écope | phase 1, -4 : 1 h 00 | phase 3, -27 : 57 min |
| Débloquer le sac à dos | phase 1, -3 : 1 h 08 | phase 3, -27 : 52 min |
| Capacité du sac à dos | phase 1, -3 : 1 h 09 | phase 3, -27 : 53 min |
| Portée d'aspiration | phase 1, -3 : 1 h 10 | phase 3, -27 : 56 min |
| Pépites par écope | phase 1, -3 : 1 h 11 | phase 3, -27 : 58 min |
| pioche thorium | phase 1, -2 : 1 h 21 | phase 3, -24 : 1 h 33 |
| Activer la machine à sous | phase 2, -21 : 11 min | phase 3, -28 : 44 min |
| Mise maximale | phase 2, -21 : 11 min | phase 3, -27 : 1 h 01 |
| Activer le Roombot | phase 2, -19 : 21 min | phase 3, -24 : 1 h 33 |
| Refroidissement | phase 2, -19 : 21 min | phase 3, -23 : 1 h 43 |
| pioche or | phase 2, -18 : 28 min | phase 3, -19 : 2 h 36 |
| Vitesse des rouleaux | phase 2, -18 : 29 min | phase 3, -23 : 1 h 43 |
| Fusion des pépites | phase 2, -16 : 40 min | phase 3, -14 : 3 h 37 |
| Frappe élargie | phase 2, -14 : 51 min | phase 3, -18 : 2 h 45 |
| Lancers avant surchauffe | phase 2, -14 : 51 min | phase 3, -23 : 1 h 43 |
| Vitesse des robots | phase 2, -14 : 52 min | phase 3, -19 : 2 h 38 |
| Vitesse de la cabine | phase 2, -13 : 58 min | phase 3, -26 : 1 h 02 |
| Capacité des robots | phase 2, -13 : 1 h 01 | phase 3, -18 : 2 h 49 |
| Lunettes RA | phase 2, -13 : 1 h 01 | phase 3, -17 : 3 h 00 |
| Lunettes RA : alertes | phase 2, -13 : 1 h 02 | phase 3, -17 : 3 h 02 |
| Descente express | phase 2, -12 : 1 h 05 | phase 3, -22 : 1 h 53 |
| Lunettes RA : missions | phase 2, -12 : 1 h 06 | phase 3, -17 : 3 h 00 |
| Lunettes RA : bourse | phase 2, -12 : 1 h 08 | phase 3, -16 : 3 h 12 |
| Montée express | phase 2, -11 : 1 h 13 | phase 3, -19 : 2 h 36 |
| Nombre de robots | phase 2, -11 : 1 h 13 | phase 3, -17 : 2 h 58 |
| Lunettes RA : bonus | phase 2, -11 : 1 h 14 | phase 3, -13 : 3 h 53 |
| Intelligence des robots | phase 2, -11 : 1 h 16 | phase 3, -14 : 3 h 40 |
| pioche adamantite | phase 2, -9 : 1 h 28 | phase 3, -13 : 3 h 52 |
| Lunettes RA : besoins | phase 2, -9 : 1 h 30 | phase 3, -14 : 3 h 38 |
| Brise-colonne | phase 2, -8 : 1 h 38 | phase 3, -9 : 4 h 50 |
| Lunettes RA : boss | phase 2, -6 : 1 h 53 | phase 3, -16 : 3 h 11 |
| Brise-couche | phase 2, -3 : 2 h 20 | phase 3, -6 : 5 h 36 |
| pioche mithril | - | phase 3, -7 : 5 h 20 |

## Phase 1, étage par étage

Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage.

| Étage | Durée (min) | Ascenseur | Missions d'étage | Ventes / min | Minerais | Achats du joueur moyen | Redescentes | Missions globales qui s'ouvrent |
|---|---|---|---|---|---|---|---|---|
| -13 | 5,1 | 10 | - | 16 | pierre 100 % | Capacité des gants + 4 niveaux |  |  |
| -12 | 5,5 | 86 | - | 50 | pierre 60 %, cuivre 40 % | Débloquer le seau, Capacité du seau, Vitesse de frappe |  |  |
| -11 | 6,1 | 350 | - | 85 | pierre 50 %, cuivre 35 %, fer 15 % | 2 niveaux |  |  |
| **-10** | 3,1 | boss |  |  |  |  |  |  |
| -9 | 7,0 | 530 | - | 144 | pierre 40 %, cuivre 30 %, fer 20 %, cobalt 10 % | pioche cuivre, Ramassage assisté + 1 niveau |  |  |
| -8 | 6,8 | 1 600 | 1 011 | 222 | pierre 30 %, cuivre 30 %, fer 25 %, cobalt 15 % | pioche fer, Vitesse de vidage + 4 niveaux |  | Mineur I : casse 150 blocs<br>Écopeur I : ramasse 700 pépites au seau |
| -7 | 8,7 | 4 100 | 1 704 | 287 | fer 30 %, cuivre 25 %, cobalt 23 %, pierre 22 % | Frappe continue + 1 niveau |  | Vendeur I : vends 1 000 pépites<br>Assidu I : finis les missions de 3 étages |
| -6 | 7,9 | 5 800 | 2 499 | 353 | fer 32 %, cobalt 32 %, cuivre 20 %, pierre 16 % | 2 niveaux |  | Survivant I : réussis 3 épreuves<br>Chasseur I : bats 2 boss |
| **-5** | 5,7 | boss |  |  |  |  |  |  |
| -4 | 11,1 | 6 300 | 3 325 | 505 | cobalt 46 %, fer 30 %, cuivre 14 %, pierre 10 % | Débloquer l'aspistolet, Portée d'expulsion, Cadence d'expulsion, pioche cobalt, Vitesse d'aspiration, Rayon d'écope + 2 niveaux |  | Grand ménage I : vide la grille 35 fois<br>Fortune I : gagne 12 000 en ventes<br>Plein à craquer : remplis l'aspirateur jusqu'au bout |
| -3 | 11,4 | 13K | 6 211 | 741 | cobalt 57 %, fer 26 %, cuivre 10 %, pierre 7 % | Débloquer le sac à dos, Capacité du sac à dos, Portée d'aspiration, Pépites par écope + 3 niveaux |  | Économe I : stocke 220 pépites |
| -2 | 12,1 | 25K | 11,8K | 1 325 | cobalt 40 %, thorium 28 %, fer 20 %, cuivre 7 %, pierre 5 % | pioche thorium + 7 niveaux |  | Tireur d'élite I : vends 5 pépites tirées à l'aspistolet de 10 m<br>Expéditif I : bats 1 boss avec au moins un quart du temps restant |
| **-1** | 8,2 | boss |  |  |  |  |  |  |

## Phase 2, étage par étage

Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage.

| Étage | Durée (min) | Ascenseur | Missions d'étage | Ventes / min | Minerais | Achats du joueur moyen | Redescentes | Missions globales qui s'ouvrent |
|---|---|---|---|---|---|---|---|---|
| -23 | 3,9 | 5 300 | 2 185 | 603 | pierre 35 %, cuivre 25 %, fer 20 %, cobalt 15 %, thorium 5 % |  |  | Mineur II : casse 750 blocs<br>Sans filet : bats un boss sans rater une seule épreuve (+ Frénésie ×2) |
| -22 | 6,0 | 7 500 | 2 978 | 721 | fer 60 %, pierre 15 %, cuivre 10 %, cobalt 10 %, thorium 5 % |  |  | Grand ménage II : vide la grille 55 fois<br>Survivant II : réussis 7 épreuves |
| -21 | 5,3 | 11K | 4 909 | 1 004 | pierre 30 %, cuivre 28 %, cobalt 22 %, thorium 14 %, fer 6 % | Activer la machine à sous, Mise maximale |  | Vendeur II : vends 5 500 pépites<br>Flambeur I : joue 15 fois à la machine à sous |
| **-20** | 3,2 | boss |  |  |  |  |  |  |
| -19 | 6,3 | 12K | 7 134 | 1 510 | cobalt 60 %, fer 12 %, pierre 10 %, cuivre 10 %, thorium 5 %, or 3 % | Activer le Roombot, Refroidissement + 1 niveau |  | Assidu II : finis les missions de 12 étages<br>Chasseur II : bats 5 boss |
| -18 | 6,2 | 18K | 12,9K | 3 007 | fer 30 %, cuivre 20 %, thorium 17 %, pierre 16 %, or 11 %, cobalt 6 % | pioche or, Vitesse des rouleaux + 7 niveaux | 1 pour des pépites, pénurie 100 % | Fortune II : gagne 100 000 en ventes<br>Dresseur I : vends 125 pépites par Roombot |
| -17 | 6,4 | 43K | 19,1K | 3 252 | thorium 55 %, fer 14 %, pierre 10 %, cuivre 10 %, cobalt 8 %, or 3 % | 2 niveaux |  | Mineur III : casse 1 200 blocs (+ Frénésie ×2)<br>Trader I : vends 700 pépites en pénurie |
| -16 | 7,1 | 53K | 26K | 4 459 | cobalt 34 %, fer 24 %, or 24 %, thorium 8 %, cuivre 6 %, pierre 4 % | Fusion des pépites + 1 niveau | pénurie 33 % | Flambeur II : joue 50 fois à la machine à sous<br>Constellation I : découvre 4 bonus de la salle différents |
| **-15** | 5,5 | boss |  |  |  |  |  |  |
| -14 | 7,9 | 80K | 40,9K | 6 906 | cobalt 46 %, or 30 %, fer 16 %, thorium 8 % | Frappe élargie, Lancers avant surchauffe, Vitesse des robots, Vitesse de frappe + 4 niveaux | pénurie 50 % | Vendeur III : vends 12 500 pépites (+ Grande aspiration ×2)<br>Invaincu I : réussis 3 épreuves d'affilée<br>Virtuose : réussis l'épreuve du piano sans une fausse note (+ Turbo ×2) |
| -13 | 7,2 | 100K | 53,7K | 7 942 | or 44 %, fer 30 %, cobalt 22 %, thorium 4 % | Vitesse de la cabine, Capacité des robots, Lunettes RA, Lunettes RA : alertes + 6 niveaux |  | Grand ménage III : vide la grille 65 fois (+ Extracteur ouvert ×2)<br>Économe II : stocke 600 pépites |
| -12 | 7,2 | 110K | 65,7K | 10,1K | thorium 64 %, or 22 %, cobalt 12 %, fer 2 % | Descente express, Lunettes RA : missions, Lunettes RA : bourse + 7 niveaux | pénurie 50 % | Assidu III : finis les missions de 18 étages (+ Filon ×2)<br>Gros lot I : décroche 1 fois le gros lot à la machine à sous |
| -11 | 8,4 | 180K | 101K | 15,5K | or 50 %, cobalt 38 %, fer 6 %, thorium 6 % | Montée express, Nombre de robots, Lunettes RA : bonus, Intelligence des robots + 10 niveaux | pénurie 33 % | Survivant III : réussis 10 épreuves<br>Fortune III : gagne 600 000 en ventes (+ Bonne affaire ×2) |
| **-10** | 6,0 | boss |  |  |  |  |  |  |
| -9 | 8,5 | 230K | 109K | 16,1K | or 70 %, cobalt 22 %, thorium 6 %, adamantite 2 % | pioche adamantite, Lunettes RA : besoins + 6 niveaux | pénurie 50 % | Mineur IV : casse 2 500 blocs (+ Brise-colonne ×2)<br>Dresseur II : vends 1 400 pépites par Roombot |
| -8 | 8,6 | 330K | 174K | 23,3K | thorium 62 %, adamantite 26 %, or 8 %, cobalt 4 % | Brise-colonne, Vitesse de frappe + 9 niveaux | pénurie 33 % | Chasseur III : bats 7 boss<br>Trader II : vends 3 500 pépites en pénurie (+ Filon ×2) |
| -7 | 8,7 | 430K | 203K | 27,8K | or 72 %, adamantite 14 %, cobalt 8 %, thorium 6 % | 9 niveaux | pénurie 50 % | Grand ménage IV : vide la grille 75 fois<br>Vendeur IV : vends 30 000 pépites |
| -6 | 8,9 | 510K | 220K | 29,5K | thorium 46 %, adamantite 40 %, or 14 % | Lunettes RA : boss + 2 niveaux | pénurie 17 % | Flambeur III : joue 150 fois à la machine à sous<br>Raz-de-marée I : vends 120 pépites en 10 secondes (+ Grande aspiration ×2) |
| **-5** | 6,4 | boss |  |  |  |  |  |  |
| -4 | 9,0 | 560K | 230K | 27,5K | or 68 %, adamantite 30 %, thorium 2 % | 1 niveau |  | Assidu IV : finis les missions de 23 étages<br>Fortune IV : gagne 1 700 000 en ventes |
| -3 | 9,4 | 710K | 385K | 46,9K | adamantite 52 %, or 26 %, thorium 22 % | Brise-couche + 12 niveaux | pénurie 100 % | Dresseur III : vends 4 500 pépites par Roombot<br>Chauffeur I : reste 60 secondes en tout debout sur un Roombot (+ Turbo ×2) |
| -2 | 9,5 | 900K | 387K | 46,3K | or 54 %, adamantite 46 % | 1 niveau |  | Tireur d'élite II : vends 25 pépites tirées à l'aspistolet de 10 m (+ Aspistolet survolté ×2)<br>Marteau-piqueur I : casse 60 blocs en 60 secondes |
| **-1** | 20,5 | boss |  |  |  |  |  |  |

## Phase 3, étage par étage

Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage.

| Étage | Durée (min) | Ascenseur | Missions d'étage | Ventes / min | Minerais | Achats du joueur moyen | Redescentes | Missions globales qui s'ouvrent |
|---|---|---|---|---|---|---|---|---|
| -33 | 5,7 | 160 | 102 | 28 | pierre 100 % | Capacité des gants, Ramassage assisté + 7 niveaux |  | Grand ménage V : vide la grille 85 fois |
| -32 | 7,7 | 630 | 319 | 57 | pierre 72 %, cuivre 28 % | Débloquer le seau, Capacité du seau, Vitesse de frappe + 1 niveau |  | Assidu V : finis les missions de 30 étages<br>Écopeur II : ramasse 1 600 pépites au seau |
| -31 | 7,2 | 1 400 | 854 | 128 | cuivre 47 %, pierre 37 %, fer 16 % | pioche cuivre, Vitesse de vidage + 1 niveau |  | Mineur V : casse 4 200 blocs<br>Chasseur IV : bats 10 boss |
| **-30** | 13,3 | boss |  |  |  |  |  |  |
| -29 | 8,1 | 2 300 | 1 197 | 167 | cuivre 62 %, fer 22 %, pierre 16 % | Frappe continue + 1 niveau |  | Survivant IV : réussis 15 épreuves<br>Touche-à-tout : réussis chaque épreuve au moins une fois |
| -28 | 9,4 | 3 600 | 2 051 | 332 | fer 58 %, pierre 24 %, cuivre 11 %, cobalt 7 % | Activer la machine à sous, Débloquer l'aspistolet, pioche fer, Portée d'expulsion + 2 niveaux |  | Flambeur IV : joue 225 fois à la machine à sous<br>Invaincu II : réussis 4 épreuves d'affilée |
| -27 | 10,8 | 5 300 | 6 439 | 1 032 | cuivre 42 %, cobalt 30 %, pierre 20 %, fer 8 % | Débloquer le sac à dos, Capacité du sac à dos, pioche cobalt, Cadence d'expulsion, Portée d'aspiration, Vitesse d'aspiration, Rayon d'écope, Pépites par écope, Mise maximale + 7 niveaux | pénurie 100 % | Vendeur V : vends 44 000 pépites<br>Intouchable : réussis l'épreuve des lasers sans être touché (+ Turbo ×2) |
| -26 | 11,4 | 19K | 6 897 | 803 | fer 42 %, cobalt 26 %, cuivre 18 %, pierre 14 % | Vitesse de la cabine + 3 niveaux |  | Trader III : vends 6 200 pépites en pénurie<br>Constellation II : découvre 8 bonus de la salle différents |
| **-25** | 13,4 | boss |  |  |  |  |  |  |
| -24 | 12,9 | 21K | 10K | 1 288 | cobalt 58 %, cuivre 18 %, fer 14 %, pierre 6 %, thorium 4 % | pioche thorium, Activer le Roombot + 2 niveaux |  | Grand ménage VI : vide la grille 95 fois (+ Extracteur ouvert ×2)<br>Gros lot II : décroche 3 fois le gros lot à la machine à sous |
| -23 | 12,2 | 53K | 24,8K | 3 126 | thorium 34 %, fer 28 %, cuivre 24 %, cobalt 14 % | Refroidissement, Vitesse des rouleaux, Lancers avant surchauffe, Vitesse de frappe + 11 niveaux | pénurie 100 % | Mineur VI : casse 5 000 blocs (+ Frénésie ×2)<br>Assidu VI : finis les missions de 36 étages (+ Extracteur ouvert ×2) |
| -22 | 13,3 | 60K | 25,3K | 2 215 | cobalt 64 %, thorium 21 %, fer 15 % | Descente express |  | Chasseur V : bats 12 boss<br>Économe III : stocke 1 500 pépites |
| -21 | 13,2 | 83K | 35,7K | 3 558 | thorium 58 %, fer 32 %, cobalt 10 % | 3 niveaux | pénurie 83 % | Expéditif II : bats 2 boss avec au moins un quart du temps restant |
| **-20** | 13,8 | boss |  |  |  |  |  |  |
| -19 | 12,4 | 100K | 51,1K | 6 073 | cobalt 56 %, or 36 %, thorium 8 % | pioche or, Montée express, Vitesse des robots + 6 niveaux | 2 pour des pépites, pénurie 67 % | Survivant V : réussis 20 épreuves<br>Flambeur V : joue 350 fois à la machine à sous |
| -18 | 12,4 | 170K | 86,2K | 8 436 | thorium 66 %, or 19 %, cobalt 15 % | Frappe élargie, Vitesse de frappe, Capacité des robots + 8 niveaux | pénurie 50 % | Vendeur VI : vends 60 000 pépites (+ Grande aspiration ×2)<br>Tireur d'élite III : vends 100 pépites tirées à l'aspistolet de 10 m (+ Aspistolet survolté ×2) |
| -17 | 12,6 | 220K | 115K | 10,6K | or 52 %, cobalt 40 %, thorium 8 % | Nombre de robots, Lunettes RA, Lunettes RA : missions, Lunettes RA : alertes + 10 niveaux | pénurie 50 % | Assidu VII : finis les missions de 40 étages (+ Brise-colonne ×2)<br>Trader IV : vends 8 500 pépites en pénurie (+ Filon ×2) |
| -16 | 12,8 | 280K | 123K | 10,7K | thorium 50 %, or 46 %, cobalt 4 % | Lunettes RA : boss, Lunettes RA : bourse + 1 niveau |  | Mineur VII : casse 6 500 blocs<br>Chauffeur II : reste 300 secondes en tout debout sur un Roombot (+ Turbo ×2) |
| **-15** | 13,7 | boss |  |  |  |  |  |  |
| -14 | 14,1 | 370K | 168K | 14,8K | or 74 %, thorium 14 %, cobalt 12 % | Fusion des pépites, Lunettes RA : besoins, Intelligence des robots + 7 niveaux |  | Fortune V : gagne 4 000 000 en ventes<br>Raz-de-marée II : vends 180 pépites en 10 secondes |
| -13 | 13,3 | 630K | 455K | 43,7K | thorium 56 %, adamantite 35 %, or 9 % | pioche adamantite, Lunettes RA : bonus, Vitesse de frappe + 35 niveaux | pénurie 100 % | Grand ménage VII : vide la grille 110 fois<br>Dresseur IV : vends 16 000 pépites par Roombot |
| -12 | 15,1 | 1,1M | 472K | 36,2K | or 76 %, adamantite 22 %, thorium 2 % | 1 niveau | pénurie 50 % | Vendeur VII : vends 90 000 pépites<br>Économe IV : stocke 2 400 pépites<br>Collectionneur : trouve toutes les pépites du registre |
| -11 | 15,4 | 1,4M | 697K | 63,6K | adamantite 63 %, thorium 37 % | 18 niveaux | 2 pour des pépites, pénurie 50 % | Chasseur VI : bats 14 boss<br>Flambeur VI : joue 550 fois à la machine à sous |
| **-10** | 13,8 | boss |  |  |  |  |  |  |
| -9 | 15,6 | 1,7M | 713K | 55,1K | or 50 %, adamantite 50 % | Brise-colonne + 6 niveaux | 1 pour des pépites | Mineur VIII : casse 10 000 blocs (+ Brise-colonne ×2)<br>Survivant VI : réussis 28 épreuves |
| -8 | 15,8 | 2,4M | 1,09M | 76,9K | adamantite 77 %, thorium 23 % | 12 niveaux | pénurie 100 % | Vendeur VIII : vends 120 000 pépites<br>Fortune VI : gagne 8 000 000 en ventes (+ Bonne affaire ×2) |
| -7 | 15,2 | 3,3M | 1,51M | 107K | or 50 %, mithril 36 %, adamantite 14 % | pioche mithril, Vitesse de frappe + 8 niveaux | pénurie 83 % | Dresseur V : vends 28 000 pépites par Roombot<br>Marteau-piqueur II : casse 75 blocs en 60 secondes (+ Brise-colonne ×2) |
| -6 | 16,1 | 3,9M | 1,7M | 125K | adamantite 72 %, mithril 28 % | Brise-couche + 5 niveaux |  | Grand ménage VIII : vide la grille 150 fois<br>Flambeur VII : joue 700 fois à la machine à sous |
| **-5** | 14,2 | boss |  |  |  |  |  |  |
| -4 | 17,1 | 4,5M | 2,08M | 162K | mithril 62 %, or 38 % | 24 niveaux | 2 pour des pépites, pénurie 100 % | Fortune VII : gagne 12 000 000 en ventes<br>Dresseur VI : vends 39 000 pépites par Roombot |
| -3 | 17,3 | 5,1M | 2,13M | 130K | mithril 52 %, adamantite 48 % |  |  | Vendeur IX : vends 300 000 pépites<br>Assidu VIII : finis les missions de 75 étages<br>Survivant VII : réussis 50 épreuves |
| -2 | 17,4 | 6,6M | 2,78M | 175K | mithril 72 %, or 26 %, adamantite 2 % | 2 niveaux | pénurie 100 % | Mineur IX : casse 25 000 blocs<br>Chasseur VII : bats 25 boss<br>Fortune VIII : gagne 30 000 000 en ventes |
| **-1** | 20,8 | boss |  |  |  |  |  |  |

## Machine à sous

Mise maximale par lancer, selon l'étage le plus haut atteint, et ce que la machine ajoute au revenu quand on y joue à chaque recharge.

| Étage | Mise maximale | Gain net |
|---|---|---|
| phase 2, -21 | 420 | +14 % |
| phase 2, -19 | 570 | +13 % |
| phase 2, -18 | 650 | +13 % |
| phase 2, -17 | 880 | +13 % |
| phase 2, -16 | 1 200 | +13 % |
| phase 2, -14 | 1 600 | +13 % |
| phase 2, -13 | 1 800 | +13 % |
| phase 2, -12 | 1 900 | +13 % |
| phase 2, -11 | 2 200 | +13 % |
| phase 2, -9 | 3 100 | +13 % |
| phase 2, -8 | 3 500 | +13 % |
| phase 2, -7 | 4 100 | +13 % |
| phase 2, -6 | 4 800 | +13 % |
| phase 2, -4 | 5 400 | +13 % |
| phase 2, -3 | 6 300 | +13 % |
| phase 2, -2 | 7 100 | +13 % |
| phase 3, -28 | 140 | +13 % |
| phase 3, -27 | 210 | +14 % |
| phase 3, -26 | 310 | +14 % |
| phase 3, -24 | 490 | +13 % |
| phase 3, -23 | 610 | +12 % |
| phase 3, -22 | 630 | +12 % |
| phase 3, -21 | 810 | +13 % |
| phase 3, -19 | 1 200 | +13 % |
| phase 3, -18 | 1 300 | +12 % |
| phase 3, -17 | 1 700 | +13 % |
| phase 3, -16 | 1 900 | +14 % |
| phase 3, -14 | 2 700 | +14 % |
| phase 3, -13 | 4 200 | +13 % |
| phase 3, -12 | 5 400 | +13 % |
| phase 3, -11 | 6 800 | +13 % |
| phase 3, -9 | 7 100 | +13 % |
| phase 3, -8 | 8 200 | +13 % |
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
| Phase 2 | 18 min | +1.2 % | 12 % du prix de l'étage |
| Phase 3 | 25 min | +1.6 % | 14 % du prix de l'étage |
