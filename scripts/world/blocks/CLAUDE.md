# Blocs et pépites

- **Pépites** : les petits carrés qui sortent des blocs. Classe `Fragment`.
- **Pépites** : jamais plus que `fragment_cap` dans le monde (les plus anciennes partent en poussière) ; elles ne
  changent pas d'étage (la cabine avale les siennes au départ, l'étage quitté décharge les autres).
- **Plafond de pépites** : `fragment_cap` par niveau de graphismes (500, 1000, 1500 : `Economy.fragment_cap()`) ; le réseau accepte le plus haut.
- **Roche des blocs** : elle fonce légèrement avec la rareté de leur minerai, détail discret (`ArtStyle.ROCK_SHADE`, rang dans `balance.json`) ;
  faite de pixels (`ArtStyle.ROCK_PIXELS` par côté : taches, stries et franges, `RockShader`) ; à chaque joint avec un voisin collé, sur chaque face
  visible, l'un déborde sur l'autre, sa texture et son éclat en colonnes de pixels jamais droites, pliées dans les coins rentrants (`RockFringes`,
  via `Blocks.blend` : à rappeler dès que la grille change et quand un bloc se pose ; instance uniforms) ; une frange avance ou recule pixel par
  pixel quand un voisin arrive, casse ou change.
- **Extracteur** (amélioration, phase 2) : recharge seul chaque case vidée (délai `extractor`), sans attendre la grille entière.
- **Outils perdus** (`Items.follow`) : à chaque largage, ils tombent après les blocs, trappes restées ouvertes.
  Un bloc qui tombe sur un outil le projette comme les pépites.
