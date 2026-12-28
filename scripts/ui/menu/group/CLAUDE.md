# Page Multijoueur

- `MenuGroup` assemble la page : profil et couleur en haut (`GroupProfile`, palette des 30 couleurs, favorites),
  milieu (`GroupLobby` : Rejoindre / Héberger ; en partie, les modes puis la carte « Partie », joueurs / places dans
  son titre : `GroupMembers`, joueurs, couronne au coin de l'avatar de l'hôte, icônes à infobulle, modale avant céder /
  exclure / bannir ; `GroupGames`, les autres parties ouvertes des amis, le plus de favoris puis le plus de joueurs
  d'abord, la moitié de la carte au plus, leurs joueurs au survol du nombre ; en pied, Quitter : l'hôte passe la main
  au plus ancien), amis à droite (`GroupFriends` : étoile des favoris sur l'avatar, enregistrée sans refaire la page,
  `Settings.store` ; aide et fenêtre Steam hors de la liste), Retour et réglages rapides en bas (`GroupQuick` : intitulé et `ToggleSwitch` ; partie auto, hologrammes,
  épreuves en solo `solo_trials`, ouverte aux amis).
- Modes de jeu (`GroupModes`, fonds : vues du jeu figées, `ModeShots` par `InfoShot` ; course : une vraie salle aux
  portes palières colorées, `RaceShot` ; course et tournoi rendus une fois par session, `InfoShot.keep`) : seul, le bloc du mode histoire
  en tête de Héberger ; en partie, colonne des trois modes entre Partie et Joueurs. Rien à cliquer : une infobulle au survol (déjà choisi,
  à venir, ou seul l'hôte choisit). Seul le mode histoire existe (« ACTUEL », « PAR DÉFAUT ») ; course à la surface et
  tournoi des épreuves sont « À VENIR ». Affichage seul : ni sauvegarde ni réseau.
- La page ne se refait que si sa `signature` change (jamais pour l'argent des autres) ; défilements, modale (`confirm`)
  et palette (`palette`) ouvertes vivent dans des statiques de `MenuGroup` et sont rouvertes après chaque reconstruction.
- Textes venus d'ailleurs (pseudos) : déjà passés par `SafeText` (`Net.name_of`), jamais comme format de `tr()`.
