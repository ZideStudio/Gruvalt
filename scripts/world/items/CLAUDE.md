# Outils posés

- **Objet** (`ToolItem`) : pioche, seau ou aspistolet hors des mains, lourd, ramassé au réticule. Possédé = acheté
  (`GameState.owns`) ; sur soi = `GameState.carried` (sauvegardé). Un outil possédé ni sur soi, ni dans la salle, ni
  en route (livraison, forge) est perdu : l'extracteur le rend après les blocs (`Items.follow`), seul après
  `items.return_wait` s après sa perte si aucun largage ne s'annonce ; ramassé, il prend le premier emplacement libre ; lâché au-dessus des blocs, il rebondit jusqu'à sortir du carré des croix
  (`ToolItem.bounce_out`). Un outil au sol à la sauvegarde est perdu au chargement.
- **Forge** (`GameState.forge_stage`) : 1 achetée, 2 ancienne pioche rendue (ses `cost_fragments` au stockage), 0 nouvelle
  sortie de la livraison. Une forge à la fois. Interrompue, `Items` la reprend à la construction de l'étage.
- Ni au 0, ni dans les salles voisines ; les autres joueurs ne voient pas les objets posés.
- Le panini (`kind` « panini », besoins vitaux) est un `ToolItem` à part : ni acheté, ni rendu par l'extracteur ; avalé par un collecteur, il est perdu.
