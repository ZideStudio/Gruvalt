# Interface

- **Polices** : Jersey 15 (`fonts/Jersey15-Regular.ttf`) pour tous les textes, police par défaut du projet
  (`gui/theme/custom_font`, thèmes des écrans via `UiKit.TEXT_FONT`, `font = UiKit.TEXT_FONT` sur chaque `Label3D`) ;
  Science Gothic grasse, 700 (`fonts/ScienceGothic-Bold.ttf`, `UiKit.TITLE_FONT`) pour les titres, via `UiKit.title()` :
  alertes et décomptes du grand écran, titres de pages et d'onglets ; Rubik Pixels (`fonts/RubikPixels-Regular.ttf`,
  `UiKit.LOGO_FONT`) pour le nom du jeu (« GRUVALT ») et l'argent du grand écran seulement, via `UiKit.logo()`. Jersey
  est plus petite à taille égale : toute taille de texte passe par `UiKit.size()` (déjà fait par `UiKit.label()` et
  `ScreenUI.make_theme()`), pas celle des titres.
  Les licences OFL restent à côté et partent dans l'export (`include_filter`).
- **Cartes d'information** (et tout texte rendu par `UiKit.flow`) : `*texte*` met l'essentiel en gras (Jersey, qui n'a qu'une graisse,
  à peine épaissie : au-delà, les lettres se bouchent ; `UiKit.bold()`) à la couleur du jeu (`UiKit.ACCENT`) : touches, objets à viser, but. Textes au tutoiement ; titres à
  l'infinitif ou à l'impératif, jamais au vouvoiement.
- **Textes affichés toujours via `tr("CLE")`**, clé en MAJUSCULES_SNAKE_CASE. Ajouter chaque clé dans `data/lang/en.json` (clé →
  libellé anglais) et sa traduction dans les autres fichiers de langue (`fr.json`…). Les écrans 3D ne retraduisent pas
  leurs textes (`auto_translate_mode` désactivé) ; un `Label3D` qui affiche un texte traduit fait de même. Une langue = un fichier
  `data/lang/<code>.json` avec `"_language"` (son nom dans la liste des paramètres). Les noms de `balance.json`
  sont des clés. Les montants s'affichent via `UiKit.money()` (exacts et groupés sous 10 000, puis trois chiffres et un suffixe :
  12,3K, 1,23M, 12,3B, zéros finaux ôtés : 63K, 1,2M ; `DECIMAL_SEP`, `NUM_K`…), suivis de l'icône billet, jamais
  de « $ » : `{bill}` dans les textes du terminal, de l'aide (HUD) et des objectifs du tutoriel. En français, on tutoie
  le joueur partout, sauf au grand écran (`Board`) et aux vitres du 0 (`GLASS_*`), qui le vouvoient (voix de l'administration de la prison), et au petit
  titre de l'écran de fin (`END_FULL`, texte du joueur). Jamais de virgule avant « et » ni « ou », « and » ni « or » (une incise perd alors ses deux virgules) ; après, elle est permise.
- **Chiffres qui roulent** (`Roll.to`) : un compteur qui change glisse de l'ancienne valeur à la nouvelle (argent du
  grand écran et du terminal, ventes du collecteur, progression des missions du grand écran) ; un libellé refait repart
  de la valeur affichée par l'ancien (méta « roll »).
- **Touches** : toujours `Settings.key_label(action)` ; un bouton de souris y rend le jeton `{mouse:n}`, dessiné en
  icône (`IconMouse`) par `UiKit.rich` / `flow` (crochets autour ôtés) ; un texte simple teste `Settings.mouse_button()`.
  Bouton à maintenir : `{mouse:n:hold}`, la souris et un petit chrono, sans « (maintenu) » (`PlayerHints._hold`).
- **Menu Échap** (`scripts/ui/menu/`, `PauseMenu`) : thème `MenuTheme`. Par-dessus une page, toujours dans le menu
  (`PauseMenu.top`, sous la pioche du curseur), jamais une fenêtre de Godot (`OptionButton`, `PopupMenu`, infobulle
  native : dessinées par-dessus le curseur) : listes déroulantes `MenuSelect` (cases radio en pixels), modales de
  confirmation `MenuModal`, infobulles `MenuTip` ; interrupteurs : `ToggleSwitch` (pixels, sans texte : rail à la
  couleur du jeu `UiKit.ACCENT` quand c'est activé, sombre sinon ; aussi au terminal ; pixel de 3 aux Paramètres, 1,5 dans
  la barre du menu Multijoueur) ; Échap ferme d'abord ce qui est ouvert (`PauseMenu.dismiss`). Entrées
  cassables (`BreakItem`, méta `break_hits` : 2 coups, 5 pour « Sauvegarder et quitter » et le logo de l'accueil, qui se reforme ; 2 pour la ligne dessous ; cassure en blocs de pixels, blocs retirés qui volent depuis leur place : `BreakPieces`). Curseur : `MenuCursor`
  (sprite `CursorSprite`, ressorts, particules `CursorBits`), aussi au terminal et au lit. Paramètres : titres de
  sections collés en haut de la liste (`MenuSticky`) ; nom d'une sauvegarde : `SaveNameField` ; laissé 8 s sans geste, l'image passe au ralenti
  (`MenuIdle`). Sauvegardes : 9 emplacements, 3 en démo et en bêta fermée (`GameState.slots`) ; partie finie dans une de ces éditions : pastille penchée
  (`MenuSaves._badge`). Écrans de fin et d'accueil : `scripts/world/ending/CLAUDE.md`.
- **Jamais le curseur de l'OS** : souris libre = `MOUSE_MODE_HIDDEN` (jamais `VISIBLE`, que `GameCursor` change de
  toute façon) ; sans `MenuCursor` à soi, celle de `GameCursor` (calque 100) s'affiche seule (`MenuCursor.shown`).
