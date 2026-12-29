# Hologrammes

- **Qui** (`Holograms`, monde principal seulement) : chaque autre membre du groupe, quel que soit son étage, à la place
  qu'il occupe dans sa salle (même taille partout) ; nourri de ses `Wire.POSE` (interpolées, `PoseBuffer`). Pur
  affichage. Teinte : sa couleur d'hologramme (`NetColors.of` : choisie par lui parmi 30, unique dans le groupe,
  attribuée par l'hôte ; `HologramShader.tint_of` : 10 teintes, puis plus claires, plus sombres) ; masqué (fondu de
  départ vers la caméra) si le réglage `holograms` est coupé ou si on l'a masqué pour la session (`Holograms.hidden`,
  menu Multijoueur) ; au-dessus de la tête son pseudo Steam, sinon son seul n° de prisonnier, et dessous, plus petit et plus pâle, le
  titre de son Ascension et son étage (`HologramTag`). Test sans groupe : console `holo` (avec `trial group` : en épreuve).
- **En épreuve commune** (synchrone, `Trials.tag`) : seulement ceux de la même épreuve au même niveau (`TrialSync.meets`
  sur `Pose.trial`, et `RoomTrial.peers.sees` : au tri, ceux de notre rond), ancrés là où l'épreuve le dit
  (`peers.anchor`, d'après la pose montrée, `Hologram.peers` : au tri, à leur poste du rond, puis au repère commun une fois `Pose.settled` ; `PoseBuffer` n'interpole pas d'un repère à l'autre), personne pendant le jeu à l'anomalie et à Écho (`TrialSync.UNSEEN`) ; ceux qui ont fini (`DONE`),
  seulement à ceux qui ont fini aussi, et alors tous ceux de la même épreuve, à tout niveau (classement) ; le gagnant du
  classement (`TrialRanking.stars`) s'enflamme (`HologramView.burn`, Feu), ses faisceaux restent allumés et sa caméra le suit avant tout autre ; ni `_in_blocks` ni
  `HologramSlabs` (les blocs y divergent). Étiquette : le statut s'efface, le pseudo descend se poser à sa place
  (`HologramTag.SLIDE`, `LOW`), l'inverse au retour en salle.
- **Épreuve commune perdue** (`Pose.out`, `Trials.out`) : il vole en éclats (`HologramBurst` : cubes à sa teinte, gravité, rebond au sol, son `holo_burst`), absent jusqu'à notre classement (phase `RANK`, `Hologram.ranked`), où il se reforme par le fondu habituel, ses éclats retombés ; rien à l'anomalie ni à Écho (`UNSEEN`).
- **Bonus de salle en cours** (`Pose.bonus`) : le même feu que le gagnant, sans faisceaux ni caméra ; rien pendant une épreuve (bonus en pause).
- **Feu** (`HologramFire`, uniform `fire` de la projection) : des langues à sa teinte (pas un feu orangé), qui entourent la
  silhouette (corps, outil, Roombot ; pas le bloc sous ses pieds) et montent jusqu'à `FLAME` m au-dessus de la tête,
  presque blanches au ras du corps, sombres aux pointes, avec quelques braises ; en pixels de la grille du corps, tout dans le shader (ni
  particules ni nœuds). Il prend et s'éteint par sa hauteur, jamais en opacité, et rentre avec la dissolution.
  L'étiquette monte au-dessus (`HologramTag.LIFT`).
- **Corps** (`HologramRig`) : personnage réaliste, jamais de pavés (exception voulue à la DA) : pièces lisses bâties
  en code (`HologramBody`, tête ovale imparfaite `HologramHead`) ; bassin, buste et arrière-bras d'un seul maillage à
  peau sur un squelette (`trunk`, `settle`) : pas de trait aux jonctions ; marche, accroupi (IK des genoux), saut, glissade,
  assis, couché ; bras selon `RemoteAvatar.arms`.
