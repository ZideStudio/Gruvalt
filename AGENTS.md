# AGENTS.md — règles pour les agents de code (Gruvalt)

Jeu 3D incrémental en vue FPS, Godot 4.7.2 / GDScript, par Zide Studio. Concept : `docs/GDD.md`. Contrôles : `README.md`.

## Économie de tokens (prioritaire)
- Pas de sous-agents ni de recherche web, sauf si une erreur l'exige. L'API Godot 4 est connue.
- Lire seulement ce qu'il faut : `grep -n` pour localiser, puis `Read` avec `offset`/`limit`. Ne pas relire un fichier qu'on vient d'écrire.
- Modifier par remplacements ciblés (`Edit`, ou un script Python avec `assert` sur chaque motif). Ne réécrire un fichier entier que s'il change en majorité.
- Pas de récapitulatif de fichiers dans les réponses. Réponses courtes.
- Le joueur teste lui-même et fait ses retours : pas de Movie Maker, pas de bot de playthrough, pas de captures d'écran.

## Vérification (toujours, après chaque changement)
```bash
G=/Applications/Godot.app/Contents/MacOS/Godot
$G --headless --path . --import 2>&1 | grep -iE "error|failed"
$G --headless --path . --quit-after 300 2>&1 | grep -iE "error|failed|at:"
```
Aucune sortie = OK. Pas de tests unitaires pour l'instant. Réseau touché (`scripts/net/`, `SafeText`, `Seating`) : aussi
`$G --headless --path . --script tools/net_fuzz.gd --quit-after 5 2>&1 | grep -iE "error|failed|échec"`.

