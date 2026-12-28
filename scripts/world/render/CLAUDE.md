# Rendu

- **Un seul rendu** (`Look`, via `w.look`) : la DA d'`ArtStyle`, au niveau de graphismes des paramètres (moyen,
  haut, épique). Plus de mode alpha.
  - **Formes franches** : pavés à arêtes vives (`Shapes.box`). Seuls les **détails des textures** sont en pixels (stries,
    tôle, rouille, trame, taches), pas les aplats ni la lumière ni les contours.
  - `w.material(c)` : aplat de couleur, ombrage toon (mobilier secondaire, boutons, écrans, pépites).
  - `w.surface(kind, c)` : shader procédural d'`ArtStyle`. Murs, sol et plafond de la salle en pixels de la taille de
    ceux des blocs (`"pixel": true`) ; mobilier (`iron`, `steel`, `cabin`, `door`, `fabric`, `carpet`) et
    carcasses (`machine` : panneaux, rivets ; `hazard` : bandes jaunes et noires) en pixels deux fois plus fins
    (`"pixel": 2.0`), vus de près. Pour toute surface texturée ; `kind` est une clé de
    `ArtStyle.SURFACES` (en ajouter une plutôt que coder un cas à part). `"world": false` pour ce qui bouge
    (blocs, cabine, portes), sinon la texture glisse.
  - `w.look.detail(node, niveau)` : décor affiché à partir du niveau 1 (toujours), 2 (graphismes hauts) ou
    3 (épiques). `w.look.shadow(lumière)` : ombre en épique seulement.
  - Le niveau change **sur place**, sans reconstruire : `Look.apply()` (décors, puis `ArtStyle.apply()` pour
    l'environnement et le rendu : résolution, bloom, brume, post-traitement). Un effet qui coûte a son niveau dans
    `ArtStyle.QUALITY`.
  - **Optimisation** : la 3D n'est jamais rendue à la résolution native (Retina : GPU saturé), même en épique
    (`ArtStyle.QUALITY`, agrandie en FSR) ; graphismes « épique » par défaut. Tout rendu secondaire (SubViewport) ne se rend que s'il sert (écran éteint caché, image
    d'une carte d'information ou d'un bloc de mode de jeu rendue quelques fois à son ouverture, puis figée) ; un suivi de contacts ou un process ne tourne que
    le temps où il sert. Le shader des surfaces est le plus lourd de l'image : un motif de force nulle ne s'y calcule pas, une tache (`blot`) s'arrête
    dès qu'elle ne peut plus apparaître ; tout motif ajouté fait de même. Un voile plein écran invisible se cache par `modulate.a = 0` (Godot ne le
    dessine plus), jamais par une couleur transparente (dessinée quand même). Au ralenti (`Settings.REST_FPS`) : fenêtre en arrière-plan, menu Échap
    laissé sans geste (`MenuIdle`).
  - Lumières : sans ombre et `light_volumetric_fog_energy = 0` sauf raison (la brume se paie par lampe). Toute
    lampe qui porte jusqu'au-dessus du plafond prend `light_cull_mask = MineFloor.ROOM_LIGHTS`. Ombres des projecteurs
    (`GridSpots`) : floues, atlas 2048 en 32 bits (`project.godot`), qu'exigent leurs biais faibles (ombres collées aux pieds).
  - Étage de maintenance (au-dessus du plafond) : noir, seule sa lampe l'éclaire (phase 3 : salle de monitoring éclairée, `control/`). Ses pièces passent par
    `RoomBuilder.dark()` (calque `MineFloor.DARK`) avec des matériaux `dark` (`w.surface(kind, c, false, true)`,
    `w.material(c, false, true)` : sans lumière ambiante).
  - Vérifier aussi le rendu, sans `--headless` (les shaders n'y compilent pas) :
    `$G --path . --quit-after 120 2>&1 | grep -iE "error|failed|at:"`
