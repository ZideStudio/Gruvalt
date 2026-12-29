# Joueur et outils

- **Actions** : principale (`hit`, clic gauche) pour frapper, expulser, vider le seau, cliquer un écran, enfoncer un bouton (ascenseur
  compris), ramasser la pépite visée (sauf aspirateur en main) ou lancer celles qu'on tient ; secondaire (`alt`, clic droit) pour aspirer ou ramasser au seau ; E pour utiliser et ramasser. Toutes réglables (souris ou clavier).
  Molette : outil suivant ou précédent (paramètre `scroll_tools`, activé par défaut). Un emplacement par outil sur soi
  (`GameState.carried`), ordre dans `GameState.tools` (sauvegardé) ; barre et inventaire en ont autant ; les touches
  `tool_1` à `tool_3` visent un emplacement ; un outil ramassé prend le premier libre. Réglage « Position des outils » (`left_tools`, à droite par
  défaut) : à gauche, pose de `ToolDeploy` en miroir (le joueur seul, jamais `SpectateHand`), ombre aussi. **Changer d'outil** (`ToolDeploy`,
  main de la vue qui porte les trois) : celui en main se range, le nouveau sort (`tool_swap` : [rangement, sortie] en s,
  moins d'une seconde en tout), à l'animation de déploiement de son skin (`scripts/cosmetics/CLAUDE.md`) ; un outil ne
  sert (ni coup, ni aspiration, ni seau, ni lancer) qu'une fois sorti (`steady`) ; lancé ou rendu à la forge, il quitte la
  main d'un coup (`drop`). **Inspecter** (`inspect`, Y ; `ToolInspect`, poses `InspectAnims`) : variante de l'animation
  de déploiement portée, de la pose en main à elle-même (`tool_inspect` : [durée, fondu] en s) ; l'outil sert toujours,
  une autre action (`ToolInspect.CANCEL`, molette), un autre outil ou un rangement l'arrêtent, Y la rejoue ; arrêt et
  reprise glissent depuis la pose affichée.
- **Frappe continue** (`PickAuto`, amélioration `pick_auto`, au -7) : un clic sur un bloc et la pioche frappe seule tant
  qu'un bloc est visé, au travers des pépites devant lui (clic simple aussi : pioche en main, une pépite devant un bloc à
  portée ne le cache pas ; E la ramasse toujours) ; sans bloc visé, elle attend sans frapper, et s'arrête au-delà de
  `pick_auto_grace` s ; outil changé, menu, écran ou mains
  pleines l'arrêtent ; suspendue pendant l'envol des étoiles d'un bloc bonus, sauf nouveau clic sur un bloc ; coupée au terminal (interrupteur, `GameState.enabled`), elle ne part plus. **Fusion** (`fuse`, paliers `steps` : 2 en phase 2, puis 4, 8, 16, 36 en phase 3) : k pépites d'un même minerai par
  place du sac (`GameState.bag_count` compte des places), expulsées en une seule pépite plus grosse qui les vaut toutes
  (`Fragment.count`, taille en log : `Fragment.grown`).
- **Écrasé** (`PlayerMovement.squash`, 0 à 1, imposé du dehors : montée express de l'ascenseur) : accroupi de force, plus
  bas qu'accroupi, sans saut.
- **Mode cinématique** (`CineMode`, console `cine`, mode dev seulement) : la souris donne une cible que la vue
  rattrape image par image (`_process`), marche ralentie aux départs doux ; double saut (même en l'air) : vol libre,
  `collision_mask` à 0 (traverse tout), saut/accroupi pour monter/descendre, Maj pour aller plus vite (marche et vol), double saut pour retomber ; un vol
  d'épreuve (`drive`) ou une arrivée par l'ascenseur (`build_level`) le coupent. Ni ombre ni tache au sol
  (`PlayerShadow.vanish` : retirées de l'arbre).
- **Lancer** (`throw`, A sur AZERTY, touche physique Q ; `ToolThrow`) : maintenue, la force monte (`items.throw_charge`, `throw_speed`), arc autour du
  réticule (`ThrowCharge`) ; relâchée, l'outil devient un objet du monde (`ToolItem`, `scripts/world/items/`) et le
  dernier outil choisi encore sur soi revient en main (`Player.recent`).
- **Inventaire** : réserve fixe de l'aspirateur plus le sac à dos (onglet « sac à dos » du terminal) ; rempli et vidé
  seulement par l'aspirateur (clic gauche pour expulser ses pépites, de la buse vers le réticule ; clic droit pour
  aspirer, autant de pépites qu'il reste de place). Jauge de LED sur la bande noire de son flanc (skin d'origine aux couleurs du seau) ;
  gâchette tirée en aspirant et à chaque tir (`VacuumModel`). Aspistolet débloqué au -4, au niveau d'un seau
  amélioré dès sa base ; cadence d'envoi (`Player.send_gap`) : le premier tir part à l'appui, puis la cadence monte de
  1 / `send_start` à `send` d'un même facteur par seconde (elle double à intervalle régulier, `send_ramp` : [base, s par
  doublement]) : au niveau de base 500, 410, 350, 310 ms ; au maximum, ~4 s de montée sensible jusqu'au bout ;
  plusieurs tirs par image au besoin (`SEND_BURST`). Aspiration (`VacuumStream`) : cône relevé toutes les `SCAN` frames,
  les plus proches d'abord, au plus `STREAM` pépites tirées à la fois, qui traversent les autres (`Fragment.tow`) ;
  inventaire changé : `GameState.items()` (signal une fois par frame), jamais `items_changed.emit()`. Portée
  d'expulsion (`throw_range`, distance avant d'être tombée d'un mètre) : gravité réduite le temps de la couvrir (`Fragment.glide`).
