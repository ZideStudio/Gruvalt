# Salles voisines et vue des autres

- **Salles voisines** : construites par les mêmes constructeurs, `w.rival` rempli. Tout poste qui tourne (process,
  écran, lumières) s'y fige de lui-même (voir `Board`, `Terminal`, `Collector`, `SlotMachine`, `FloorLights`).
- **Salles voisines** (`Neighbors`) : la même salle de chaque côté, devinée par les vitres sales ; son grand écran
  montre un autre joueur, le même toute la partie (`GameState.rivals`). En groupe : le vrai voisin de l'anneau, sa salle à
  sa vraie taille (réglages de sa phase, `Economy.within`), allumée seulement s'il est à notre numéro d'étage (toute
  phase) : sa silhouette noire (`RemoteAvatar`) devant un contre-jour, son grand écran, sa grille ; sinon éteinte.
  Posture des besoins (`Pose.posture` : assis aux toilettes, couché au lit ou au sol, `NeedsRunner.posture`) et panini en
  main (outil 4 ; `acting` + `gesture` : bouchées, `SnackUse.progress`/`pose_at`) montrés en silhouette comme en vue regardée ;
  emotes aussi (`Pose.emote` : bras qui salue, pioche levée, seau sur la tête, étoile au sol).
- **Vue d'un joueur regardé** (`SpectateView`, sur notre grand écran) : sa salle rebâtie à ses skins (`Wire.LOOK` →
  `w.rival.look`, lu par `RoomSkin` et `CabinSkin` ; pas pour les voisines) ; tout joué ~0,1 s en retard sur une seule
  horloge (`NetClock` : heure de l'émetteur en ms sur 16 bits dans `POSE` et `FRAGS`) : caméra et gestes interpolés
  (`PoseBuffer`, aussi pour les silhouettes `RemoteAvatar`), ses vrais outils et leurs animations (`SpectateHand`, porteur
  d'une `ToolDeploy` comme `Player` ; ses emotes : pioche levée, seau sur la tête, œil au sol), pépites (`SpectateFrags` : `Fragment.slot` comme identifiant, glisse, roule, naît et
  part en douceur), grille (`SpectateGrid` : places fixes, coups, casse, chutes ; cases appliquées `NetClock.DELAY` après
  leur arrivée), poussière et sons bas sur notre écran (`SpectateFx`), ascenseur lissé (`SpectateLift.step`). Rendu
  (`SpectateRender`) : chaque image et pleine résolution face à l'écran (toute distance), une sur 4 à mi-résolution de
  dos, rien hors de la page ; une sur deux si nos images dépassent le budget. Mesures : console `net spectate`.
- **Émission** (`NetFeed`, `FeedFrags`) : pose à tout le groupe en salle et en épreuve commune synchrone (hologrammes
  chez chacun, `Holograms` ; silhouette chez les voisins présents, sauf pose d'épreuve : `Pose.trial`, ignorée aussi par la vue regardée), à ceux qui regardent seulement pendant la montée vers le 0, à personne caché ;
  skins à tout le groupe (une fois par membre, puis à chaque changement) ; seules les 400 pépites les plus proches de notre caméra (`FeedFrags.KEEP`), celles devant elle d'abord, hors champ un envoi sur 4, rappel de 12
  immobiles par seconde ; grille comparée à 20 Hz par empreinte ; au-delà de 3 spectateurs, pépites moitié moins.
  L'état de notre vue (`_view_state`) sert aussi à la présence Discord (`DiscordPresence.view`) : relevé en solo aussi, une fois par seconde.
