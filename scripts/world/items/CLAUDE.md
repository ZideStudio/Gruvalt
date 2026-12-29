# Outils posés

- **Objet** (`ToolItem`) : pioche, seau ou aspistolet hors des mains, lourd, ramassé au réticule. Possédé = acheté
  (`GameState.owns`) ; sur soi = `GameState.carried` (sauvegardé). Un outil possédé ni sur soi, ni dans la salle, ni
  en route (livraison, forge) est perdu : l'extracteur le rend après les blocs (`Items.follow`), seul après
  `items.return_wait` s après sa perte si aucun largage ne s'annonce ; ramassé, il prend le premier emplacement libre ; lâché au-dessus des blocs, il rebondit jusqu'à sortir du carré des croix
  (`ToolItem.bounce_out`). Un outil au sol à la sauvegarde est perdu au chargement.
- **Forge** (`GameState.forge_stage`) : 1 achetée, 2 ancienne pioche rendue (ses `cost_fragments` au stockage), 0 nouvelle
  sortie de la livraison. Une forge à la fois. Interrompue, `Items` la reprend à la construction de l'étage.
- Ni au 0 (sauf ceux qu'aspirent les bouches de la cabine, `ToolStrip`, posés sous l'étage), ni dans les salles
  voisines ; les autres joueurs ne voient pas les objets posés.
- Le panini (`kind` « panini », besoins vitaux) est un `ToolItem` à part : ni acheté, ni rendu par l'extracteur ; avalé par un collecteur, il est perdu.
- **Caisse à outils** (`Toolbox`) : laissée par le tourbillon du boss du -1 dès la phase 2 (`GameState.toolbox`), à la
  place du bloc, sur un socle qui est ce bloc en miniature (`ToolboxStand` : construit à sa vraie taille, visage
  triste, puis réduit) ; couvercle (`ToolboxLid`) ouvert en suivant la vue comme la porte du micro-ondes ; dedans, un
  simple tournevis, seul (en phase 3, rien : le tableau est déjà ouvert) ; il va dans l'inventaire comme le panini (`GameState.carried`), jusqu'à la fin de la phase.
  Aspiré au 0 (portes grandes ouvertes), il retourne dans la caisse refermée au réveil après une mort dehors.
- **Arrachage** (`ToolStrip`) : tout ce que le joueur porte, un objet à la fois (sorti de force en main, il tremble,
  aspiré vers une cible, détruit au contact) ; tourbillon du boss du -1, bouches de la cabine au 0. `ToolStrip.throw` : un objet posé là, aspiré de même (lunettes RA).
