# Gruvalt

Jeu 3D incrémental en vue FPS (sous Godot 4.7.2)

Concept complet : [docs/GDD.md](docs/GDD.md)
Équilibrage : [data/balance.json](data/balance.json)

## Lancer

Ouvrir le projet dans Godot, puis F5

## Contrôles

- ZQSD (AZERTY) / WASD (QWERTY) : se déplacer · Espace : sauter · C : s'accroupir · Souris : regarder
- Glissade : C en courant ; sauter pendant la glissade donne un grand élan, orientable en l'air
- 1 : équiper / ranger la pioche · 2 : le seau · 3 : l'aspistolet (l'aspirateur, « Vacugun » en anglais) · molette : passer de l'un à l'autre (désactivable dans Paramètres → Général)
- Pioche : clic (ou clic maintenu, même cadence) pour frapper
- Seau (dès le -12) : clic droit ou E maintenus pour ramasser la pépite visée et ses voisines (15 pépites, plus avec ses améliorations) ; clic (ou E sans pépite visée) pour le renverser : les pépites en tombent une à une, devant le Collecteur ou le stockage
- Pistorateur : clic droit maintenu pour aspirer dans l'inventaire (réserve fixe, plus le sac à dos une fois débloqué), clic gauche maintenu pour expulser des pépites au hasard : vers le Collecteur pour les vendre, vers le collecteur de stockage (la poubelle à côté du terminal) pour les stocker. Seul moyen de vider l'inventaire
- Stockage personnel : affiché sur le grand écran à gauche de l'inventaire ; les pioches se forgent avec ses pépites
- E : prendre en main la pépite visée avec les gants (E maintenu : on continue, jusqu'à la prise des gants, de 1 à 10 ; la détection, au terminal, accepte une pépite proche du réticule) ; clic pour les lancer, E dans le vide pour les lâcher ; sur le Terminal, viser un bouton de l'écran avec le réticule puis clic ou E : gants, pioche, puis seau (dès le -12), aspistolet (dès le -11), inventaire (sac à dos, dès le -9), machine à sous (dès le -6), collecteur (dès le -3) ; flèches quand les onglets débordent
- Micro-ondes (à gauche de l'ascenseur) : E pour ouvrir / fermer la porte ; bouton orange « commander » (sans effet pour l'instant)
- Arrivée d'eau (à côté du micro-ondes) : E pour boire (sans effet pour l'instant)
- Machine à sous (à droite de l'ascenseur, à activer au terminal) : clic maintenu sur le levier en baissant la vue, seule façon de la lancer ; 5 coups toutes les 3 minutes, puis surchauffe (tout s'éteint)
- Toilettes : E pour relever / rabattre la lunette
- Nouvelle partie (ou premier lancement) : mains vides (1 pour prendre la pioche), HUD caché jusqu'à « Amusez-vous bien » (H pour le rafficher plus tôt) ; la cabine monte fermée depuis le -14 (affiché -13), le grand écran souhaite la bienvenue au prisonnier (numéro tiré de 1 à 3 333), puis, une fois sorti, montre en vue en jeu le bloc, les pépites, le collecteur, le terminal et l'ascenseur ; on peut jouer pendant ce temps. F9 pour la rejouer (remise à zéro)
- Ascenseur : action principale (clic gauche par défaut, réglable) sur le bouton orange à droite de la porte pour l'ouvrir ; dans la cabine, taper l'étage sur le pavé (clic sur chaque touche, ex. `-` `1` `2` `OK` ; le bouton rouge est l'appel d'urgence) : tout étage déjà atteint (gratuit, montée ou descente) ou le suivant (payant). Au -6, l'objectif du -5 s'affiche, mais la démo s'arrête là. On peut bouger pendant le trajet. Les portes se referment 5 s après ta sortie ; sur un nouvel étage, le prix du suivant ne s'affiche dans la cabine qu'une fois la porte refermée derrière toi.
- Étages : grille 3×3 dès le -11 ; au -9, -8, -7 et -6, des blocs par-dessus (1, 3 en ligne, 5 en croix, 9) qui retombent quand on casse celui du dessous. Avant chaque largage, on est chassé de la grille ; les pépites sous un bloc qui tombe sont écrasées
- Boss (-10) : il se lance en sortant de l'ascenseur (éteint pendant l'alerte) ; pas encore de combat : après le décompte, il est battu et donne de quoi payer le -9 (son prix s'affiche une fois le boss battu). Tout dépenser oblige à retourner au -11
- H : cacher / afficher le HUD (réglable, aussi dans Paramètres → Interface)
- F11 : plein écran / fenêtré (réglable, aussi dans Paramètres → Vidéo) ; fenêtré, l'image remplit toute la fenêtre
- Échap : menu (le jeu continue derrière ; au lancement, il attend en pause qu'on quitte le menu) : Jouer, Sauvegardes, Paramètres, Quitter (sauvegarde d'abord)
- Sauvegardes (menu) : 9 emplacements solo, 3 par page (chevrons dès qu'une page est pleine), avec vignette de l'étage, argent et étage ; jouer, renommer (au clavier, Entrée pour valider), supprimer (deux clics). Sauvegarde automatique toutes les 5 min (réglable de 2 à 20 min)
- Paramètres : langue, souris, champ de vision, sauvegarde automatique, interface (réticule, aides, secousses, HUD), vidéo et graphismes moyens / hauts / épiques, son (curseur de volume), touches (dont les actions principale et secondaire, clic gauche et clic droit par défaut ; clavier ou souris, en rouge si deux actions partagent la même ; la liste défile à la molette). Anglais par défaut, français dans Général. Enregistrés dans `user://settings.json`, ils survivent au reset.

## Mode dev (aussi dans les versions exportées ; sur Mac : fn + touche F)

- ² / ` (touche sous Échap) ou F1 : console admin (`money [n]`, `floor <n>`, `pick <palier>`, `boss`(rejoue le boss de l'étage),`reset`(partie),`resetall`(partie + paramètres),`help`)
- F9 : réinitialise la sauvegarde en cours (`user://save_N.json`), sans confirmation

## Exporter et publier sur itch.io (https://zidestudio.itch.io/gruvalt)

1. Une seule fois : dans Godot, Éditeur → Gérer les modèles d'export → Télécharger et installer (4.7.2).
2. Monter la version X.Y.Z dans `project.godot` (`config/version`, seule source : l'onglet À propos et les exécutables la reprennent), puis exporter : Projet → Exporter, préréglages « Windows » et « macOS » déjà prêts (`export_presets.cfg`), en décochant « Exporter avec le débogage ». Ou en ligne de commande, depuis le dossier du projet :
   ```bash
   G=/Applications/Godot.app/Contents/MacOS/Godot
   mkdir -p build/windows build/macos
   $G --headless --path . --export-release "Windows" build/windows/Gruvalt.exe
   $G --headless --path . --export-release "macOS" build/macos/Gruvalt.zip
   ```
   Windows : un seul `Gruvalt.exe` (données intégrées). macOS : `Gruvalt.zip` contenant `Gruvalt.app`. Le dossier `build/` n'est pas versionné.
3. Envoyer avec butler, l'outil d'itch.io (https://itchio.itch.io/butler) : `butler login` une fois, puis à chaque version :
   ```bash
   V=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)  # même version que le jeu, affichée par itch.io
   butler push build/windows zidestudio/gruvalt:windows --userversion "$V"
   butler push build/macos/Gruvalt.zip zidestudio/gruvalt:osx --userversion "$V"
   ```
   Les canaux `windows` et `osx` donnent la plateforme ; seules les différences sont envoyées aux versions suivantes.
4. Sur la page itch.io (Edit game) : « Downloadable », pas de paiement, visibilité « Restricted ». Pour un ami : onglet Distribute → Download keys → créer une clé et lui envoyer son lien.

## Organisation du code

- `scripts/autoload/` : `economy.gd` (équilibrage), `game_state.gd` (partie, sauvegarde), `settings.gd` (paramètres, langue)
- `scripts/core/` : données pures (`block_field.gd`, `slot_odds.gd` : tirage et gains de la machine à sous, `rivals.gd` : joueurs voisins)
- `scripts/world/` : `mine_floor.gd` (racine, étages), `room_builder.gd` (géométrie, mobilier), `look.gd` (niveau de détails), `art_style.gd` + `art_shaders.gd` (direction artistique, niveaux de graphismes), `cel_shading.gd` (contours et ombrage toon de la DA), `blocks.gd` + `block_fall.gd` + `block_damage.gd` (blocs, chutes, casse progressive), `extractor.gd` (largage au plafond), `delivery.gd` (compartiment d'acheminement), `shaft.gd` (hauteur des étages), `boss_event.gd` (alerte du boss), `floor_lights.gd` (balisage au sol), `neighbors.gd` + `window_glass.gd` (salles voisines, vitres dépolies), `fuse_box.gd` (tableau électrique), `cabin_purge.gd` (aspiration de la cabine), `save_shot.gd` (vignette de sauvegarde), `slot_machine.gd` + `slot_cabinet.gd` + `slot_lever.gd` (machine à sous), `elevator.gd`, `collector.gd`, `storage_collector.gd`, `terminal.gd` + `terminal_tabs.gd` + `terminal_power.gd`, `board.gd` + `board_frame.gd` + `board_status.gd` + `board_alert.gd` + `board_saves.gd` + `board_settings.gd` (grand écran incurvé, LED, accueil, alerte, sauvegardes, paramètres), `fragment.gd` (pépites)
- `scripts/player/` : `player.gd`, `gloves.gd` (pépites à la main), `pickaxe.gd`, `bucket.gd` (seau en main), `vacuum_gun.gd` (aspirateur en main) · `scripts/ui/` : `hud.gd`, `console.gd`, `screen_ui.gd` (écrans 3D cliquables), `icon.gd` (icônes dessinées), `slot_symbol.gd` (symboles des rouleaux)
- `fonts/` : Jersey 15 (textes), Science Gothic (titres) et Rubik Pixels (nom du jeu, argent du grand écran), avec leur licence OFL
- `data/balance.json` (équilibrage), `data/lang/en.json` + `fr.json` (une langue par fichier ; clés en MAJUSCULES_SNAKE_CASE, libellés en valeur)
