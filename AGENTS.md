# AGENTS.md — Gruvalt

Jeu 3D incrémental en vue FPS, Godot 4.7.2 / GDScript, par Zide Studio. Concept : `docs/GDD.md`. Contrôles : `README.md`.
Les règles d'un domaine sont dans le `CLAUDE.md` de son dossier (chargé avec ses fichiers) : le tenir à jour quand une
règle de jeu change ; un nouveau dossier de domaine a le sien, court.

## Économie de tokens (prioritaire)
- Pas de sous-agents ni de recherche web, sauf si une erreur l'exige. L'API Godot 4 est connue.
- Trouver une classe : `grep -rn "^class_name X" scripts`. Rôle des fichiers d'un dossier : `grep -m1 -H '^##' <dossier>/*.gd`
  (chaque fichier commence par son en-tête `##`).
- Lire seulement ce qu'il faut : `grep -n`, puis `Read` avec `offset`/`limit`. Ne pas relire un fichier qu'on vient d'écrire.
- Modifier par remplacements ciblés (`Edit`, ou un script Python avec `assert` sur chaque motif). Ne réécrire un fichier
  entier que s'il change en majorité.
- Réponses courtes, sans récapitulatif de fichiers.
- Le joueur teste lui-même et fait ses retours : pas de Movie Maker, pas de bot de playthrough, pas de captures d'écran.