- **Gants** : fournis d'emblée (rien à débloquer), transport à la main de 1 à 10 pépites : une au niveau 0, une de plus
  par amélioration (`grab`) ; leur détection (`grab_assist`) ne sert qu'à eux, jamais au seau.
- **Seau** (`Bucket`, outil 2, entre la pioche et l'aspirateur, débloqué au -12 ; améliorations en phases 1 et 2
  seulement, l'aspistolet le relaie ensuite) : sa propre réserve (`GameState.bucket`, capacité `bucket_size`,
  « capacité du seau ») : pépites visibles dedans, en tas bas étalé, et trois petites LED sur la poignée de l'anse (jauge comme
  l'aspirateur, `VacuumGun.light`). Action secondaire ou E maintenus : un coup d'écope toutes les `bucket_scoop` s prend
  les `bucket_grab` pépites les plus proches du point visé (sol, bloc ou pépite, à portée des mains : pas besoin de
  viser une pépite) dans `bucket_reach` ; action principale, ou E sans rien à prendre, **maintenue** : il se renverse et
  les pépites en tombent une à une (« vitesse de vidage ») ; lâchée, il se redresse. Débit (`Bucket.rate`) : de mi-chemin du niveau d'avant
  (la base au niveau 0) à `bucket_pour`, selon l'efficacité de la secousse (`BucketShake.power`, `bucket_shake`) : elle
  monte en secouant la vue de gauche à droite, retombe sinon ; de haut en bas ne compte pas (mauvais geste). Jauge
  sous le réticule pendant le versement (`ShakeGauge`), et carte d'astuce, seulement après un achat de `bucket_pour` ;
  secoué, le seau tremble plus fort (`BucketAnim.SHAKEN`). Animations (`BucketAnim`) : écope en trois temps
  (côté, balayage, remontée), copies des pépites prises qui filent à sa bouche (comptées à l'arrivée), secousse
  sinusoïdale du versement ; maillages dans `BucketModel`.
- **Pioche** : une seule existe ; forgée, elle sort de la livraison (`Items.forge_return`) ; fournie d'emblée : ses améliorations (vitesse de frappe, forge, frappe continue, frappe élargie) s'achètent directement. Modèle 3D
  tiré du dessin de son icône (`MenuCursor` : `HANDLE`, `HILT`, `EYE`, contour `HEAD` tranché par `Pickaxe`). Coup
  (`Pickaxe.attack`) : recul puis abattage, il porte quand le fer arrive, geste jamais plus long que le cooldown (cadence
  inchangée) ; rien à frapper ni à utiliser au réticule : coup dans le vent, qui siffle (`whoosh`).
- **Tremblement** (`Player.shake`) : le plus fort l'emporte, sans cumul.
- **Panini** (`SnackUse`) : des emplacements d'inventaire comme les outils, placés n'importe où dans l'ordre (six emplacements au plus : trois outils, trois paninis ; touches `tool_1` à `tool_6` = 1er à 6e emplacement), en main droite, mangé par l'action principale, jeté par le lancer ; voir `scripts/world/needs/CLAUDE.md`.
- **Tournevis** (`Screwdriver`, `Player.Tool.SCREWDRIVER`) : seulement en fin de phase 2 (`GameState.owns` : caisse du
  boss prise) ; il tourne les vis du tableau électrique (`twist`) ; on ne le lance pas. Le tourbillon du boss du -1
  vide l'inventaire (`GameState.stripped`, phases 2 et 3) jusqu'à la chute suivante ; au 0, portes grandes ouvertes, les bouches de la
  cabine aspirent ce qu'il porte (`ToolStrip`).
- **Fusibles** (`FuseHand`, `Player.Tool.FUSE`, emplacements `fuse_burnt`, `fuse_good` ; celui du moteur ne se retire pas) : retirés du
  tableau de la cabine (`FuseBox.tap`), ils prennent un emplacement et passent en main (`Player.slot`, comme les
  paninis : un seul pas de molette pour tous) ; reposés, ils quittent l'inventaire. Jamais lancés. Une mort, une
  nouvelle phase : remis au tableau, revissé (`Fuses.reset`). Septième touche `tool_7` (`Player.SLOTS`).