- **Rendu** (`HologramView`) : corps et main dans le monde à part d'un `SubViewport` par hologramme, rendus en basse
  résolution (`LINES`) par une caméra calée sur la nôtre, recollés par un carré face à nous (`HologramShader.PROJECTION`) :
  pixels, halo flou, balayage, scintillement, tranche décalée. Le carré cache derrière murs et mobilier.
- **Outils** : la main de sa vue (`SpectateHand`, à ses skins reçus `Wire.LOOK`) près de son corps (`HologramRig.hold`) :
  gestes, déploiements et inspections comme sur son écran ; le bras droit, plié, tient l'outil à sa place de repos sans
  suivre ces animations (`reach`, IK ; `HologramHands.SWAY`). Appui (`Hologram.press`, tri en rond) : la main gauche
  ou droite va au bouton et revient (`HologramRig.reach`, bras au choix). Toujours à la couleur de l'hologramme, jamais celles des skins.
  Bras sortis du buste, sans épaule.
- **Roombot** (`HologramBot`) : quand un robot le porte (`Pose.riding`, `RoombotRide.carrier`), sa maquette sous ses
  pieds, à la couleur de l'hologramme, tournée vers où il file ; apparaît et s'en va en dissolution. Au Roombot volant
  (repère `flight`, `FlightTrial.carries`) : agrandi, bras et hélices (`HologramBot.flying`).
- **Blocs** (`HologramSlabs`) : debout sur un bloc de sa grille (celle de son étage, `Net.info` f et p) que la nôtre
  n'a pas, le haut d'un bloc sous ses pieds, son bas effacé en pixels (`BODY`, `cut`) : un bloc quelconque, pépites
  fixes sans couleur, rien de synchronisé ; une case par bloc foulé, en dissolution ; le carré de la projection grandit
  pour le couvrir (`HologramView.frame`, reach).
- **Emotes** (`HologramEmote`, `Pose.emote`) : signe de la main gauche, pioche levée au-dessus de la tête (sa main de vue
  montée), seau retourné sur la tête (le bras le lâche), étoile (il bascule en arrière, la tête descend tout droit,
  bras et jambes écartés : `HologramRig.emote`).
- **Sons** (`HologramSounds`, synthétisés : `holo_*`) : pas seulement, pas de bourdonnement ; pas discrets, métalliques
  et brouillés (pas de vrais pas), tout près seulement ; ses coups de pioche (`Pose.strikes`) audibles même caché dans
  nos blocs, mais bas : ils ne doivent jamais gêner.
- **Fondus** (`Hologram`) : toujours la dissolution en pixels, jamais une simple opacité. `presence` (`FADE` s dans
  les deux sens) à 0 au 0, pendant le tutoriel (jusqu'à la fin de son mot de la fin : `hush`), sur un boss, en épreuve (sauf commune : ses participants) ou pendant notre trajet (`Holograms.open`), quand il se tait
  (`STALE` : son épreuve, son boss, son 0), dans sa cabine (reportée sur la nôtre), dans nos blocs ; `near` au
  rapprochement, dissous dedans. Arrivée (sa première apparition, ou la nôtre dans le groupe) et départ du groupe (le
  sien ou le nôtre, `leave`) : ses pixels viennent de la caméra de la salle la plus proche ou y repartent
  (`HologramTransfer`, `SecurityCams.nearest`), il se forme ou se dissout à leur rythme.
- **Faisceaux** (`HologramBeams`) : au regard direct (rayon de l'œil à moins de `Holograms.AIM` m de l'axe du corps,
  sans mur ni bloc entre), depuis la caméra la plus proche qui le voit (`SecurityCams.nearest`, `SecurityCam.sees` : une sur chaque face de
  l'extracteur, qui ne voit que devant elle ; dessous, une des deux des murs), qui le suit
  (`SecurityCams.aims`) ; fins et pâles, toujours liés, seule leur opacité monte (lentement) et retombe en fondu.
