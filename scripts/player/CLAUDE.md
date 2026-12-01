# Joueur et outils

- **Actions** : principale (`hit`, clic gauche) pour frapper, expulser, vider le seau, cliquer un écran, enfoncer un bouton (ascenseur
  compris), ramasser la pépite visée (sauf aspirateur en main) ou lancer celles qu'on tient ; secondaire (`alt`, clic droit) pour aspirer ou ramasser au seau ; E pour utiliser et ramasser. Toutes réglables (souris ou clavier).
  Molette : outil suivant ou précédent (paramètre `scroll_tools`, activé par défaut). Les touches `tool_1` à `tool_3`
  visent un emplacement, pas un outil : ordre dans `GameState.tools` (sauvegardé), outils débloqués toujours en tête.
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
- **Pioche** : toujours en main ; la débloquer au terminal (`pick`) ouvre ses améliorations (vitesse, forge). Modèle 3D
  tiré du dessin de son icône (`MenuCursor` : `HANDLE`, `HILT`, `EYE`, contour `HEAD` tranché par `Pickaxe`). Coup
  (`Pickaxe.attack`) : recul puis abattage, il porte quand le fer arrive, geste jamais plus long que le cooldown (cadence
  inchangée) ; rien à frapper ni à utiliser au réticule : coup dans le vent, qui siffle (`whoosh`).
- **Tremblement** (`Player.shake`) : le plus fort l'emporte, sans cumul.
