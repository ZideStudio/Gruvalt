# Console de debug

- Debug uniquement dans `AdminConsole` (touche ² ou F1) et le raccourci F9. La console reste dans les versions
  exportées (mode dev), fermée (², F1 et F9 sans effet) tant que le code n'a pas été tapé au clavier de l'ascenseur
  puis OK (`Elevator.press` → `AdminConsole.unlock`, empreinte SHA-256 `DevFile.CODE` ; le code tapé est retenu, chiffré, dans `user://dev.sav` et revérifié à chaque lancement : la console reste ouverte jusqu'à `logout`, ou jusqu'à ce que le code change) ; ses commandes sont affichées en haut, une commande validée la referme (et le menu), flèche du
  haut : la dernière commande. `floor <étage> [phase] [prestige] [supplémentaire]` (phases 1, 2, 3 ; phase omise si
  le nombre dépasse 3 : `floor auto -33 13 26`) y place le joueur, dans la cabine portes
  ouvertes, sauf le 0 : montée depuis le -1 (`floor 0 1` : la montée au 0 de la phase 1) ; le fond d'une phase 2 ou 3
  (`floor -23 2`) : la suite d'une chute depuis le 0 (`ElevatorCrash`) sans la chute (phase recommencée, « Déjà de
  retour ? », étage éteint, puis écran de la nouvelle Ascension au grand écran) ; `floor auto <étage> [phase]` : pareil, avec la partie du joueur
  moyen de `balance_sim.py` à cet étage (`DevStates` : argent, améliorations, pioche, stockage ; boss d'en dessous battus ; carnet cohérent : minerais, épreuves et boss d'en dessous trouvés au Registre, paliers des missions globales déjà réclamés, totaux et chiffres des étages joués ; notifications d'avant l'étage vues, seules les siennes allumées ; missions de l'étage tirées à l'arrivée) ; `skipboss`, `skiptrial` : combat ou épreuve en cours gagnés ; `trial…` (`ConsoleTrial`, détail : `scripts/world/trials/CLAUDE.md`) : épreuve, `trial frenzy` : frénésie, `trial group…` : pour tout le groupe ; `ascension [phase] [prestige] [bonus]` : écran de
  nouvelle Ascension au grand écran (`BoardPhase`, prestige 0 : sans sa ligne, bonus en exposant) ; `logout` : mode dev quitté (code oublié, édition, saison, DLC et skins forcés oubliés) ; `give <minerai> [n] [s|e]` : n pépites (10 par défaut) au stockage (s) ou
  lâchées par l'extracteur (e) ; `season [christmas|newyear|easter|halloween|off|auto]` : saison forcée (sans argument : celle du jour et les périodes), skin de salle porté ou retiré comme au vrai changement ; `dlc [on|off]` : DLC simulé ; `skins [unlock|lock|reset]` : tous les skins et animations à nous (prestige, DLC, saisons, boss ; simulé, rien n'est gagné), retour à ceux vraiment à nous, ou skins gagnés oubliés (sans argument : l'état ; commandes dans `ConsoleSkins`, surcharges gardées dans `user://dev.sav`) ; `needs [besoin|all n | +n | -n | reset | tuto [reset|leçon]]` : jauges des besoins vitaux en % (n : valeur, +n et -n : relatif ; `food drink sleep bladder bowel`) et leçons forcées (`ConsoleNeeds`) ; `tips` : astuces à revoir ; `missions [new]` : missions finies, ou nouvelles missions d'étage ; `news` : notifications remises ; `net` : état du groupe (reste affiché),
  `net host|open|close|invite [nom]|join|leave|ping|say <texte>`, `net spectate` (`ConsoleSpectate` : débits par type
  de message depuis l'appel d'avant, temps de rendu de la vue regardée et de la nôtre, palier de rendu ; reste affiché) ;
  `holo [on|off]` (`ConsoleHolo`) : hologramme de test qui rejoue nos poses `Holograms.ECHO` s plus tard, sans groupe.
- **Édition** (`ConsoleMode`) : `mode [demo|beta|off|auto]` (`off` : jeu complet, `auto` : celle du build ; sans argument :
  l'état) ; gardée dans `user://dev.sav`, elle recharge la partie. `mode welcome [demo|beta]` : l'écran d'accueil de qui
  vient de cette édition-là, sans en changer.
- **Fin de la phase 2** (`ConsoleStory`) : `fuse kit` (caisse prise, tournevis en main, capot dévissé) ; `fuse swap`
  (grillé aux portes, bon à la lumière) ; `fuse <light|doors> <burnt|good|none>` : fusible posé ou retiré (sans
  argument : l'état) ; `deaths <n>` : morts dehors (portes refermables à la main dès 1, la carte à 2) ; `die` : mort tout de suite
  (`DeathFall`). Le tourbillon : `skipboss` au -1 de la phase 2 ; la montée : `floor 0`.
- **Machine à sous** (`ConsoleSlot`) : `slot <symbole>` (trois fois ce symbole : `cherry bar bar2 bar3 bell heart diamond seven`), `slot bars`,
  `slot cherries`, `slot lose` : ligne du prochain coup (et fin de la surchauffe) ; `slot hot` : surchauffe ; `slot reset` : surchauffe remise à zéro, tous les coups rendus, où qu'on soit.
- **Bourse** (`ConsoleMarket`) : `shortage [minerai]` : pénurie de ce minerai tout de suite (sans argument : un de ceux qui vaudraient une redescente, comme en jeu),
  `shortage off` : finie ; `market` : cours suivant, sans attendre la fin du cycle.
- **Bonus** (`ConsoleBonus`) : `bonus <type>` (`frenzy haste sale sweep pour vacuum column vein`) : lancé tout de suite ; `bonus block` : bloc bonus à la prochaine dalle ;
  `bonus stars` : l'envol des étoiles, puis un bonus tiré ; `bonus first` : le premier est à revoir, carte « Bonus » comprise ; `bonus off` : fin ; `bonus` : l'état.
- **Étage de maintenance** (`ConsoleMaintenance`) : `maintenance <étage> [phase]` (phase en cours par défaut) : le joueur à pied
  au-dessus de cet étage, devant la baie (fermée d'un mur invisible) ; en phase 3, la salle de monitoring, gardée allumée et
  animée tant qu'il y est (redonnée au même étage : la pile et la machine repartent de zéro) ; change d'étage comme `floor` s'il le faut (la partie en cours avec) ; retour : `respawn`.
- **Tournage** (`ConsoleCine`) : `cine [on|off]` : mode cinématique du joueur (`CineMode`, jamais sauvegardé, coupé par
  `logout`) ; `respawn` : retour à la cabine (`MineFloor.arrival_point`), vol coupé ; `burst [n] [minerai] [délai]`
  (`DevBurst`) : toutes les pépites de la salle effacées (sauf en main), grille effondrée, n pépites (défaut : le
  plafond) posées sur le sol de la grille, `CHUNK` par image, droites et immobiles, en rangées sans chevauchement
  (sinon le moteur les fait exploser), couche sur couche ; après le délai (2.0 s ; un nombre
  après le minerai, le second nombre, un nombre à virgule ou suivi de « s » : `burst stone 3`), la dalle retombe comme d'habitude (ombre au sol) et ses blocs les projettent partout ; refusé sur un
  boss, pendant une épreuve, le tutoriel ou avant l'allumage.
