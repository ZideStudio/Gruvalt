# Cosmétiques

- **Démo et bêta fermée** (`Edition.LOCKS`) : page fermée, seuls les skins d'origine se portent (`Cosmetics.usable`). Les choix du joueur restent sur le disque ; ceux d'une saison se gagnent en
  silence, sans la noter vue : elle habille le jeu complet au premier lancement, si elle dure encore.
- **Cosmétiques** (`Cosmetics`, page du terminal `TerminalCosmetics`, ouverte d'emblée) : skins du joueur, pour toutes ses
  parties. Six onglets : Salle, Ascenseur, les trois outils dans l'ordre de leurs emplacements (`GameState.tools`),
  Roombot (icône à gauche, nom à droite, en petit ;
  brouillé tant que l'outil n'apparaît pas aux améliorations, `TerminalUpgrades.shown`) ; Salle et Ascenseur par
  sections (Standard, Saisonnier) ; Pioche, Seau, Aspistolet : Skins puis Animations de déploiement (listes
  `<outil>_deploy`, `Cosmetics.deploy`) ; Roombot d'un seul tenant. Un clic équipe. Saisonnier jamais gagné : silhouette noire, nom brouillé ; gagné à un boss (`unlock` : [phase,
  étage], `Cosmetics.check_unlocks` au boss battu et à chaque étage) pas encore battu : aperçu sombre, « accréditation
  insuffisante », ou l'étage du boss dans sa phase ; de prestige (`prestige`) pas encore à nous : de même ; DLC pas encore
  à nous : cadre et nom dorés, cadenas ; possédé, carte comme les autres (`Cosmetics.dlc_owned` : la console ; Steam plus tard, `dlc_app`). Pastilles :
  `cos:<onglet>:<skin>`. **Saisons** (`Seasons`, `data/cosmetics.json`, heure locale) : Noël du 23 au 31 déc., Nouvel An
  du 1er au 8 janv., Pâques du lundi saint au lundi de Pâques, Halloween du 25 oct. au 1er nov. Jouer pendant une saison
  gagne ses skins de salle et d'ascenseur pour toujours (même id) ; ils se portent seuls à l'entrée (carte au panneau
  d'information), se retirent seuls à la sortie (retour au skin d'avant, `restore` par onglet), à rééquiper ensuite. Skin de salle (`RoomSkin`) : notre salle
  seulement (ni voisines, ni boss, ni le 0) ; Noël (guirlande d'ampoules, sapin, bonnet des caméras, collecteur en pain
  d'épice), Nouvel An (feux d'artifice qui scintillent, année peinte, confettis, terminal aux couleurs habituelles en plus
  foncé avec des gerbes à 20 % en fond, `ScreenWallpaper`, borne bleu nuit et or, collecteur bleu nuit et or ; pas de violet), Pâques (œufs peints, fanions, panier, œufs sur le collecteur), Halloween (toiles, bougies, terminal
  orangé, collecteur en citrouille), Néon (DLC : la salle reste claire mais propre, surfaces `neon_` aux teintes
  d'origine, bien moins de taches et de coulures, trous de banche et carrelage gardés ; tubes cyan et bleus à lueur douce (pas de rose : il vire au violet),
  borne graphite au liseré bleu, collecteur graphite, seul le cadre de sa gueule luit, terminal bleu nuit, lampes de la salle à 75 %
  (`SkinPalettes.LIGHTS`, `RoomSkin._lights`) ; rien qui éblouisse). Ascenseur (`CabinSkin`) : guirlande et couronne, serpentins et confettis, fanions et
  œufs, toiles et citrouille, tubes pastel. Outils : d'origine (seau, aspistolet et Roombot en noir et gris, jamais un noir
  pur, qui ne prendrait pas la lumière ; pioche au manche de bois),
  Néon, Pixel (couleurs 8 bits, texture en gros pixels tramés : `SkinPalettes.flat`), Forgé (métal brûlé assez clair pour
  prendre la lumière, arêtes chauffées au rouge, aura de feu discrète), Prestige (seau et aspistolet blancs, Roombot
  blanc à couvercle orange, pioche au manche blanc, œil et poignée gris ; possédé outil par outil, `<onglet>:prestige` dans
  `Cosmetics.owned` ; TODO : son achat, avec le prestige) ; pièces notées par `SkinPalettes.tag`, rhabillées par `Player.reskin`, et les outils posés par
  `Items.reskin` ; la tête de la pioche garde la couleur de son palier. **Animations de déploiement** (`DeployAnims`,
  jouées par `ToolDeploy`, effets dans sa `fx` : `ToolBits`, `ToolGhosts`, `ToolAura`) : Levée (d'origine), Moulinet
  (gagné au boss du -20 de la phase 2), Double salto (un tour et demi sur l'axe x, parti tête en bas),
  Téléportation (cubes qui convergent), Écho (trois copies translucides), Pixelisation (gros pixels, moyens,
  net : trois paliers égaux, cubes à la couleur de la pièce qui pèse le plus, calculés d'avance), Surtension (aura
  cyan et bleue). Aura (`ToolAura`) : liseré et halo lisses, sans arête ; tout sauf la Levée et le Moulinet au DLC. Même durée pour toutes (`tool_swap`) :
  un cosmétique ne change pas la partie. Aperçus (`DeployArt`) : joués une fois à l'ouverture de la page, en boucle au
  survol (une seconde en main entre deux), jamais assombris ni masqués même pas encore à nous (cadenas en coin) ; vus de
  face, Moulinet et Double salto échangent leur axe (le Moulinet s'aplatit, le salto tourne dans le plan) : c'est ce
  qu'on voit en jeu. Défilement gardé quand la page se refait (skin équipé), remis en haut en changeant d'onglet. **Favoris et aléatoire** : étoile en haut à gauche d'une carte à nous, au survol ou cochée (l'ordre ne bouge
pas) ; chaque liste finit par une carte « Aléatoire » (dés, `Cosmetics.RANDOM` ; section Standard pour salle et ascenseur) :
choisie, rien ne change tout de suite (`rolled` = le skin porté), puis tirage parmi les favoris s'il y en a plus d'un, sinon
parmi tous ceux à nous, jamais deux fois le même d'affilée, ni celui d'origine (sans favoris) quand le DLC est à nous : à chaque construction de salle (`MineFloor.build_level`, tous
les onglets sauf l'ascenseur), et pour l'ascenseur quand il se referme sans le joueur après un trajet (`Elevator._closed_behind`).
L'outil en main rentre à l'ancien skin et à l'ancienne animation, puis ressort au nouveau (`ToolDeploy.restyle`). Une saison qui commence passe avant ; à sa sortie, l'onglet revient en aléatoire. Publiés à ceux qui nous regardent (`Wire.LOOK`, tous, DLC et saisonniers compris) ; pas aux voisins.
