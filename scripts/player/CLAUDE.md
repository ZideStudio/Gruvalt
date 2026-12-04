# Joueur et outils

- **Actions** : principale (`hit`, clic gauche) pour frapper, expulser, vider le seau, cliquer un écran, enfoncer un bouton (ascenseur
  compris), ramasser la pépite visée (sauf aspirateur en main) ou lancer celles qu'on tient ; secondaire (`alt`, clic droit) pour aspirer ou ramasser au seau ; E pour utiliser et ramasser. Toutes réglables (souris ou clavier).
  Molette : outil suivant ou précédent (paramètre `scroll_tools`, activé par défaut). Un emplacement par outil sur soi
  (`GameState.carried`), ordre dans `GameState.tools` (sauvegardé) ; barre et inventaire en ont autant ; les touches
  `tool_1` à `tool_3` visent un emplacement ; un outil ramassé prend le premier libre. **Changer d'outil** (`ToolDeploy`,
  main de la vue qui porte les trois) : celui en main se range, le nouveau sort (`tool_swap` : [rangement, sortie] en s,
  moins d'une seconde en tout), à l'animation de déploiement de son skin (`scripts/cosmetics/CLAUDE.md`) ; un outil ne
  sert (ni coup, ni aspiration, ni seau, ni lancer) qu'une fois sorti (`steady`) ; lancé ou rendu à la forge, il quitte la
  main d'un coup (`drop`). **Inspecter** (`inspect`, Y ; `ToolInspect`, poses `InspectAnims`) : variante de l'animation
  de déploiement portée, de la pose en main à elle-même (`tool_inspect` : [durée, fondu] en s) ; l'outil sert toujours,
  une autre action (`ToolInspect.CANCEL`, molette), un autre outil ou un rangement l'arrêtent, Y la rejoue ; arrêt et
  reprise glissent depuis la pose affichée.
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
  aspirer, autant de pépites qu'il reste de place). Jauge de LED sur la bande orange de son flanc. Aspirateur faible au départ ; portée
  d'expulsion (`throw_range`, distance avant d'être tombée d'un mètre) : gravité réduite le temps de la couvrir (`Fragment.glide`).
- **Gants** : transport à la main, de 1 à 10 pépites : une sans gants, deux dès qu'on les débloque (`grab` niveau 1,
  nom `"unlock"`), puis une de plus par amélioration.
- **Seau** (`Bucket`, outil 2, entre la pioche et l'aspirateur, débloqué au -12) : sa propre réserve (`GameState.bucket`,
  capacité `bucket_size`) : pépites visibles dedans, en tas bas étalé, et trois petites LED sur la poignée de l'anse (jauge comme l'aspirateur, `VacuumGun.light`). Action secondaire ou E maintenus : ramasse la pépite
  visée et ses voisines (portée des gants, un coup toutes les `bucket_scoop` s) ; action principale, ou E sans pépite
  visée : il se renverse et les pépites en tombent une à une (`bucket_pour` par seconde, moins que l'aspirateur).
- **Pioche** : une seule existe ; forgée, elle sort de la livraison (`Items.forge_return`) ; la débloquer au terminal (`pick`) ouvre ses améliorations (vitesse, forge). Modèle 3D
  tiré du dessin de son icône (`MenuCursor` : `HANDLE`, `HILT`, `EYE`, contour `HEAD` tranché par `Pickaxe`). Coup
  (`Pickaxe.attack`) : recul puis abattage, il porte quand le fer arrive, geste jamais plus long que le cooldown (cadence
  inchangée) ; rien à frapper ni à utiliser au réticule : coup dans le vent, qui siffle (`whoosh`).
- **Tremblement** (`Player.shake`) : le plus fort l'emporte, sans cumul.
- **Panini** (`SnackUse`) : des emplacements d'inventaire comme les outils, placés n'importe où dans l'ordre (six emplacements au plus : trois outils, trois paninis ; touches `tool_1` à `tool_6` = 1er à 6e emplacement), en main droite, mangé par l'action principale, jeté par le lancer ; voir `scripts/world/needs/CLAUDE.md`.
