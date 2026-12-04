# Terminal

- **Terminal** (GRUVALT-OS) : accueil à 6 cases (3 × 2), Améliorations (les onglets d'achat), Prestige (à venir : fermée, nom brouillé), Cosmétiques (voir ce mot), Registre (débloqué au -9 : Pépites, Prison, Statistiques), Missions
  (débloquées au -4), Tutoriels (toujours, liste et fiche sur une page) ; écran 16:9. S'en servir (clic ou E) l'allume et cadre la vue
  devant lui (`TerminalView`) : petite pioche pour curseur, action secondaire = retour, molette (ou glissé à deux doigts du trackpad : `ScreenUI._pan`) = liste qui défile,
  jamais de pagination (`TerminalKit.scroller`, position retenue par `TerminalKit.keep` tant qu'on reste sur la page) ; Échap bref : page précédente ; Échap tenu 100 ms (le bouton rouge se remplit),
  Échap à l'accueil, ou le joueur emporté (Roombot) : vue rendue au joueur, écran allumé sur sa page ; le bouton rouge : pareil, terminal
  éteint, accueil au retour. Barre du bas : description de ce que vise le curseur, sinon « Maintenir Échap » à 20 % ; « Tout marquer comme lu » à droite, à l'accueil. Tutoriels : rouverts sur la première fiche nouvelle, sinon la dernière lue (`GameState.guide`). Seul le panneau
  d'information du HUD reste (`Hud.screen_view`). Ce qui n'est pas encore trouvé : silhouette noire, texte brouillé (`Scramble`).
  Fil d'Ariane en haut. Notifications (`TerminalNews`, `Journal.seen`) : pastille rouge qui pulse (`NotifDot`), sur la flèche
  de retour s'il en reste ailleurs, voyant rouge de la coque, un bip une fois par nouveauté près du terminal. Allumé à
  l'arrivée dans une salle, son bouton l'éteint ou le rallume (`TerminalPower`) ; hors tension sur un étage de boss.
- **Machine** (`TerminalDesk`, coque `Kiosk.shell` partagée par le stockage et la livraison) : acier peint en
  pixels, sans quadrillage (surface `iron`, teinte du skin de la salle : `SkinPalettes.KIOSKS`, repeinte par `RoomSkin.refresh` via la
  marque `skin_paint`), marche en retrait autour des ouvertures, bandes « danger » au socle, montants carrés, conduites
  carrées à bagues (même langage que le collecteur). L'écran lui-même n'en dépend pas.
- **Registre** : Pépites (minerais, rouge et dorée « golden » des boss, trouvées au premier bloc cassé ou coup : `Journal.find`), fiche avec
  la pépite qui tourne (`NuggetView`) ; Prison, phase en cours seulement (aucune notion d'ascension au Registre), tour du 0 au plus profond qui défile, chaque étage sous son étage de
  maintenance, fiche qui défile (boss tus tant que l'étage n'est pas découvert ; le 0 connu dès la phase 2) ; **Statistiques** (`TerminalStats`) : onglet Épreuves (nos totaux de partie, `TerminalPrisonStats`, `Journal.totals` : chaque `record` compté) et onglet Besoins (`TerminalNeedsStats` : fois où chaque besoin vital a été soulagé, records des mini-jeux du lit ; brouillé tant que le sommeil n'est pas éveillé) ; fiche de pépite : ses étages découverts de la phase en cours, un par ligne, avec sa part ; (`FloorFacts` ; nos chiffres : blocs, pépites vendues, argent, temps) ; étage découvert = atteint (dérivé de `max_floor`).
  Nouvelle partie : ce qui est ouvert d'emblée passe pour vu (`TerminalNews.ack_existing`), aucune pastille.
