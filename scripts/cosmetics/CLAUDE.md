# Cosmétiques

- **Cosmétiques** (`Cosmetics`, page du terminal `TerminalCosmetics`, ouverte d'emblée) : skins du joueur, pour toutes ses
  parties. Six onglets : Salle, Ascenseur, Pioche, Seau, Aspistolet, Roombot (icône à gauche, nom à droite, en petit ;
  brouillé tant que l'outil n'apparaît pas aux améliorations, `TerminalUpgrades.shown`) ; Salle et Ascenseur par
  sections (Standard, Saisonnier), les outils d'un seul tenant. Un clic équipe. Saisonnier jamais gagné : silhouette noire, nom brouillé ; DLC pas encore
  à nous : cadre et nom dorés, cadenas ; possédé, carte comme les autres (`Cosmetics.dlc_owned` : la console ; Steam plus tard, `dlc_app`). Pastilles :
  `cos:<onglet>:<skin>`. **Saisons** (`Seasons`, `data/cosmetics.json`, heure locale) : Noël du 23 au 31 déc., Nouvel An
  du 1er au 8 janv., Pâques du lundi saint au lundi de Pâques, Halloween du 25 oct. au 1er nov. Jouer pendant une saison
  gagne ses skins de salle et d'ascenseur pour toujours (même id) ; ils se portent seuls à l'entrée (carte au panneau
  d'information), se retirent seuls à la sortie (retour au skin d'avant, `restore` par onglet), à rééquiper ensuite. Skin de salle (`RoomSkin`) : notre salle
  seulement (ni voisines, ni boss, ni le 0) ; Noël (guirlande d'ampoules, sapin, bonnet des caméras, collecteur en pain
  d'épice), Nouvel An (feux d'artifice qui scintillent, année peinte, confettis, terminal et borne de fête, collecteur
  bleu nuit et or), Pâques (œufs peints, fanions, panier, œufs sur le collecteur), Halloween (toiles, bougies, terminal
  vert, collecteur en citrouille), Néon (DLC : la salle reste claire mais propre, surfaces `neon_` aux teintes
  d'origine, bien moins de taches et de coulures, trous de banche et carrelage gardés ; tubes pastel à lueur douce,
  borne graphite au liseré rose, collecteur graphite aux joints cyan éteints, lampes de la salle à 75 %
  (`SkinPalettes.LIGHTS`, `RoomSkin._lights`) ; rien qui éblouisse). Ascenseur (`CabinSkin`) : guirlande et couronne, serpentins et confettis, fanions et
  œufs, toiles et citrouille, tubes pastel. Outils : d'origine
  ou Néon (pièces notées par `SkinPalettes.tag`, rhabillées par `Player.reskin`) ; la tête de la pioche garde la couleur
  de son palier. Plus tard : skin de salle publié au groupe (voisins, spectate).
