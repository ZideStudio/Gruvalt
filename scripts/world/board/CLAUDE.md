# Grand écran

- **Grand écran** (`Board`) : nom, argent, stockage et inventaire (seulement une fois le seau ou l'aspistolet débloqué) ; alerte plein écran pendant un boss. En groupe
  (`BoardGroup`) : en haut au milieu le pseudo montré et son argent, étage, phase ; en bas à gauche nos stats ; en bas à
  droite les joueurs, cliquables au réticule de plus loin que la main (`Board.REACH`, groupe `far_screens`) : un nom
  montre sa caméra (`SpectateView`) : disposition minimale et partagée seulement alors (sinon l'accueil habituel et la
  liste). Sa cabine (portes, écrans, saisie, gaine qui défile : `Wire.LIFT`) se voit ; brouillage croissant pendant la montée vers le 0, total au 0, pendant la
  chute, pendant tout un boss et pendant ses épreuves (« Épreuve en cours » : le groupe a les siennes au même moment) (décidé chez lui, `NetFeed` : il n'envoie plus rien).
  Nouvelle Ascension : page `phase` (`BoardPhase.play`), au fond d'une nouvelle phase, portes ouvertes dans la salle éteinte, avant « Déjà de retour ? »
  (`Comeback`, en fondu à l'allumage) : nouveau titre entre des
  flèches vertes qui montent, 5 s en entier, prestige dessous (bonus en exposant), « (finale) » à la dernière Ascension, puis l'accueil.
  Classement de fin d'une épreuve commune : page `ranking` (`BoardRanking`, `trials/shared/`), bouton PASSER cliquable de loin.
