# Interface

- **Polices** : Jersey 15 (`fonts/Jersey15-Regular.ttf`) pour tous les textes, police par défaut du projet
  (`gui/theme/custom_font`, thèmes des écrans via `UiKit.TEXT_FONT`, `font = UiKit.TEXT_FONT` sur chaque `Label3D`) ;
  Science Gothic grasse, 700 (`fonts/ScienceGothic-Bold.ttf`, `UiKit.TITLE_FONT`) pour les titres, via `UiKit.title()` :
  alertes et décomptes du grand écran, titres de pages et d'onglets ; Rubik Pixels (`fonts/RubikPixels-Regular.ttf`,
  `UiKit.LOGO_FONT`) pour le nom du jeu (« GRUVALT ») et l'argent du grand écran seulement, via `UiKit.logo()`. Jersey
  est plus petite à taille égale : toute taille de texte passe par `UiKit.size()` (déjà fait par `UiKit.label()` et
  `ScreenUI.make_theme()`), pas celle des titres.
  Les licences OFL restent à côté et partent dans l'export (`include_filter`).
- **Textes affichés toujours via `tr("CLE")`**, clé en MAJUSCULES_SNAKE_CASE. Ajouter chaque clé dans `data/lang/en.json` (clé →
  libellé anglais) et sa traduction dans les autres fichiers de langue (`fr.json`…). Les écrans 3D ne retraduisent pas
  leurs textes (`auto_translate_mode` désactivé) ; un `Label3D` qui affiche un texte traduit fait de même. Une langue = un fichier
  `data/lang/<code>.json` avec `"_language"` (son nom dans la liste des paramètres). Les noms de `balance.json`
  sont des clés. Les montants s'affichent via `UiKit.money()` (chiffres groupés : 1 000), suivis de l'icône billet, jamais
  de « $ » : `{bill}` dans les textes du terminal, de l'aide (HUD) et des objectifs du tutoriel. En français, on tutoie
  le joueur partout.
- **Touches** : toujours `Settings.key_label(action)` ; un bouton de souris y rend le jeton `{mouse:n}`, dessiné en
  icône (`IconMouse`) par `UiKit.rich` / `flow` (crochets autour ôtés) ; un texte simple teste `Settings.mouse_button()`.