## Vérification (toujours, après chaque changement)
```bash
G=/Applications/Godot.app/Contents/MacOS/Godot
$G --headless --path . --import 2>&1 | grep -iE "error|failed"
$G --headless --path . --quit-after 300 2>&1 | grep -iE "error|failed|at:"
```
Aucune sortie = OK. Pas de tests unitaires pour l'instant. Rendu touché (shaders, matériaux) : aussi sans `--headless`
(les shaders n'y compilent pas) : `$G --path . --quit-after 120 2>&1 | grep -iE "error|failed|at:"`. Réseau touché
(`scripts/net/`, `SafeText`, `Seating`) : `$G --headless --path . --script tools/net_fuzz.gd --quit-after 5 2>&1 | grep -iE "error|failed|échec"`.

## Dossiers
- `scripts/autoload/` : `Economy`, `GameState`, `Telemetry`, `Settings`, `Cosmetics`, `DiscordPresence`, `Net` (chemins dans `project.godot`).
- `scripts/core/` : données pures, sans nœuds. `scripts/net/` : multijoueur. `scripts/telemetry/` : logs d'analyse des testeurs. `scripts/cosmetics/` : saisons, palettes des skins.
- `scripts/world/` : `mine_floor.gd` (`MineFloor`, racine du jeu, chemin dans `scenes/main.tscn`) ; un sous-dossier par
  domaine : `render/`, `room/`, `blocks/`, `elevator/`, `control/` (salles de monitoring de la phase 3), `surface/`, `ending/` (fin de la démo et de la bêta), `boss/`, `trials/` (+ un par épreuve), `board/`,
  `terminal/`, `kiosk/`, `roombots/`, `slots/`, `bonus/`, `props/`, `audio/`, `neighbors/`, `holograms/`, `tutorial/`, `items/`, `skins/`.
- `scripts/player/` (+ `tools/` : pioche, seau, aspistolet, gants ; `emotes/`). `scripts/ui/` : `hud/` (+ `ar/` : lunettes RA), `info/`, `menu/`, `console/`,
  `icons/`, `trial_art/`.
- `data/` (JSON : équilibrage, langues, partitions, cosmétiques), `sounds/`, `fonts/` (les trois seules polices, licences
  OFL), `logo/`, `tools/` (simulation d'équilibrage, lecture des logs de testeurs, synthèse des sons, fuzz réseau).
- `addons/godotsteam/` : GodotSteam 4.24 (GDExtension) ; son greffon « Updater » reste désactivé (il téléchargerait des binaires seul).

## Glossaire (mot du jeu → code)
Pépite `Fragment` · bloc `Blocks` · collecteur (bouche d'aspiration qui vend) `Collector` · stockage personnel
`StorageCollector` · borne `Kiosk` · livraison `Dispenser` · aspistolet (aspirateur) `VacuumGun` · seau `Bucket` · pioche
`Pickaxe` · gants `Gloves` · outil posé au sol `ToolItem`, `Items` · grand écran `Board` · terminal (GRUVALT-OS) `Terminal` · ascenseur, cabine `Elevator` ·
extracteur `Extractor` · épreuve (jamais « événement » dans les textes) `Trials`, `RoomTrial` · boss `BossTrial` · le 0 `Surface` · Ascension (textes
affichés) = `phase` (code) · groupe (multijoueur) `Net` · salles voisines `Neighbors` · hologrammes des autres joueurs `Holograms`, `Hologram` · Roombot `Roombots` · emotes, leur roue `Emotes`, `EmoteWheel` · missions
`Missions`, d'étage `FloorMissions`, globales `Feats` · bonus de la salle, bloc bonus `Bonuses`, `BonusBlock` · lunettes RA (HUD) `ArOverlay` · registre `TerminalRegistry` · cosmétiques `Cosmetics` · tutoriel `Tutorial` · Archives (tutoriels et fiches du terminal) `TerminalArchives` · édition (démo, bêta fermée = `beta`), fonctions fermées `Edition`, `Edition.LOCKS` · logs d'analyse `Telemetry` · étage de maintenance `Maintenance`, salle de monitoring (phase 3) `ControlRoom`.

## Règles de code
- **Scènes construites en code** : `scenes/main.tscn` ne contient que la racine. Ni `.tscn` ni `.tres` de plus, ni asset
  externe (sauf `fonts/`, `logo/`, `sounds/`, `addons/godotsteam/`).
- Sons : `w.sfx.at(id, pos)`, `w.sfx.ui(id)`, `w.sfx.wide(id, pos)` (entendu de toute la salle), `w.sfx.loop(id, pos)` / `stop_loop`, jamais un lecteur créé à la main.
  Matériaux : `w.material(c)` (aplat toon), `w.surface(kind, c)` (shader, `ArtStyle.SURFACES`) ; décor par niveau de
  graphismes : `w.look.detail(node, niveau)` (règles : `scripts/world/render/CLAUDE.md`). Icônes via `Icon`.
- **Formes franches, en pixels** (DA pixel-art carrée) : tout pavé visible par `Shapes.box(size)` ou `MineFloor.box()`,
  arêtes vives ; pas de sphère ni de cylindre lisse pour le mobilier (pavés, ou peu de facettes) ; blocs, pépites,
  poussière : `MineFloor.cube()`. Seuls les détails des textures sont en pixels (`w.surface`), pas les aplats.
  Collisions en `BoxShape3D`.
- **Mobilier volontairement imparfait** : légères rotations (de 0,02 à 0,1 rad) et décalages, rien d'aligné ni de collé
  au mur ; regroupé sous un `Node3D` parent pour tourner l'ensemble.
- **~300 lignes par fichier au plus** : au-delà, découper par responsabilité dans le même dossier. Tout nouveau code dans
  le sous-dossier de son domaine. Déplacer un `.gd` : avec son `.uid` (les `class_name` ne dépendent pas du chemin).
- **Un objet interactif expose sa propre interface**, `Player` reste générique : action principale et E s'y valent
  (`PlayerUse`, seule la touche première s'affiche) ; `interact()` pour un poste ; `click()` + `hovering()` pour un
  écran, ou vue écran (`ScreenUI.focus`, `key_handler`, `wheel_handler`) ; `grab()` + `release()` pour ce qui se tient,
  jusqu'au relâchement de sa touche (l'objet lit lui-même la vue du joueur) ; `hint() -> String`, `usable() -> bool`
  (facultatif : faux, l'aide sans touche) ; ou métadonnées d'un corps statique : `press`, `on_press` (Callable), `hint`,
  `out` (normale de l'effet poussoir), `on_hit` (Callable qui reçoit le point touché), `locked` (Callable : raison
  affichée sans touche, "" s'il ne l'est pas ; verrouillé, il ne s'enfonce pas).
- **Équilibrage** : jamais de chiffre de jeu en dur, tout dans `data/balance.json` (`data/CLAUDE.md`).
- **Sauvegarde** : un champ qui change de forme ou de sens → `SaveMigrations.CURRENT` + 1 et une étape de migration.
- **Textes** : toujours `tr("CLE")` (MAJUSCULES_SNAKE_CASE), clé dans `data/lang/en.json` et traduite dans les autres
  langues. Montants : `UiKit.money()` + `{bill}`, jamais « $ ». Polices, tailles, écrans 3D : `scripts/ui/CLAUDE.md`.
- Contrôle qui remplit son parent : `set_anchors_and_offsets_preset()`, jamais `set_anchors_preset()`.
- Commentaires et docstrings (`##`) en français, concis : le pourquoi, pas le quoi. Identifiants en anglais.
- Coordonnées : un étage est un `Node3D` (`MineFloor.level`) centré sur la salle ; mur de la gaine en z = −r (z = 0 dans
  le monde) ; hauteur d'un étage : `Shaft.floor_y(f)`.
- Couches physiques : 1 monde et blocs, 2 joueur, 4 pépites (`Fragment.LAYER`), 8 cibles de pioche que rien ne heurte
  (`Player.TARGETS`), 16 Roombots (`Roombot.LAYER`, hors des `platform_floor_layers` du joueur : `RoombotRide` le porte),
  32 tapis (`Carpet.LAYER` : seules les pépites s'y posent), 64 outils posés (`ToolItem.LAYER`).
- **Salles voisines** : mêmes constructeurs, `w.rival` rempli ; tout ce qui tourne (process, écran, lumières) s'y fige de lui-même.
- **Réseau** : il ne fait que montrer les autres, rien de ce qu'il apporte ne modifie la partie locale (sauf le départ
  d'une épreuve commune et le moment où changent les cours du marché, dont chacun garde ses valeurs ; les statistiques multijoueur du Registre, affichage
  seul, entrent dans la sauvegarde) ; tout ce qui arrive passe par `Net`, jamais de décodage générique ni d'appel piloté par le
  réseau (`scripts/net/CLAUDE.md`).
- **Logs d'analyse** : un nouveau fait de jeu utile à l'équilibrage se note (`Journal.record`, ou `Telemetry.note` ; `scripts/telemetry/CLAUDE.md`), jamais rien qui dise qui joue.
- Debug seulement dans `AdminConsole` et F9 (`scripts/ui/console/CLAUDE.md`). Export : `make build`, `make deploy`
  (en-tête du `Makefile`).

## Git
Ne jamais commiter sans l'accord explicite de l'utilisateur.