## Structure
| Dossier | Rôle |
|---|---|
| `scripts/autoload/` | `Economy` (formules + `data/balance.json`, vue de la phase en cours : `set_phase`), `GameState` (partie, phase, carnet `journal`, 9 emplacements de sauvegarde `user://save_N.sav`, JSON chiffré + vignette `save_N.png`, touches par défaut), `Settings` (paramètres `user://settings.json`, langue, touches : celles en conflit, entre actions ou avec la console et F9, en rouge et sans effet en jeu ; astuces déjà vues `tips` ; mode de la fenêtre aussi dans `user://window.cfg`, lu avant sa création), `DiscordPresence` (Rich Presence, paramètre `discord` désactivé par défaut : IPC local de Discord, tube nommé sous Windows, relais `nc -U` sous macOS/Linux ; rien en headless), `Net` (multijoueur : groupe via Steam ou instances locales, filtre de tout ce qui arrive ; rien en headless) |
| `scripts/core/` | Données pures sans nœuds (`Stash` : contenus de pépites, inventaire, stockage, seau ; `BlockField` : piles de blocs, `SlotOdds` : tirage et gains de la machine à sous, `Rivals` : joueurs des salles voisines ; `Seating` : places du groupe, `Pose` : pose d'un joueur sur le réseau, `SafeText` : texte venu d'ailleurs rendu inerte ; `Journal` : carnet de la partie, notifications vues, trouvailles, missions, chiffres par étage ; `Missions` : contrats et faits d'armes ; `FloorFacts` : faits d'un étage de toute phase) |
| `scripts/world/` | `MineFloor` (racine du jeu, étages empilés), `RoomBuilder` (géométrie statique, mobilier), `Shapes` (maillages arrondis et courbes), `Look` (niveau de détails, caches de matériaux), `ArtStyle` (DA : shader béton, lumière, post-traitement, niveaux de graphismes) + `ArtShaders` (sources des shaders) + `SurfaceShaders` (ceux du 0 et de la chute), `CelShading` (DA : contours, toon ; contour de survol), `Blocks` (grille de blocs d'un étage, une ou deux couches) + `BlockFall` (largage, gravité, pépites écrasées projetées vers les murs, joueur repoussé) + `BlockDamage` (casse progressive), `Extractor` (caisson du plafond qui largue les blocs ; géant au-dessus d'un boss), `Maintenance` (étage de maintenance : tapis et file de blocs au-dessus du plafond), `Shaft` (hauteur des étages dans la gaine), `BossEvent` (boss en temps limité : alerte, décompte, faces, événements, victoire ou renvoi) + `BossBlock` (bloc géant : chute, hologramme, explosion) + `BossNubs` (pépites noires et rouges du bloc) + `BossFace` (visage de pépites de la face à attaquer) + `BossGolds` (pépites dorées), `Events` (événements de salle : tirage avant un largage) + `EventSync` (épreuves communes du groupe : déclenchement par n'importe qui, ordre de tirage, départ reçu ou gardé) + `RoomEvent` (déroulé commun : alerte, résultat, gain ou perte) + `MovesEvent`, `ColorsEvent`, `FillEvent`, `PressureEvent`, `TargetsEvent` + `WallTarget` (cible murale), `DinoEvent` + `DinoRun` (la course) + `BoardDino` (sa page du grand écran), `RainEvent` + `RainCeiling` (plafond de petits extracteurs jointifs, en MultiMesh, et leurs zones de chute), `FreezeEvent` + `BoardFreeze` (sa page du grand écran) + `BossView` (le boss en 3D, SubViewport), `AnomalyEvent` + `Anomalies` (catalogue des changements de décor ; mobilier nommé par `RoomBuilder`) + `AnomalyDecor` (suite du catalogue : meubles renversés, fenêtres, plafond, murs, portes), `RoomLights` (éclairage de la salle noté dans `w.rig` : coloré par le boss, éteint par un événement, relancé par à-coups en nouvelle partie), `Tutorial` (nouvelle partie : cabine close, salle éteinte, puis objectifs pas à pas au panneau d'information) + `TutorialSteps` (textes, images, repères et conditions des étapes), `InfoShot` (image figée d'une carte d'information : vue d'une caméra de la salle, ou le cratère vert), `InfoTips` (astuces montrées une fois : groupe, boss gagné ou perdu, phase 2, accroupi), `Arrival` (étage découvert : éteint jusqu'à la sortie de la cabine, comme un boss), `FloorLights` (balisage lumineux au sol), `Carpet` (tapis d'honneur de la porte palière aux croix), `GridSpots` (quatre projecteurs aux coins du plafond, braqués sur la grille ; rouge faible pendant un boss), `Neighbors` (salles voisines, en décor, derrière des vitres dépolies : `WindowGlass` ; en groupe, celles des vrais voisins) + `RemoteAvatar` (silhouette d'un autre joueur), `NetFeed` (ce que notre salle envoie : pose, grille, statut, vue, pépites ; brouillage du 0), `SpectateView` (vue d'un autre joueur, salle reconstruite dans un monde à part, éclairée comme la nôtre : `lit` de `MineFloor.rival`) + `SpectateLift` (son ascenseur : cabine, portes, écrans, gaine grise en trajet), `FuseBox` (tableau électrique de la cabine), `CabinPurge` (aspiration des pépites de la cabine), `SaveShot` (vignette de sauvegarde), `Elevator` (logique) + `ElevatorCabin` (construction, ×`Elevator.SCALE`) + `elevator/LiftArrow` (flèche de l'indicateur d'étage du linteau : points de LED qui défilent dans le sens du trajet, d'après la hauteur de la cabine, chute et vue d'un joueur comprises) + `ElevatorSound` (musique d'attente, carillon en avance, portes) + `ElevatorCrash` (chute du 0 au fond de la phase suivante), `Surface` (le 0 : abri, vitres qui mentent, porte qui force) + `SurfaceNature` (paysage du cratère, vert ou mort), `Comeback` (« Déjà de retour ? »), `Collector` (vente), `Kiosk` (grande borne contre le mur du terminal : stockage, machine de l'écran, livraison, d'un seul tenant ; coques creusées d'une ouverture profonde : `shell`) + `StorageCollector` (stockage personnel, colonne gauche : bouche profonde, ventilateur, poussière aspirée à l'approche) + `Dispenser` (zone de livraison, colonne droite : goulotte à bandes de danger, trappe orange, gyrophare ; n'expulse que les pépites des missions), `SecurityCams` (caméras de surveillance : mur du collecteur, au-dessus de la borne, coin de la cabine ; une seule allumée, celle de la cabine si le joueur y est, sinon la plus proche) + `SecurityCam` (une caméra : tête qui suit le joueur, voyant rouge), `Roombots` (flotte des robots ramasseurs : cibles, choix selon l'intelligence, route autour des croix, pépites vidées guidées au collecteur) + `Roombot` (un robot : états, rebonds, éjection) + `RoombotRide` (le joueur debout dessus) + `RoombotRoute` (routes autour des croix) + `RoombotEscape` (déblocage : détour, pépite abandonnée, saut hors de la grille) + `RoombotModel` (maquette : verre et petit tas de pépites, antenne, brosse), `Terminal` (GRUVALT-OS, meuble du milieu de la borne : page `path`, voyant, bip) + `terminal/TerminalCue` (repère dans l'écran : cadre et triangle sur le bouton à cliquer, clés `wanted` posées par le tutoriel, `TutorialSteps.SCREEN_CUES`) + `TerminalDesk` (la machine : niche de l'écran, clavier aux caractères brouillés, « GRUVALT » gravé, conduites) + `TerminalView` (vue écran : caméra devant, pioche pour curseur, Échap) + `TerminalNav` (fil d'Ariane, flèche de retour) + `TerminalHome` (accueil à 6 cases sur deux lignes, Prestige et Cosmétiques à venir, « Tout marquer comme lu ») + `TerminalKit` (briques des pages) + `TerminalNews` (notifications) + `TerminalUpgrades` (rangée d'onglets) + `TerminalTabs` (contenu des onglets, achats) + `TerminalRow` (ligne d'achat : jauge, effet actuel → suivant, prix ; description au survol) + `TerminalRegistry` + `TerminalOres` (pépites) + `NuggetView` (pépite qui tourne) + `TerminalPrison` (tour des étages) + `TerminalPrisonFacts` (fiche d'étage) + `TerminalPrisonStats` (onglet Général) + `TerminalMissions` + `TerminalMissionRow` + `TerminalGuide` (tutoriels relus) + `TerminalPower` (marche/arrêt), `Board` (grand écran) + `BoardFrame` (coque incurvée, LED) + `BoardStatus` (accueil) + `BoardMissions` (missions épinglées) + `BoardAlert` (alerte plein écran) + `BoardGroup` (accueil en groupe : liste des joueurs, caméra de l'un d'eux, nos stats), `Microwave`, `WaterTap`, `Toilet`, `SlotMachine` (logique) + `SlotCabinet` (construction) + `SlotLever`, `Fragment` (pépite), `Sfx` (bruitages : lecteurs réutilisés, 3D ou d'interface, débit plafonné ; chocs des pépites), `Music` (musique de salle au hasard, morceaux de boss, fondus ; étouffée dans la cabine ; coupée par une épreuve qui n'en veut pas : `silent` ; morceau final `epic`, joué une fois avant tout le reste ; une épreuve sans morceau reprend celui d'une autre : `ALIASES`) |
| `scripts/world/events/` | Épreuves ajoutées depuis Écho, une par sous-dossier : `echo/` (`EchoEvent` : piano, étapes par salves, version électro ; `PianoModel` : piano géant, touches visées et cliquées, graves à gauche du joueur, celles de la démo cernées d'un contour lumineux ; `PianoScore` : partitions de `data/piano_songs.json`, salves par niveau, étapes, choix du morceau), `lasers/` (`LasersEvent`, `LaserBeam`), `flight/` (`FlightEvent` : vol, `Player.drive` ; `FlyingBot` : Roombot à hélices ; `Hoops` : cerceaux d'un parcours en boucle, bord solide), `gas/` (`GasEvent` : brume `ArtStyle.haze`, jauge ; `GasValve` : vanne tenue, grab/release, tournée en cercles du regard, flèches courbes), `stealth/` (`StealthEvent` ; `SweepCam` : caméra pendue qui balaie le sol selon son schéma, cône de lumière ; `StealthPlan` : chemin garanti), `flood/` (`FloodEvent` ; `FloodZones` : plan de largage par vagues ; `FloodWater` + `WaterShader` : eau à trois paliers, `ArtStyle.QUALITY` « water » ; `UnderWater` : vue sous l'eau, marche ralentie, jauge), `shared/` (`EventBlocks` : blocs posés par une épreuve, cassables ; `CrouchHelp` : carte « s'accroupir » d'une épreuve) |
| `scripts/world/blocks/` | Roche des blocs : `RockShader` (sa part du shader de surface, insérée aux repères `// @rock_…` d'`ArtShaders` : tout pris au centre d'un pixel ; au bord de chaque face, les pixels d'un voisin collé, sa texture et son éclat, ou les nôtres chez lui), `RockFringes` (franges vers les voisins, par une face ou pliées par une arête dans un coin rentrant ; numéro de texture de chaque bloc, `Blocks.model`, que ses voisins prolongent ; un bloc ne compte qu'une fois posé, `BlockFall.airborne` ; avancée et recul animés) |
| `scripts/player/` | `Player` (outils, touche d'action) + `Gloves` (pépites tenues à la main), `Pickaxe` (pioche en main : modèle, coup), `Bucket` (seau en main : ramassage, vidage, contenu visible), `VacuumGun` (aspirateur en main, « aspistolet » à l'écran : modèle, aspiration, expulsion), `PlayerUse` (boutons, postes, écrans, levier : action principale et E pareil) + `PlayerHints` (aide contextuelle : touche première seule, E pour les boutons et postes, clic pour les écrans), `PlayerMovement` (marche, accroupi, glissade, élan en l'air), `PlayerShadow` (ombre : mannequin en capsules rendu seulement dans les ombres, tenant une copie de l'outil qui en suit les gestes ; outils à l'écran sans ombre ; tache sous les pieds, un Decal) |
| `scripts/ui/` | `Hud` + `ToolBar` (outils sur un léger arc) + `ToolSlot` (icône et barre lumineuse) + `InfoPanel` (panneau « information » en haut à droite, sous les repères : cartes minutées, à compléter ou passables par Échap, ligne vide ; jamais plus haut que la moitié de l'écran, textes réduits ; devant le terminal, réduit à un onglet en bas à droite, `info/InfoTab` : flèche et titre, temps suspendu ; 15 % sous la souris) + `InfoMarker` (repère de l'objectif : triangle au bord de l'écran ou au-dessus de la cible ; `Hud.cue`, d'une autre couleur : la première note de chaque démo d'Écho, la face du boss à frapper) + `InfoArt` (images dessinées des cartes) + `EventArt` (image de la fiche de chaque épreuve, Tutoriels du terminal), `ToolInventory` (Tab : ordre des outils au glisser-déposer), `PauseMenu` (menu d'Échap : fond flouté, textes cliquables ; partie en pause derrière en solo, pas en réseau `GameState.online` ; musique en cours gardée selon `pause_music`) + `MenuSaves` (page Sauvegardes, 3 par page) + `MenuSettings` (page Paramètres) + `MenuCredits` (page Crédits, ex-onglet « À propos ») + `MenuGroup` (page Multijoueur : héberger, rejoindre par Steam, joueurs, invitations), `Chat` (chat du groupe et ses avis, au milieu à gauche), `AdminConsole` (debug), `ScreenUI` (écran 3D cliquable via SubViewport), `UiKit` (briques d'interface et palette des écrans), `Icon` (icônes dessinées), `SlotSymbol` (symboles des rouleaux, cernés), `Scramble` (texte pas encore découvert, pixels brouillés), `NotifDot` (pastille de notification), `LoadingScreen` (écran de chargement du démarrage : logo, barre de blocs, monde en pause derrière) ; `event_art/` (`EventSketches` : fiches des épreuves ajoutées, appelées par `EventArt`) |
| `scripts/net/` | Multijoueur : `NetLink` (transport) + `SteamLink` (Steam : groupes, chat, Networking Messages par relais seulement) + `LocalLink` (instances locales de l'éditeur, `--net=local`), `Wire` (protocole : liste blanche, tailles fixes) + `WireView` (messages de la vue d'un joueur : pépites, état, ascenseur), `NetGuard` (débits, sourdine), `NetRoster` (membres, places, voisins, données publiées, exclusion, sourdine), `NetPeople` (ce qu'on sait des membres : données de membre, mot de phase, ordre d'avancée), `NetAuto` (multijoueur automatique au lancement), `LinuxSteam` (Steam empaqueté sous Linux : Snap, l'API Steam regarde son dossier personnel le temps de l'initialisation ; Flatpak, le jeu se relance dans son bac à sable, numéros de processus partagés, argument `-- --no-flatpak-steam` pour l'éviter) |
| `addons/godotsteam/` | GodotSteam 4.24 (GDExtension, binaires de toutes plateformes) ; son greffon « Updater » reste désactivé (il téléchargerait des binaires seul) |
| `data/` | `balance.json` (toutes les valeurs d'équilibrage), `lang/<code>.json` (une langue par fichier : `en`, `fr`), `piano_songs.json` (partitions d'Écho et de ses versions électro) |
| `tools/` | `balance_sim.py` : simulation d'équilibrage (joueur moyen, chiffres dans `PLAYER` ; durée et réussite de chaque épreuve dans `EVENTS`, moyennées sur celles que tire l'étage) : temps par étage, achats ; `--solve --write` recalcule les prix d'ascenseur des durées visées (`TARGETS`) ; `--states` écrit `data/dev_states.json` (partie du joueur moyen à l'arrivée sur chaque étage, pour `floor auto` : à relancer après tout changement d'équilibrage) ; `music_levels.py` (ffmpeg) : gain de chaque musique pour un même volume perçu, dans `data/music_levels.json`, appliqué par `Music` (à relancer après tout ajout de musique ; retouches à l'oreille dans `EAR`) ; `net_fuzz.gd` : fuzz du protocole réseau et du texte reçu (headless, `--script`) ; `synth/` (`render.py`, sans dépendance Python, ffmpeg) : sons générés, notes du piano d'Écho (`sounds/piano`), versions électro de ses morceaux (`sounds/event/echo`), bruitages des épreuves (`sounds/synth`) ; à relancer après un changement de partition, puis `music_levels.py` ; `synth/trailer/` (`trailer.py [--stems]`) : musique de trailer, « Dans l'antre du roi de la montagne » en version longue (sections et tempos dans `score.SECTIONS`), rendue dans `trailer/` (ignoré par Godot et git : WAV 48 kHz 24 bits, MP3, repères `cues_<version>.txt`, `VERSION` de `trailer.py` dans les noms) ; couches communes dans `layers.py`, sons propres dans `voices.py` |
| `sounds/` | Sons du jeu : `music/` (salle, au hasard), `boss/` (décompte du boss), `event/<événement>` (musique d'un événement, en boucle ; `event/spare/` : morceaux en réserve, vide pour l'instant), `pickaxe/hit_1..5.wav` (coups dans l'ordre, à chaque bloc), bruitages à la racine (`Sfx.FILES`) ; générés par `tools/synth` : `piano/<midi>.wav` (notes d'Écho, `note_<midi>`), `synth/` (bruitages des épreuves, `synth_<nom>`), `event/echo/` (versions électro). Bruitages placés dans la salle en WAV mono 16 bits, sans métadonnées (sinon erreurs d'import) ; musiques en MP3, boucles courtes en WAV (MP3 : coupure au bouclage ; pas d'encodeur Vorbis) |
| `fonts/` | Les trois seules polices (et leur licence OFL) : Jersey 15 (textes), Science Gothic grasse (titres), Rubik Pixels (nom du jeu, argent du grand écran) |
| `logo/` | `gruvalt_full_white.png` : écran de démarrage (`application/boot_splash`, fond noir), repris par `LoadingScreen`, le logo `gruvalt_full.png` passé en blanc ; `gruvalt_icon.png` : icône de la fenêtre et des exécutables (`application/config/icon`), le G de `gruvalt_g.png` sur un carré blanc arrondi |

## Règles de code
- **Scènes construites en code.** `scenes/main.tscn` ne contient que la racine. Pas de `.tscn` ni de `.tres` supplémentaires, pas d'assets externes
  (exceptions : les polices de `fonts/`, les logos de `logo/`, les sons de `sounds/`, l'extension GodotSteam d'`addons/godotsteam/`, scènes de son greffon comprises). Sons joués par `w.sfx.at(id, pos)`
  (3D), `w.sfx.ui(id)` ou en boucle `w.sfx.loop(id, pos)` / `stop_loop`, jamais un lecteur créé à la main ; rien ne sonne en headless (pilote factice : fuites). Matériaux via `MineFloor.material()` / `MineFloor.surface()` (cache, voir ci-dessous), icônes via `Icon`.
- **Formes arrondies, sauf blocs et pépites.** Tout pavé visible passe par `Shapes.rounded_box(size)`
  (arêtes légèrement arrondies, maillage mis en cache) ou par `MineFloor.box()`, qui l'utilise (`sharp` pour les
  pans de mur qui se prolongent : un arrondi y creuse un joint que les contours encrent). Seuls les blocs,
  les pépites, la file de l'étage de maintenance et la poussière restent des cubes francs (`MineFloor.cube()`, `BoxMesh`) ; le
  paysage du 0 (`SurfaceNature`) est fait de maillages à facettes en MultiMesh, colorés par instance.
  Les collisions restent des `BoxShape3D`.
- **Mobilier volontairement imparfait** : légères rotations (de 0,02 à 0,1 rad) et décalages, rien n'est
  parfaitement aligné ni collé au mur. À regrouper sous un `Node3D` parent pour tourner l'ensemble.
- **Un seul rendu** (`Look`, via `w.look`) : la DA d'`ArtStyle`, au niveau de graphismes des paramètres (moyen,
  haut, épique). Plus de mode alpha.
  - `w.material(c)` : aplat de couleur, ombrage toon (mobilier secondaire, boutons, écrans, pépites).
  - `w.surface(kind, c)` : shader procédural d'`ArtStyle`. Murs, sol et plafond de la salle en pixels de la taille de ceux des blocs (`pixel`), béton gris. Pour toute surface texturée ; `kind` est une clé de
    `ArtStyle.SURFACES` (en ajouter une plutôt que coder un cas à part). `"world": false` pour ce qui bouge
    (blocs, cabine, portes), sinon la texture glisse.
  - `w.look.detail(node, niveau)` : décor affiché à partir du niveau 1 (toujours), 2 (graphismes hauts) ou
    3 (épiques). `w.look.shadow(lumière)` : ombre en épique seulement.
  - Le niveau change **sur place**, sans reconstruire : `Look.apply()` (décors, puis `ArtStyle.apply()` pour
    l'environnement et le rendu : résolution, bloom, brume, post-traitement). Un effet qui coûte a son niveau dans
    `ArtStyle.QUALITY`.
  - **Optimisation** : la 3D n'est jamais rendue à la résolution native (Retina : GPU saturé), même en épique
    (`ArtStyle.QUALITY`, agrandie en FSR) ; graphismes « épique » par défaut. Tout rendu secondaire (SubViewport) ne se rend que s'il sert (écran éteint caché, image
    d'une carte d'information rendue quelques fois à son ouverture, puis figée) ; un suivi de contacts ou un process ne tourne que
    le temps où il sert.
  - Lumières : sans ombre et `light_volumetric_fog_energy = 0` sauf raison (la brume se paie par lampe). Toute
    lampe qui porte jusqu'au-dessus du plafond prend `light_cull_mask = MineFloor.ROOM_LIGHTS`. Ombres des projecteurs
    (`GridSpots`) : floues, atlas 2048 en 32 bits (`project.godot`), qu'exigent leurs biais faibles (ombres collées aux pieds).
  - Étage de maintenance (au-dessus du plafond) : noir, seule sa lampe l'éclaire. Ses pièces passent par
    `RoomBuilder.dark()` (calque `MineFloor.DARK`) avec des matériaux `dark` (`w.surface(kind, c, false, true)`,
    `w.material(c, false, true)` : sans lumière ambiante).
  - Vérifier aussi le rendu, sans `--headless` (les shaders n'y compilent pas) :
    `$G --path . --quit-after 120 2>&1 | grep -iE "error|failed|at:"`
- **Fichiers de 300 lignes environ au maximum.** Au-delà, découper par responsabilité dans le même dossier, sur le modèle de `MineFloor` / `Blocks` / `RoomBuilder`.
  Tout nouveau code va dans un sous-dossier par responsabilité (ex. `scripts/world/events/<épreuve>/`, `tools/synth/`) ; l'ancien
  sera migré plus tard (les `class_name` ne dépendent pas du chemin : déplacer chaque `.gd` avec son `.uid`, corriger les chemins en dur).
- **Un objet interactif expose sa propre interface**, et `Player` reste générique :
  - action principale et E s'y valent (`PlayerUse`), seule la touche première s'affiche dans l'aide ;
  - `interact()` pour un poste ;
  - `click()` + `hovering()` pour les écrans ; ou vue écran (`ScreenUI.focus`, `key_handler`, `wheel_handler` : Terminal) ;
  - `grab()` + `release()` pour ce qui se tient (levier), jusqu'au relâchement de la touche qui l'a saisi : l'objet lit lui-même la vue du joueur ;
  - `hint() -> String` pour l'aide contextuelle, et `usable() -> bool` (facultatif) : faux, l'aide s'affiche sans
    touche (en panne, en surchauffe) ;
  - ou des métadonnées sur un corps statique : `press`, `on_press` (Callable), `hint`, `out` (normale de l'effet poussoir),
    `on_hit` (Callable qui reçoit le point touché : ce que la pioche frappe hors de la grille).
- **Équilibrage dans `data/balance.json`** : jamais de chiffre de jeu en dur dans le code. Une pépite vaut la valeur de
  son matériau à tous les étages : les plus profonds paient par leurs minerais rares. Par étage (`floors`) : grille,
  cellules à deux blocs (`top`) et à trois (`high`, parmi les `top` ; `"all"` : toutes), boss, minerais, `events` (ceux qu'il tire, sinon `event_kinds` de la phase) ; boss (`bosses`) : temps, pépites rouges par face, malus d'un
  événement raté, difficulté des événements, `rounds` (tours des quatre faces), `size` (côté du bloc), `events` (ceux qu'il peut lancer),
  `gold` (pépites dorées par face), `loot` (pépites lâchées à l'explosion) ; `boss_retry` : prix de la remontée vers un boss raté, à chaque échec.
  **Phases** : la phase 1 à la racine, chaque suivante dans `phases.<n>` (ses propres `floor_min`, `last_floor`,
  `elevator_prices`, `bosses`, `floors`, `single_red`, `gold_time`, `event_kinds`) ; `Economy.data` est la vue de la phase en cours. Amélioration : `tiers`
  (un palier par phase suivante : `max`, son propre prix de départ, croissance, pépites), `caps` (étage atteint → niveau
  maximal, dans sa phase de déblocage) ; `unlocks` : un étage de la phase 1, ou `[phase, étage]`.
- **Polices** : Jersey 15 (`fonts/Jersey15-Regular.ttf`) pour tous les textes, police par défaut du projet
  (`gui/theme/custom_font`, thèmes des écrans via `UiKit.TEXT_FONT`, `font = UiKit.TEXT_FONT` sur chaque `Label3D`) ;
  Science Gothic grasse, 700 (`fonts/ScienceGothic-Bold.ttf`, `UiKit.TITLE_FONT`) pour les titres, via `UiKit.title()` :
  alertes et décomptes du grand écran, titres de pages et d'onglets ; Rubik Pixels (`fonts/RubikPixels-Regular.ttf`,
  `UiKit.LOGO_FONT`) pour le nom du jeu (« GRUVALT ») et l'argent du grand écran seulement, via `UiKit.logo()`. Jersey
  est plus petite à taille égale : toute taille de texte passe par `UiKit.size()` (déjà fait par `UiKit.label()` et
  `ScreenUI.make_theme()`), pas celle des titres.
  Les licences OFL restent à côté et partent dans l'export (`include_filter`).
- **Contrôles qui remplissent leur parent** : `set_anchors_and_offsets_preset()`, jamais `set_anchors_preset()` (dans un
  parent déjà dimensionné, ce dernier garde la taille nulle du contrôle : écran gris, contenu collé en haut à gauche).
- **Textes affichés toujours via `tr("CLE")`**, clé en MAJUSCULES_SNAKE_CASE. Ajouter chaque clé dans `data/lang/en.json` (clé →
  libellé anglais) et sa traduction dans les autres fichiers de langue (`fr.json`…). Les écrans 3D ne retraduisent pas
  leurs textes (`auto_translate_mode` désactivé) ; un `Label3D` qui affiche un texte traduit fait de même. Une langue = un fichier
  `data/lang/<code>.json` avec `"_language"` (son nom dans la liste des paramètres). Les noms de `balance.json`
  sont des clés. Les montants s'affichent via `UiKit.money()` (chiffres groupés : 1 000), suivis de l'icône billet, jamais
  de « $ » : `{bill}` dans les textes du terminal, de l'aide (HUD) et des objectifs du tutoriel.
- Commentaires et docstrings (`##`) en français, concis : le pourquoi, pas le quoi. Identifiants en anglais.
- Coordonnées : un étage est un `Node3D` (`MineFloor.level`) centré sur la salle. Le mur de la gaine est en z = −r (z = 0 dans le monde) ; hauteur d'un étage : `Shaft.floor_y(f)` (`Elevator.SPACING` par étage, étage de maintenance `Maintenance.BOSS_SCALE` fois plus haut au-dessus d'un boss).
- Couches physiques : 1 = monde et blocs, 2 = joueur, 4 = pépites (`Fragment.LAYER`), 8 = cibles de la pioche que rien ne
  heurte (`Player.TARGETS` : pépites rouges du boss), 16 = Roombots (`Roombot.LAYER`, hors des `platform_floor_layers` du
  joueur : `RoombotRide` le porte seul, sans élan ajouté par le moteur), 32 = tapis (`Carpet.LAYER` : seules les pépites s'y posent).
- **Salles voisines** : construites par les mêmes constructeurs, `w.rival` rempli. Tout poste qui tourne (process,
  écran, lumières) s'y fige de lui-même (voir `Board`, `Terminal`, `Collector`, `SlotMachine`, `FloorLights`).
- **Réseau (multijoueur)** : le réseau ne fait que montrer les autres ; rien de ce qu'il apporte ne modifie la partie
  locale (argent, sauvegarde, objets), sauf le départ d'une épreuve commune (`EventSync`, `Wire.EVENT` : suivi seulement
  si notre dernière épreuve de salle date d'au moins `events.sync_gap` s, en temps réel). Tout passe par `Net` : expéditeur membre du groupe, ni exclu ni en sourdine, débit
  (`NetGuard`), type attendu de cet expéditeur, forme exacte (`Wire` : taille vérifiée avant toute lecture). Jamais de
  décodage générique de données reçues (`bytes_to_var`, `str_to_var`, JSON), ni RPC ou `MultiplayerSynchronizer` ; aucun
  `call`, `get_node`, `load`, `Expression` piloté par le réseau. Steam : relais seulement (ICE désactivé : aucune IP
  échangée, aucun port). Texte venu d'ailleurs (pseudos, chat) : `SafeText`, filtre de Steam, `Label` sans BBCode, jamais
  comme format de `tr()`/`format()`. Nouveau type de message : `Wire`, `Net.PROTOCOL` augmenté, `tools/net_fuzz.gd`
  complété. App ID dans le réglage de GodotSteam `steam/initialization/app_data/app_id` (480, Spacewar, jusqu'à la
  publication) ; sous Windows, hors de Steam, l'API ne le voit que par `steam_appid.txt` à côté de l'exe.
  Fermeture : `Net._exit_tree` appelle `NetLink.shutdown()` (quitter le groupe, débrancher les signaux de l'extension,
  arrêter Steam) tant que le moteur vit : GodotSteam est détruit après lui et faisait planter le jeu en groupe. Tout
  signal branché sur l'extension passe par la liste `_links` de `SteamLink`.
- Debug uniquement dans `AdminConsole` (touche ² ou F1) et le raccourci F9. La console reste dans les versions
  exportées (mode dev), fermée (², F1 et F9 sans effet) tant que le code n'a pas été tapé au clavier de l'ascenseur
  puis OK (`Elevator.press` → `AdminConsole.unlock`, empreinte SHA-256 `CODE` ; le code tapé est retenu, chiffré, dans `user://dev.sav` : la console reste ouverte d'une session à l'autre, jusqu'à `logout`) ; ses commandes sont affichées en haut, une commande validée la referme (et le menu), flèche du
  haut : la dernière commande. `floor <étage> [phase]` (phases 1, 2, 3) y place le joueur, dans la cabine portes
  ouvertes, sauf le 0 : montée depuis le -1 (`floor 0 1` : la montée au 0 de la phase 1) ; `floor auto <étage> [phase]` : pareil, avec la partie du joueur
  moyen de `balance_sim.py` à cet étage (`DevStates` : argent, améliorations, pioche, stockage ; boss d'en dessous battus ; missions remises à zéro, contrats de l'étage tirés à l'arrivée) ; `skipboss`, `skipevent` : combat ou épreuve en cours gagnés ; `logout` : mode dev quitté (code oublié) ; `tips` : astuces à revoir ; `missions [new]` : missions finies, ou nouveaux contrats ; `news` : notifications remises ; `net` : état du groupe (reste affiché),
  `net host|open|close|invite [nom]|join|leave|ping|say <texte>`.
- Export : `make build` (version à incrémenter, toutes les plateformes dans `build/`), `make deploy` (itch.io par butler),
  `make build-and-deploy`, `make steam-test` (builds de test multijoueur à la racine : `Gruvalt.app`, `Gruvalt.exe` avec
  ses DLL de Steam et `steam_appid.txt`, ignorés par git). Windows x64 sur itch.io : un zip (`Gruvalt-windows-x64.zip` :
  exe, DLL de Steam, `steam_appid.txt`) ; une DLL ne se charge pas depuis l'exe. Windows ARM64 : `Gruvalt-arm64.exe` seul,
  sans GodotSteam (pas de bibliothèque ARM), donc sans multijoueur. Jamais `steam_appid.txt` dans une version publiée sur Steam.
  Version X.Y.Z dans `application/config/version` seulement : les préréglages la reprennent (champs de version vides).
  Windows : `application/modify_resources=true`, sinon l'exe garde l'icône de Godot et n'a pas de version ; icône de
  l'exe : `application/icon` = `logo/gruvalt_icon.ico` (16 à 256 px, tirée de `gruvalt_icon.png`, à régénérer si elle change).
  `include_filter = "data/*"` : un nouveau fichier lu par `FileAccess` hors de `data/` doit y être ajouté.

## Vocabulaire
- **Pépites** : les petits carrés qui sortent des blocs. Classe `Fragment`.
- **Groupe** (`Net`) : jusqu'à 10 joueurs (lobby Steam), chacun dans sa salle et sa partie ; sur invitation par défaut ou
  ouvert aux amis. **Multijoueur automatique** (`NetAuto`, paramètre `auto_multiplayer` de la page Multijoueur, actif par défaut, si le compte
  Steam est connecté) : au lancement, la partie ouverte d'un ami est rejointe, sinon une partie ouverte aux amis est
  hébergée en silence ; seul, on rejoint celle d'un ami de numéro plus petit ; une action du joueur (menu, Steam,
  exclusion) l'arrête pour la session. L'interface multijoueur (liste du grand écran, chat) n'apparaît qu'à deux
  (`Net.social()`). La phase s'affiche en mot (Novice, Vétéran, Légende : `NetPeople.rank`, rien qui trahisse le retour
  au fond) ; listes triées par avancée (`NetPeople.ranking`) ; argent des autres en donnée de membre `m` (3 s au plus) ; places en anneau tirées par l'hôte (`Seating`, donnée du groupe `o`). Une partie à la fois (quitter la
  sienne avant d'en rejoindre une autre). L'hôte qui la quitte (ou quitte le jeu) passe la main : Steam désigne un autre
  membre, le groupe continue (`Net.host_changed`, avis dans le chat) ; il peut aussi céder sa place (`Net.give_host`) ou
  la fermer pour tous (donnée `c`, deux clics). Menu Échap > Multijoueur (`MenuGroup`),
  chat sur la touche `chat` (Entrée) : lignes de 5 s au milieu à gauche (`Chat`), avis d'arrivée et de départ. Chacun
  joue sa propre sauvegarde. Le nom du prisonnier prend le pseudo Steam (« X » sans Steam).
- **Roche des blocs** : elle fonce légèrement avec la rareté de leur minerai, détail discret (`ArtStyle.ROCK_SHADE`, rang dans `balance.json`) ;
  faite de pixels (`ArtStyle.ROCK_PIXELS` par côté : taches, stries et franges, `RockShader`) ; à chaque joint avec un voisin collé, sur chaque face
  visible, l'un déborde sur l'autre, sa texture et son éclat en colonnes de pixels jamais droites, pliées dans les coins rentrants (`RockFringes`,
  via `Blocks.blend` : à rappeler dès que la grille change et quand un bloc se pose ; instance uniforms) ; une frange avance ou recule pixel par
  pixel quand un voisin arrive, casse ou change.
- **Collecteur** : la bouche d'aspiration qui vend les pépites.
- **Roombot** (`Roombots`, onglet du terminal entre la machine à sous et le collecteur, débloqué au -3) : robots ronds qui
  ramassent les pépites au sol et les vident au collecteur (« explosion » : couvercle soufflé, gerbe de pépites qui filent
  ensuite à sa gueule ; les autres attendent en file derrière, dans l'ordre d'arrivée). Antenne verte, rouge clignotante
  une fois plein. Ils ramassent jusqu'au pied des murs, jamais en hauteur (meubles, blocs). Améliorations : nombre (5 au plus, chaque achat
  tombe de l'extracteur et rebondit), capacité, vitesse, intelligence (0 : un amas au hasard ; 1 : la plus proche ; 2 :
  proche et précieuse ; 3 : chacun son secteur, sans viser la pépite d'un autre). Jamais au-delà des croix au sol
  (les pépites dedans restent au joueur) ; rangés entre le terminal et le mur de l'ascenseur quand il n'y a rien à
  ramasser, pendant un événement et à chaque arrivée dans une salle, antenne éteinte ; sur un boss pas encore battu, éteints
  à leur place. On tient debout dessus, bord compris : un seul robot porte le joueur (`RoombotRide`), et passe sous lui
  s'il est sur sa route (le joueur y monte de lui-même). Un bloc qui lui tombe dessus
  l'éjecte (`BlockFall.crush`). Son contenu se perd en changeant d'étage, comme les pépites au sol. Pépite hors
  d'atteinte (il bute seul contre un meuble, ou ne s'en rapproche plus) : abandonnée par toute la flotte tant qu'elle ne
  bouge pas (`Roombots.lost`) ; pris dans la grille, il en saute (`RoombotEscape`). Switch du terminal (`GameState.roombots_off`) :
  arrêtés, ils vont se ranger, antenne éteinte, brosse immobile, et ne ramassent plus rien.
- **Inventaire** : réserve fixe de l'aspirateur plus le sac à dos (onglet « sac à dos » du terminal) ; rempli et vidé
  seulement par l'aspirateur (clic gauche pour expulser ses pépites, de la buse vers le réticule ; clic droit pour
  aspirer, autant de pépites qu'il reste de place). Jauge de LED sur la bande orange de son flanc. Aspirateur faible au départ ; portée
  d'expulsion (`throw_range`, distance avant d'être tombée d'un mètre) : gravité réduite le temps de la couvrir (`Fragment.glide`).
- **Stockage personnel** : rempli par le collecteur de stockage (colonne gauche de la borne du terminal, `Kiosk`) ; les achats du terminal
  qui demandent des pépites y puisent (`"fragments"` d'une amélioration dans `balance.json`, × `"fragment_growth"` par
  niveau ; `cost_fragments` d'une pioche). Tout déblocage en demande. Switch de l'onglet collecteur (`GameState.pull_storage`) : la
  puissance d'aspiration va au collecteur de vente ou à celui de stockage, jamais aux deux ; l'autre n'aspire que devant sa bouche.
- **Actions** : principale (`hit`, clic gauche) pour frapper, expulser, vider le seau, cliquer un écran, enfoncer un bouton (ascenseur
  compris), ramasser la pépite visée (sauf aspirateur en main) ou lancer celles qu'on tient ; secondaire (`alt`, clic droit) pour aspirer ou ramasser au seau ; E pour utiliser et ramasser. Toutes réglables (souris ou clavier).
  Molette : outil suivant ou précédent (paramètre `scroll_tools`, activé par défaut). Les touches `tool_1` à `tool_3`
  visent un emplacement, pas un outil : ordre dans `GameState.tools` (sauvegardé), outils débloqués toujours en tête.
- **Salles voisines** (`Neighbors`) : la même salle de chaque côté, devinée par les vitres sales ; son grand écran
  montre un autre joueur, le même toute la partie (`GameState.rivals`). En groupe : le vrai voisin de l'anneau, sa salle à
  sa vraie taille (réglages de sa phase, `Economy.within`), allumée seulement s'il est à notre numéro d'étage (toute
  phase) : sa silhouette noire (`RemoteAvatar`) devant un contre-jour, son grand écran, sa grille ; sinon éteinte.
- **Tremblement** (`Player.shake`) : le plus fort l'emporte, sans cumul.
- **Pépites** : jamais plus que `fragment_cap` dans le monde (les plus anciennes partent en poussière) ; elles ne
  changent pas d'étage (la cabine avale les siennes au départ, l'étage quitté décharge les autres).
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
- **Terminal** (GRUVALT-OS) : accueil à 6 cases (3 × 2), Améliorations (les onglets d'achat), Prestige et Cosmétiques (à venir : fermées, nom brouillé), Registre (débloqué au -9 : Pépites, Prison), Missions
  (débloquées au -4), Tutoriels (toujours, liste et fiche sur une page) ; écran 16:9. S'en servir (clic ou E) l'allume et cadre la vue
  devant lui (`TerminalView`) : petite pioche pour curseur, action secondaire = retour, molette = liste qui défile ou page suivante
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
- **Missions** (`Missions`, `balance.json` « missions ») : à chaque nouvel étage atteint, `per_floor` (5) contrats (au plus `open_max`)
  et quelques missions globales (`feats` : id → genre `kind`, but `goal`, difficulté `tier` de 1 à 6, étage d'ouverture `from`,
  outil `needs` ; une fois chacune ; leur onglet s'ouvre d'abord s'il n'y a pas de contrat ; celles du prochain étage, brouillées) ;
  progression par `GameState.journal.record(quoi, détail, n)` aux endroits du jeu ; 3 épinglées (★) sur le grand
  écran (`BoardMissions`, compactes en spectate), jamais au HUD. Récompenses : contrat, part `share` du prix du prochain étage
  à la réclamation, en argent ou en pépites du minerai le plus rare croisé ; mission globale, fixe selon sa difficulté
  (`feat_rewards` : un peu d'argent pour les faciles, thorium, or, adamantite, mithril pour les dures). Pépites expulsées par
  la zone de livraison de la borne (`Dispenser.expel`) ; un clic sur la ligne réclame. `balance_sim.py` les compte
  (`contracts_done`, `feats_done` dans `PLAYER`).
- **Ascension** : nom de la phase dans les textes affichés (« Ascension 2 ») ; `phase` dans le code.
- **Plafond de pépites** : `fragment_cap` par niveau de graphismes (500, 1000, 1500 : `Economy.fragment_cap()`) ; le réseau accepte le plus haut.
- **Grand écran** (`Board`) : nom, argent, stockage et inventaire (seulement une fois le seau ou l'aspistolet débloqué) ; alerte plein écran pendant un boss. En groupe
  (`BoardGroup`) : en haut au milieu le pseudo montré et son argent, étage, phase ; en bas à gauche nos stats ; en bas à
  droite les joueurs, cliquables au réticule de plus loin que la main (`Board.REACH`, groupe `far_screens`) : un nom
  montre sa caméra (`SpectateView`) : disposition minimale et partagée seulement alors (sinon l'accueil habituel et la
  liste). Sa cabine (portes, écrans, saisie, gaine qui défile : `Wire.LIFT`) se voit ; brouillage croissant pendant la montée vers le 0, total au 0, pendant la
  chute, pendant tout un boss et pendant ses épreuves (« Épreuve en cours » : le groupe a les siennes au même moment) (décidé chez lui, `NetFeed` : il n'envoie plus rien).
- **Boss** (`BossEvent`, -10, -5, -1 en phase 1 ; réglages dans `bosses`) : salle presque noire (surfaces `boss_wall`, `boss_floor`, `boss_ceiling` : moitié moins d'imperfections que la salle), tapis noir et rouge ; salle éteinte (sauf EXIT) jusqu'à la sortie de l'ascenseur, puis rallumée par à-coups en rouge (`RoomLights.ignite`, couleur `tint`) ; le boss se lance alors (hors tension
  jusqu'à la fin, stockage personnel hors service, bouton du terminal qui s'enfonce sans rien allumer), en temps limité. Un bloc géant (`BossBlock`) tombe de l'extracteur ; ses pépites rouges (`BossNubs`, un coup de
  pioche, zone de frappe ×1,5) à casser face par face : devant (face à l'ascenseur), un côté au choix (le premier touché ;
  l'autre repasse au noir), derrière, l'autre côté ; autant de tours que `rounds` (-5 : 2, -1 : 3 ; pépites revenues, côté
  à rechoisir), bloc de côté `size` (plus grand à chaque boss). Chaque pépite rouge est d'abord noire et rougit en s'allumant.
  Repère au-dessus de la face à frapper (`Hud.cue`, le plus proche des deux côtés au choix). Visage de pépites noires (`BossFace` : yeux, pupilles, sourcils, bouche, en relief) sur la face à attaquer (les deux côtés au
  choix) : en colère la première moitié des faces, surpris ensuite, triste sur la dernière ; variantes à chaque face. Entre deux faces : le bloc remonte dans l'extracteur, événement de
  salle (`Events.for_boss`, parmi les `events` du boss, cumulés : phase 1, -10 mouvements, couleurs, pluie de blocs ; -5 plus remplir
  l'ascenseur et lasers ; -1 plus dino et Écho ; phase 2 (ses premiers étages : toutes celles de la phase 1), -20 plus plaque et
  inondation ; -15 plus cibles et « 1, 2, 3 soleil » ; -10 plus fuite de gaz et Roombot volant ; -5 plus infiltration ; -1 plus
  l'anomalie ; chacun une fois avant qu'un autre ne revienne, ceux qu'ouvre ce boss toujours joués : `Economy.boss_debuts`, sans argent, raté il retire `penalty`
  secondes ; « remplissez l'ascenseur » largue la grille de l'étage du dessous), décompte en pause et caché ; il revient,
  puis le bloc retombe en chassant le joueur (`BlockFall.repel`). Dernière pépite : le bloc explose ; pas d'argent, mais
  l'étage du dessus est débloqué gratuitement (`GameState.unlock_price`). Temps écoulé : le bloc
  remonte, « je ne veux plus vous voir ici » ; l'étage se reverrouille une fois quitté (`GameState.kick`, `kicked`),
  remontée moins chère à chaque échec (`boss_retry`). Battu, le grand écran affiche « BOSS VAINCU ».
  Phase 2 (`single_red`) : une seule pépite rouge allumée à la fois (les deux côtés au choix : une sur chacun) ; pépites
  dorées (`BossNubs`, fluide animé `ArtShaders.GOLD_NUB`, ternes, aux endroits malcommodes) : `gold_time` s de plus au décompte.
- **Événements** (`Events`, dès le -9 : `"event"` d'un étage dans `balance.json`, difficulté de 1 à 3, qui ne monte qu'aux boss : un étage garde celle du boss d'en dessous ; réglages dans
  `events` ; tirés parmi les `events` de l'étage, sinon ceux du boss d'en dessous (`Economy.event_kinds`), sinon `event_kinds`
  de la phase : ses premiers étages ; selon leur poids, `events.<kind>.weight` : 3, 2 ou 1, `Economy.event_weight`, aussi en groupe et au
  boss ; `balance_sim.py` en fait la moyenne pondérée ; `Economy.drawn_events` : celles des listes) : juste avant un largage, une chance selon le temps passé sans événement (`chances`), jamais deux fois le même
  d'affilée ; le largage attend leur fin (`Blocks.resume`). Salle éteinte (`RoomLights`), gyrophares de l'extracteur qui
  tournent (`Extractor.alarm`), ascenseur hors tension, collecteurs de vente et de stockage coupés (`Collector.set_powered`), alarme ; « ÉVÉNEMENT » et le nom de l'épreuve, puis l'épreuve sur sa musique (`Music.event`) et
  le plafond à 10 % (`RoomEvent.dim`, 0 pour les couleurs), sur le grand écran, ses
  LED à la couleur de son fond (`RoomEvent.screen`). Gagné : `reward_share` du prix du prochain étage à débloquer, en
  compte rond (`Economy.round_down`) ; perdu : il reste `lose_keep` de l'argent ; animés sur l'accueil. Jingle de fin, puis 5 s de silence avant la musique
  habituelle (`Music.hush`).
  Chaque épreuve part d'une salle nette : grille effondrée bloc après bloc en moins de 0,5 s avant même l'alerte
  (`RoomEvent` phase `PREP`, `Blocks.crumble`, `BlockDamage.crumble` : l'animation de casse, sans pépites), les pépites
  du sol en poussière en même temps (même celles qui volent), et encore au début de l'épreuve (`RoomEvent.sweep`), le
  joueur garde les siennes ; à la fin, les blocs restants (dalle de l'épreuve, blocs de « 1, 2, 3 soleil ») s'effondrent de même.
  Épreuves : répéter des suites de mouvements (`MovesEvent`, `Player.moved` ; 3, 5 ou 10 suites ; icônes `Icon` "jump", "crouch", légendées ; jamais accroupi : carte de l'accroupi, non passable), se placer sur sa couleur au sol (`ColorsEvent`, carrés de
  2 × 2 dalles ; 3, 4 ou 5 manches enchaînées, musique reprise au début si elle finirait pendant une manche : `Music.replay`), remplir l'ascenseur (`FillEvent` : pépites du joueur vidées, `RoomEvent.wipe`, dalle d'au plus `blocks` blocs, gagné dès 90 % déposés, joueur chassé avant que la vitre ne se ferme, rien aspiré au travers : `Elevator.glass_shut` ; plafond orange à moitié, porte vitrée seule, `CabinPurge`),
  plaque de pression (`PressureEvent` : salle noire, touches de déplacement mélangées au hasard `Player.inverted`, plaque dorée sous un faisceau
  `ArtShaders.BEAM`, loin du joueur ; temps `react` + distance / `pace`), toucher les cibles (`TargetsEvent` : pépites vidées et
  dalle larguée comme pour remplir ; `WallTarget` sur les trois murs sans grand écran, rétroéclairées en rouge, vertes une fois
  touchées par une pépite de l'aspistolet, `VacuumGun.expelled`), jeu du dino (`DinoEvent` : course `DinoRun` dessinée en noir
  et blanc sur le grand écran par `BoardDino` ; sauter et s'accroupir la pilotent ; tenir `time` s, vitesse de `speed` à `top`), pluie de blocs (`RainEvent` : dans un noir, le
  grand extracteur disparaît et de petits extracteurs jointifs couvrent tout le plafond, `RainCeiling` ; à chaque vague,
  une part `drop` des cases (la difficulté ; temps fixe) annonce sa chute, toujours celle du joueur : zone rayée
  `ArtShaders.HAZARD` pile sous son caisson, cône rouge `ArtShaders.CONE`, un vrai bloc (minerai de l'étage,
  `Blocks.model` agrandi, repeint d'une chute à l'autre : `Blocks.paint`) tombe pendant l'annonce et touche le sol à sa
  fin exacte ; annonces et chutes de plus en plus courtes au fil de l'épreuve, `warn_start` → `warn_end` ; le bloc se pose au sol ou sur le meuble
  dessous, aucun refuge ; touché : projeté sur le côté et en l'air, `PlayerMovement.knock`, perdu), « 1, 2, 3 soleil »
  (`FreezeEvent` : joueur poussé devant la porte palière, jamais téléporté : un élan fort qui s'éteint au bout,
  `PlayerMovement.push` ; dans un noir, blocs de la grille fixes, un de haut, `Blocks.model`, tombés du plafond l'un
  après l'autre, entre le départ et une ligne d'arrivée, seules croix du sol
  (plus grandes, qui clignotent, bien plus lumineuses, lampes au ras du sol), chemin garanti ; ni saut ni
  glissade, `Player.grounded`, marche ralentie, `slow`, `Player.pace` ; le boss en 3D, `BossView`, compte de dos à un
  rythme au hasard, puis se retourne, visage fâché, caméras qui fixent le joueur, `SecurityCams.stare` ; un pas après
  `grace` : une vie de moins, ramené au départ par son propre chemin à l'envers, `lives` ; feintes au niveau 3), trouver l'anomalie (`AnomalyEvent` :
  salle éclairée, `look` s pour l'observer, puis un noir où le décor change, `Anomalies` ; viser et cliquer de toute
  distance, `Player.pointer` ; `count` anomalies dont `hard` difficiles, parmi 30 (14 faciles, 16 difficiles) ; un clic à côté retire `miss` s ; perdu : les
  manquées en rouge, leur descriptif dans la console seulement, `AdminConsole.note` ; décor remis dans le noir de la
  fin, `RoomEvent.undo_at_end`). Noirs de bascule (`RoomEvent.blackout`) : plafond au plus bas (`GLOOM`, on devine
  les murs), grand écran, terminal et gyrophares éteints, panneau EXIT allumé.
  **En groupe** (à deux ou plus, `EventSync`) : épreuves communes. Chaque membre qui peut en avoir une publie l'instant
  où son `Events.idle` est parti de zéro (donnée de membre `e`, horloge du groupe : serveurs Steam ; vide sinon :
  tutoriel, étage sans événement, boss, le 0). N'importe lequel d'entre eux la déclenche, à ses largages, d'après
  l'attente la plus longue (`NetPeople.event_pool` : un absent ne prive personne), chance divisée par leur nombre (même
  fréquence qu'en solo) ; il mélange toutes les épreuves du jeu (sa dernière à la fin) et envoie l'ordre : chacun prend
  la première que son étage peut tirer, à sa propre difficulté. Reçu : suivi si notre dernière épreuve de salle
  date d'au moins `events.sync_gap` s en temps réel (`Events.since_last`, celles d'un boss n'y comptent pas) ; attente
  remise à zéro (en trajet, l'étage d'arrivée compte : déjà construit) ; sur un étage de boss ou plus bas que les
  épreuves dans une phase où on les a atteintes, gardé pour plus tard. Elle commence dès que le joueur est hors de
  l'ascenseur sur un étage qui en tire, sans limite de temps ; oubliée au 0 ou si la partie change (`MineFloor.restart`).
  Reçu, l'ordre ne dépend plus de personne : déconnexions et départs ne changent rien à l'épreuve prévue ou en cours.
  Toute épreuve qui commence rend sa vue au joueur qui était devant le terminal (`TerminalView.leave`).
  Console : `event [type] [niveau] [morceau]` (morceau d'Écho : son numéro, `PianoScore.numbered`, ceux de tous les
  niveaux d'abord ; refusé s'il manque à ce niveau), `event group` (épreuve commune lancée par nous, envoyée au groupe).
- **Épreuves ajoutées** (`scripts/world/events/`, débuts aux boss, voir **Boss** : phase 1, -5 lasers, -1 Écho ;
  phase 2, -20 inondation, -10 fuite de gaz et Roombot volant, -5 infiltration ; chacune reprend la musique d'une autre, `Music.ALIASES`). Toute épreuve (anciennes
  comprises) : « ÉVÉNEMENT » et son nom en grand au grand écran, puis, tant qu'elle n'a jamais été réussie (carnet,
  `won:<type>`), ses règles (`RoomEvent.RULES`, `EVENT_RULES_*`, titre réduit pour que le texte tienne). **Écho** (un piano
  géant, à hauteur de mains, tombe de l'extracteur ; il joue lentement une phrase connue, du domaine public, par salves
  deux par deux : A, B, AB, puis C, D, CD, ABCD (`PianoScore.stages` ; de 2 à 4 salves selon le morceau et le niveau,
  `levels`), touches de la démo cernées d'un contour lumineux, repère doré sur sa première note le temps qu'elle sonne (`Hud.cue`), graves à gauche
  du joueur ; en groupe, le même morceau pour tous, `EventSync.shared` ; raté sans avoir jamais été réussi, rejoué à la suivante, même en groupe
  (`Journal.replay`, réussis : `won:echo:<id>`) ;
  le joueur rejoue chaque étape en visant les touches de n'importe où, `Player.pointer` ; erreurs permises en tout
  `errors` et par étape `step_errors` ; réussie, sa version électro (de 20 à 40 s, dans le rythme de l'œuvre : la phrase une fois, puis sa suite dans
  l'œuvre, une pause au piano, un dernier accord doux) part sur la dernière note, `Music.epic`, `EPIC_DB` au-dessus de l'ambiance, sans le jingle, `quiet_win`, et
  couvre la face suivante d'un boss, jusqu'à la prochaine épreuve, qui l'efface en fondu, `Music.stop_epic` ; ratée, la
  marche funèbre jouée faux ; pas de musique de fond, le piano seul, `Music.silent`), **lasers** (faisceaux bas à sauter,
  hauts à passer accroupi ou en glissade, rideaux percés d'une brèche ; les premiers de face, le premier de dos annoncé ;
  vies ; touché par un haut, la carte « s'accroupir », `CrouchHelp`), **Roombot volant** (un Roombot à hélices porte le
  joueur, au-dessus du sol, qui vole, `Player.drive` : regard, sa pente comprise, saut pour monter, accroupi pour descendre ; cerceaux d'un parcours tracé
  (boucle autour du milieu, en vagues), tournés dans le sens de la route, bord solide, allumés un à un ; au-dessus du cerceau sans descendre, `CrouchHelp` ; temps tiré de la longueur du parcours ; redescendu, le robot
  rentre dans l'extracteur), **fuite de gaz** (dans un noir, des vannes qui sifflent et amassent leur nappe ; brume
  `ArtStyle.haze`, sans volumétrie, fondue peu à peu depuis la brume de la DA ; on visse chaque vanne en la tenant et en
  décrivant des cercles du regard autour du volant, dans son sens, sans lâcher (flèches courbes au survol, effacées quand
  on tourne bien, clignotantes à l'envers), l'autre sens la dévisse ; jauge selon les vannes ouvertes ; niveau 3 : une
  vanne se rouvre ; à la fin, le collecteur se rallume et aspire la brume ; vannes retirées dans le noir de la fin), **infiltration** (dans un noir, joueur poussé au départ, blocs à pépites
  d'or lumineux tombés du plafond ; quatre caméras pendues près des projecteurs balaient lentement le sol, chacune selon son
  schéma, `SweepCam.Pattern`, cône oblique et tache rouges, la base du cône à plat sur la tache ; repéré au-delà de `grace` : une vie de moins ; chemin vérifié par
  `StealthPlan` ; caméras retirées dans le noir de la fin), **inondation** (plafond de « Pluie de blocs » en mode `keep` :
  dalles de 2 × 2 blocs au centre des cases, en piles séparées d'un mètre ; `FloodZones` : la pile du joueur ne monte pas
  d'elle-même, une voisine plus haute l'attend, parfois une dalle vise sa pile et le projette, `attack` ; l'eau monte
  jusqu'à `peak` (juste sous le haut des piles), tient, puis se vide ; zones annoncées posées sur la pile visée, au-dessus
  de l'eau ; eau opaque dès quelques dizaines de centimètres, écume seulement autour de ce qui la traverse ; dans l'eau,
  `UnderWater` : marche ralentie, vue troublée la tête sous l'eau, jauge en bas de l'écran ; les pieds dans l'eau au-delà
  de `grace` : perdu). À la sortie de l'arbre (étage
  reconstruit), `RoomEvent.exiting` : `stop()` sans animation de fin.
  Ajouter une épreuve change `Events.KINDS` (rangs du réseau : toujours à la fin) : `Net.PROTOCOL` augmenté.
- **Étages** : phase 1 du -13 au -1 (`last_floor`) ; thorium dès le -2. Durées visées (au plus, joueur moyen) : -13 5 min,
  -12 7 min, -11 10 min, puis 15 min ; phase 2 : 20 min par étage. Tout changement d'équilibrage se vérifie avec
  `python3 tools/balance_sim.py --buys` ; `--solve --write` réécrit les prix d'ascenseur. Le boss du -1 débloque le 0.
- **Phases** (`GameState.phase`, trois prévues, la 3 pas encore faite) : chacune remonte sa propre mine jusqu'au 0 ;
  l'argent, les améliorations et les pépites restent, boss et étages repartent de zéro (`GameState.start_phase`).
  Phase 2 : du -23 au -1, grille 5 × 5 puis volume croissant (`top`, `high`), boss au -20, -15, -10, -5 et -1 ; or
  dès le -19, adamantite dès le -9, mithril lâché par le boss du -1 (`loot`) ; paliers d'améliorations (`tiers`) et
  extracteur (onglet du terminal, `caps` : au maximum dès le -4) ; à l'arrivée, « Déjà de retour ? » (`Comeback`).
  TODO phase 3 (`Elevator.press`) : le boss du -1 de la phase 2 donnera le kit de réparation de l'ascenseur.
- **Le 0** (`Surface`, `Economy.is_surface`) : pas un étage de mine, rien n'y est sauvegardé. La cabine sort dans un abri au
  fond d'un cratère ; ses vitres montrent un cratère vert (monde à part dans un SubViewport, même cadrage que le joueur,
  `SurfaceShaders.PORTAL`), alors que le vrai paysage, vu par l'entrebâillement, est mort (terre grise, pierres, arbres
  brûlés, cendres, brume au sol et sur les crêtes : `SurfaceShaders.MIST` ; calque `Surface.OUTSIDE`, seul éclairé par le
  soleil). Cratère rectangulaire aux coins arrondis, trop large pour qu'on en voie les côtés ; trois arbres près de
  l'abri, les autres épars (on sortira dehors en phase 2). La porte force (14 %, trois à cinq fois), alarme et lumière
  rouge, puis chute très rapide au fond de la phase suivante (`ElevatorCrash` : le joueur flotte jusque sous le
  plafond, jamais au travers, plaqué au sol au choc, puis sonné ; par la vitre, les étages traversés en simple décor,
  portes palières et murs noirs des compartiments). Le terrain est troué à l'aplomb de la gaine.
- **Extracteur** (amélioration, phase 2) : recharge seul chaque case vidée (délai `extractor`), sans attendre la grille entière.
- **Étage découvert** (`Arrival`, `Arrival.pending` : pas encore atteint, ou atteint sans que la porte se soit refermée
  derrière le joueur) : comme au tutoriel, salle éteinte (sauf EXIT), sans bloc, grand écran, collecteurs et terminal
  coupés ; à la sortie de la cabine, lumières relancées par à-coups (`RoomLights.ignite`), puis les blocs tombent. Un boss
  fait de même en rouge : seule la couleur des lumières le trahit.
- **Objectif** : prix de l'étage suivant, sur l'écran de la cabine ; sur un nouvel étage, caché tant que la porte ne s'est
  pas refermée derrière le joueur (`GameState.objective_seen`), et sur un boss tant qu'il n'est pas battu.
- **Nouvelle partie** (`Tutorial`, `GameState.intro`) : le joueur part de la cabine éclairée, portes closes, boutons
  sans effet (`Elevator.locked`) ; il apprend à bouger, les portes s'ouvrent sur une salle éteinte (sauf EXIT), sans bloc ;
  il y entre : les lumières se relancent par à-coups (`RoomLights.ignite`), « Bienvenue Prisonnier n°X » (`GameState.prisoner`) au grand écran, le premier bloc tombe
  (les `tutorial_stone` premiers blocs sont de pierre : `GameState.stone_blocks`). Puis objectifs un à un (`Tutorial.STEPS`,
  contenu dans `TutorialSteps`, étape sauvegardée dans `GameState.tutorial` ; avant l'entrée dans la salle, tout recommence ;
  seuils : prix exact des gants, `TutorialSteps.UNLOCK`), **au panneau d'information du HUD** (`InfoPanel`, carte : image,
  titre, description ; images figées : `InfoShot` rend quelques images à l'ouverture), le repère (`InfoMarker`) pointant la
  cible ; minutée, la ligne verte du bas se vide puis la carte s'efface ; complétée ou passée, la ligne se remplit. Musique et événements reviennent avec le mot de la fin (15 s, passable). Les faits suivis passent par
  `GameState.happened` (`break`, `sell`, `store`). Astuces hors tutoriel (`InfoTips`, une fois par joueur : `Settings` `tips`) :
  premier groupe, premier boss vaincu, premier boss perdu, arrivée en phase 2, s'accroupir (2 min de jeu après le tutoriel).
- **Panneau EXIT** : vert et blanc, au-dessus des portes palières, côté salle (`RoomBuilder`) ; une faible lampe verte
  éclaire le mur et le sol autour (notre salle seulement), restée allumée pendant les événements (éclairage de secours).
- **Machine à sous** (`SlotMachine`) : activée au terminal, lancée seulement au levier ; quelques coups par période, puis surchauffe.
- **Balisage** (`FloorLights`) : croix au sol autour de la grille.
- **Tapis** (`Carpet`) : de la porte palière aux croix, au premier étage de chaque phase (`floor_min`) et aux boss : rouge à celui de
  la phase en cours, bleu à ceux des phases passées (phase 2 : -23 rouge, -13 bleu), noir et rouge aux étages de boss. À peine surélevé, sans collision
  pour le joueur ni les Roombots ; les pépites s'y posent. Galon doré, losanges, franges (graphismes hauts).

## Git
Ne jamais commiter sans l'accord explicite de l'utilisateur.
