# Terminal

- **Terminal** (GRUVALT-OS) : accueil à 6 cases (3 × 2), Améliorations (les onglets d'achat), Prestige (à venir : fermée, nom brouillé), Cosmétiques (voir ce mot), Registre (débloqué au -9 : Pépites, Prison, Statistiques, Carrière), Missions
  (débloquées au -8), Archives (voir ce mot) ; écran 16:9. S'en servir (clic ou E) l'allume et cadre la vue
  devant lui (`TerminalView`) : petite pioche pour curseur, action secondaire = retour, molette (ou glissé à deux doigts du trackpad : `ScreenUI._pan`) = liste qui défile,
  jamais de pagination (`TerminalKit.scroller`, position retenue par `TerminalKit.keep` tant qu'on reste sur la page) ; Échap bref : page précédente ; Échap tenu 100 ms (le bouton rouge se remplit),
  Échap à l'accueil, ou le joueur emporté (Roombot) : vue rendue au joueur, écran allumé sur sa page ; le bouton rouge : pareil, terminal
  éteint, accueil au retour. Barre du bas : description de ce que vise le curseur, sinon « Maintenir Échap » à 20 % ; « Tout marquer comme lu » à droite, à l'accueil. Seul le panneau
  d'information du HUD reste (`Hud.screen_view`). Ce qui n'est pas encore trouvé : silhouette noire, texte brouillé (`Scramble`).
  Fil d'Ariane en haut. Tout titre de section (`TerminalKit.title`) qui suit déjà quelque chose dans sa colonne a un écart `GAP` au-dessus. Notifications (`TerminalNews`, `Journal.seen`) : pastille rouge qui pulse (`NotifDot`), sur la flèche
  de retour s'il en reste ailleurs, voyant rouge de la coque, un bip une fois par nouveauté près du terminal
  (`synth_terminal_news`, même timbre que le cours du marché). Pastille d'une ligne (amélioration, mission, skin) : jusqu'à
  la sortie de son survol (`TerminalNews.dot`), sinon jusqu'à la sortie de la page. Une clé n'existe (`TerminalNews.current`)
  que si une ligne peut la montrer : rien des améliorations d'une phase suivante, ni des skins d'un onglet fermé. Allumé à
  l'arrivée dans une salle, son bouton l'éteint ou le rallume (`TerminalPower`) ; hors tension sur un étage de boss.
- **Archives** (`archives/` : `ArchivesIndex`, les catégories et leurs fiches ; `TerminalArchives`, la page) : tutoriels, astuces, épreuves, boss, bonus et besoins déjà vus, en
  sous-onglets (`TerminalKit.tab`). Une catégorie s'ouvre à sa première fiche vue ; avant, silhouette noire et nom brouillé. Découverte : pastille (`arch:<catégorie>`) jusqu'à
  l'ouverture de son onglet. La page s'ouvre sur la première fiche nouvelle, sinon sur la dernière lue (`GameState.guide`). Nouvelle carte d'information (`InfoTips`) : la ranger dans `ArchivesIndex.TIPS`.
- **Missions** (`missions/` ; règles : `scripts/core/CLAUDE.md`) : deux sous-onglets, Missions d'étage et Missions globales. Ordre : à réclamer, épinglées, les plus avancées ; la prime de l'étage ferme sa
  liste, cerclée d'or ; globales à venir brouillées, avec leur étage (une série commencée garde son nom) ; réclamées tout en bas, estompées. Une réclamation fait glisser les lignes (`flip`). En haut à
  droite, l'étage et ses missions finies, comme au grand écran, dans la cabine et aux lunettes RA. L'intitulé prend la place que laissent la récompense et la jauge, rogné au-delà : court
  (`MISSION_*`, `FEAT_*`), le détail dans la barre du bas.
- **Fermé dans cette édition** (`Edition.LOCKS` : Cosmétiques, Prestige, Statistiques, Carrière en démo et en bêta fermée) : case brouillée, sans effet, étiquette « VERSION FINALE »
  (`TerminalKit.tile`) ; jamais de pastille. Les chiffres se comptent quand même.
- **Améliorations** : les onglets de la phase en cours seulement (rien des suivantes : onglets, lignes, crans) ; des
  fermés, seul le prochain à s'ouvrir (ou ceux du même étage) en silhouette noire, cliquable : « Rendez-vous à l'étage
  X » (`TAB_GO_FLOOR`) ; dernier onglet choisi retenu dans la sauvegarde (`GameState.upgrade_tab`) ; machines dans
  `TerminalMachineTabs`. Interrupteur (`"toggle"`, frappe continue) : au maximum, « ACTIVÉ » (vert) au lieu de « MAX »,
  un clic le coupe : « DÉSACTIVÉ » (rouge), sans effet (`TerminalRow.switch`, `GameState.switched_off`). Onglets dans l'ordre de leurs déblocages (`TerminalUpgrades.TABS`). Lunettes RA (`ar_*`, `scripts/ui/hud/ar/`) : leur propre onglet, déblocage de `ar_glasses` ; modules brouillés avant les lunettes (`TerminalTabs._ar`, « achète d'abord les lunettes »). Description propre à un niveau : clé `DESC_<ID>_<n>` si elle existe (celle du niveau à acheter). Dans un onglet, ce qui n'est pas encore accessible (déblocage plus loin dans la phase, achat
  d'abord) a sa ligne brouillée (`TerminalRow.hidden`), avec l'étage de son déblocage (en phase 3, toujours un étage : le
  sien ou celui de l'objet à acheter d'abord) ; la jauge compte les niveaux de la phase, crans rouges pour ceux qu'un
  étage plus loin débloquera (`caps`, `TerminalRow.CAP`), sans texte. Pastilles : une ligne au plafond relevé garde la
  sienne jusqu'à la sortie de son survol ou au clic (`Terminal._aimed`, méta `on_leave`, `TerminalUpgrades.seen`), son
  onglet aussi tant qu'une de ses lignes en a une (les lignes brouillées passent pour vues). Montants : `UiKit.money`
  (exact sous 10 000, puis 12,3K, 1,23M, 12,3B ; `DECIMAL_SEP`, `NUM_K`…).
- **Machine** (`TerminalDesk`, coque `Kiosk.shell` partagée par le stockage et la livraison) : acier peint en
  pixels, sans quadrillage (surface `iron`, teinte du skin de la salle : `SkinPalettes.KIOSKS`, repeinte par `RoomSkin.refresh` via la
  marque `skin_paint`), marche en retrait autour des ouvertures, bandes « danger » au socle, montants carrés, conduites
  carrées à bagues (même langage que le collecteur). L'écran lui-même n'en dépend pas.
- **Registre** : Pépites (minerais, rouge et dorée « golden » des boss, trouvées au premier bloc cassé ou coup : `Journal.find`), fiche avec
  la pépite qui tourne (`NuggetView`) ; Prison, phase en cours seulement (aucune notion d'ascension au Registre), tour du 0 au plus profond qui défile, chaque étage sous son étage de
  maintenance, fiche qui défile (boss tus tant que l'étage n'est pas découvert ; le 0 connu dès la phase 2) ; « Vente recommandée » (`SaleBadge`, conseil : `MarketAdvice`) :
  pastille dorée sur la pépite et sur l'étage qui rapportent le plus aux cours du moment, trajet déduit, toujours une de chaque dès que la Bourse est ouverte (l'étage en cours si rien ne le bat), et le gain estimé dans leur fiche ; la page se refait quand le conseil change ; **Statistiques** (`TerminalStats`) : interrupteur à droite des onglets, Général (toutes les sauvegardes réunies, `SaveTotals` : le carnet vivant plus ceux des autres emplacements relus du disque, `Journal.merge`, `GroupStats.merge` ; records du lit : le meilleur ; par défaut) ou Sauvegarde (celle-ci) ; sections en deux colonnes (`TerminalStats.columns`), lignes sans puce (`TerminalStats.line`) ; onglet Épreuves (nos totaux de partie, `TerminalPrisonStats`, `Journal.totals` : chaque `record` compté ; puis taux de réussite en tout, seul, en groupe et les épreuves les plus jouées, `Journal.trials`, hors boss), onglet Besoins (`TerminalNeedsStats` : fois où chaque besoin vital a été soulagé, records des mini-jeux du lit ; brouillé tant que le sommeil n'est pas éveillé) et onglet Multijoueur (`TerminalGroupStats`, `GroupStats` : temps en groupe, joueurs rencontrés, blocs et argent du groupe, coups de pioche entendus, emotes ; épreuves communes, médailles (`{medal:n}`), meilleur adversaire, victime préférée, meilleure place par épreuve ; tableau des meilleurs amis ; brouillé tant qu'on n'a jamais joué à plusieurs ; pseudos en `Label` simples) ; **Carrière** (`TerminalCareer`) : les dernières épreuves jouées, hors boss (`TrialHistory`, `Journal.history`, 50 au plus), une ligne chacune (icône `solo` ou `multi`, nom, niveau en carrés, médaille ou place en groupe sinon RÉUSSI / ÉCHEC, gain ou perte, il y a combien de temps), un clic ouvre sa fiche (`["registry", "career", date]`) : le classement figé, un tableau par niveau (`RankingLine`), ou notre seul résultat ; interrupteur Sauvegarde (par défaut) / Général (`TerminalStats.scope`) ; fiche de pépite : ses étages découverts de la phase en cours, un par ligne, avec sa part ; (`FloorFacts` ; nos chiffres : blocs, pépites vendues, argent, temps) ; étage découvert = atteint (dérivé de `max_floor`).
  Nouvelle partie : ce qui est ouvert d'emblée passe pour vu (`TerminalNews.ack_existing`), aucune pastille.
