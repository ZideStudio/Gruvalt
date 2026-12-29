# Outils

- `balance_sim.py` : simulation d'équilibrage. Un joueur moyen (`PLAYER` ; épreuves : `TRIALS`, moyennées sur celles que tire l'étage) joue les trois phases d'affilée. Tout changement
  d'équilibrage se vérifie avec `python3 tools/balance_sim.py --buys` (temps, achats, redescentes, étages en « RECUL » : plus courts qu'un étage d'en dessous), puis on relance :
  - `--solve --write` : prix d'ascenseur (`elevator_prices`), mises de la machine à sous (`slot_bets`) et table `work` (ce que fait le joueur moyen à chaque étage : buts et gains des missions) qui tiennent les durées visées (`TARGETS`). Prix et table dépendent l'un de l'autre : quelques passes (`PASSES`), la meilleure est gardée. Un gros achat change d'étage au moindre changement
    de prix : le solveur garde plusieurs parties d'un étage à l'autre (`BEAMS`), puis retouche les prix sur la phase entière (`smooth`). S'il reste des reculs, étaler les achats de l'étage trop long (coûts, pépites, `unlocks`), pas les prix ;
  - `--states` : `data/dev_states.json`, la partie du joueur moyen à l'arrivée sur chaque étage, carnet compris (console : `floor auto`) ;
  - `--missions` : pour chaque palier d'une mission globale, son but rapporté à ce qu'il reste à faire dans la phase (`MOST` au plus), l'étage où le joueur moyen le finit et ce qu'il rapporte ; puis les
    étages sans ouverture, leur gain moyen face à `feats_pay` et les paliers à revoir (infaisables, ou déjà finis à l'ouverture) ;
  - `--lazy` : la même partie sans les missions d'étage, puis sans aucune : étage par étage, combien de fois plus long (visé : ×1,8 à ×2,1 en médiane, règle du jeu : `scripts/core/CLAUDE.md`) ;
  - `--bonus` : par étage, fréquence des bonus, ce qu'ils ajoutent au revenu (compris dans toutes les durées), et l'abus de Bonne affaire (`balance_bonus.py`) ;
  - `--recap` : `docs/EQUILIBRAGE.md` (`balance_recap.py`), jamais corrigé à la main.
  - Modèle : achats qui rapportent le plus de temps d'abord (redescente comprise, amortie sur `stock` achats), puis ce qui coûte moins de `cheap` minutes de revenu (`cheap_idle` pour ce qui ne rapporte
    rien) ; déblocages et pioches d'office (`is_unlock`), lunettes RA dès qu'elles coûtent moins de `ar` minutes ; Bourse cycle par cycle (`market`), pénuries sur plusieurs horloges (`SPREAD` : d'une partie à
    l'autre, elles ne tombent pas au même étage), redescente pour vendre si elle rapporte `market_margin` de plus ; machine à sous jouée à chaque recharge, mise au maximum (`slot_rate`) ; missions
    (`balance_missions.py`) : celles de l'étage payées en cours d'étage, les globales en moyenne (`feats_pay`) : payées au moment exact où elles finissent, elles feraient sauter les prix ; seau, aspiration, fusion, amplitude, cartes `heights`, plafonds `caps` et reset de la phase 3 compris.
- `beta_logs.py` (`beta_report.py` : équilibrage face au joueur simulé ; `beta_health.py` : bugs et performances) : lit les logs des testeurs (dossiers, zips), format dans
  `scripts/telemetry/CLAUDE.md`. Les parties où la console dev a servi ne comptent pas dans l'équilibrage (`--dev`).
- `floor_shapes.py` : cartes de hauteurs (`heights`) toutes faites (pyramide, losange, anneau, cratère, croix, damier,
  marches, murs, tours), à une taille de grille et une hauteur données, avec leur total de blocs.
- `music_levels.py` (ffmpeg) : gain de chaque musique pour un même volume perçu, dans `data/music_levels.json`, appliqué par `Music` (à relancer après tout ajout de musique ; retouches à l'oreille dans `EAR`).
- `net_fuzz.gd` : fuzz du protocole réseau et du texte reçu (headless, `--script`) ; à compléter pour tout nouveau type de message.
- `synth/` (`render.py`, sans dépendance Python, ffmpeg) : sons générés, notes du piano d'Écho (`sounds/piano`), versions électro de ses morceaux (`sounds/trial/echo`), bruitages des épreuves, de la machine à sous (`slot_*` : `sfx_slots.py`), du cours du marché et des hologrammes (`sounds/synth` : `sell_1` à `5`, `market_news`, `terminal_news`, `bonus_*`, `holo_*`) ; à relancer après un changement de partition, puis `music_levels.py`.
- `synth/trailer/` (`trailer.py [--stems]`) : musique de trailer, « Dans l'antre du roi de la montagne » en version longue (sections et tempos dans `score.SECTIONS`), rendue dans `trailer/` (ignoré par Godot et git : WAV 48 kHz 24 bits, MP3, repères `cues_<version>.txt`, `VERSION` de `trailer.py` dans les noms) ; couches communes dans `layers.py`, sons propres dans `voices.py`.
