# Lunettes RA (réalité augmentée)

- `ArOverlay` (enfant de `Hud`) : besoins (`BoardNeeds` en petit) puis argent et gain d'épreuve (`ArWallet`) en haut à
  gauche ; Bourse (`ArMarket`, deux colonnes : pépite, prix, flèche ; minerai en pénurie en doré, avec son temps restant) au coin de l'InfoPanel, **l'un ou l'autre** (la
  carte passe devant) ; notifications (`ArAlerts` : nouveauté du terminal, nouveau cours, début d'une pénurie) en haut au centre, pastille
  du non-lu sur le billet ; missions épinglées (`ArMissions`) en bas à droite ; pendant un boss seulement (`ArBoss`, en haut au centre, les
  notifications passent dessous) : temps restant, et selon la phase pépites rouges cassées X/N (de la
  face, ou des quatre), blocs rouges cassés, malus des épreuves ratées, faces finies ou épreuve de la frénésie en cours
  (décompte en pause pendant les épreuves). Il suit le boss de l'étage. Pendant un bonus de la salle (`ArBonus`, à la même place) : icône, nom et temps
  restant, estompé en pause ; sans ce module, un bonus n'apparaît que sur le grand écran (voulu par le joueur).
- Chaque élément est une amélioration à achat unique et interrupteur du terminal (`"toggle"`, `GameState.enabled`) :
  `ar_glasses` (argent ; sans elles, rien), puis `ar_needs`, `ar_market`, `ar_alerts`, `ar_missions`, `ar_bonus`, `ar_boss`, tous dans l'onglet
  Lunettes RA du terminal (entre Roombot et Ascenseur, ordre des déblocages) ; chacun a son étage d'ouverture
  (`unlocks`, de la phase 2 et de la phase 3 : étalés, jamais tous au même étage) et reste brouillé avant, ou tant que les lunettes manquent (`TerminalTabs._ar`).
- Caché avec le HUD (paramètre « HUD », `toggle_hud`) et devant un écran (`Hud.screen_view`). Fond commun, sans liseré :
  `ArOverlay.style()`. Une notification consomme les signaux du terminal (`TerminalNews.unheard`) et du collecteur
  (`GameState.market.news`) : pas de double bip.
- Portées (`GameState.glasses` : allumées et pas arrachées par le dernier boss de la phase 2), elles se voient sur l'hologramme (visière, `Pose.glasses`).
