# Terminal

- **Terminal** (GRUVALT-OS) : accueil à 6 cases (3 × 2), Améliorations (les onglets d'achat), Prestige (à venir : fermée, nom brouillé), Cosmétiques (voir ce mot), Registre (débloqué au -9 : Pépites, Prison), Missions
  (débloquées au -4), Tutoriels (toujours, liste et fiche sur une page) ; écran 16:9. S'en servir (clic ou E) l'allume et cadre la vue
  devant lui (`TerminalView`) : petite pioche pour curseur, action secondaire = retour, molette (ou glissé à deux doigts du trackpad : `ScreenUI._pan`) = liste qui défile ou page suivante
  (`Terminal.wheel`) ; Échap : page précédente, et à l'accueil (ou le joueur emporté, Roombot) vue rendue au joueur, écran allumé ; le bouton rouge : pareil, terminal
  éteint, accueil au retour. Seul le panneau
  d'information du HUD reste (`Hud.screen_view`). Ce qui n'est pas encore trouvé : silhouette noire, texte brouillé (`Scramble`).
  Fil d'Ariane en haut. Notifications (`TerminalNews`, `Journal.seen`) : pastille rouge qui pulse (`NotifDot`), sur la flèche
  de retour s'il en reste ailleurs, voyant rouge de la coque, un bip une fois par nouveauté près du terminal ; « Tout marquer comme lu ». Allumé à
  l'arrivée dans une salle, son bouton l'éteint ou le rallume (`TerminalPower`) ; hors tension sur un étage de boss.
- **Registre** : Pépites (minerais, rouge et dorée « golden » des boss, trouvées au premier bloc cassé ou coup : `Journal.find`), fiche avec
  la pépite qui tourne (`NuggetView`) ; Prison, phase en cours seulement (aucune notion d'ascension au Registre), onglet Étages : tour du 0 au plus profond, chaque étage sous son étage de
  maintenance, fiche qui défile (boss tus tant que l'étage n'est pas découvert ; le 0 connu dès la phase 2) ; onglet Général : nos totaux de partie
  (`TerminalPrisonStats`, `Journal.totals` : chaque `record` compté) ; fiche de pépite : ses étages découverts de la phase en cours, un par ligne, avec sa part ; (`FloorFacts` ; nos chiffres : blocs, pépites vendues, argent, temps) ; étage découvert = atteint (dérivé de `max_floor`).
  Nouvelle partie : ce qui est ouvert d'emblée passe pour vu (`TerminalNews.ack_existing`), aucune pastille.
