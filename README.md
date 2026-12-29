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
- A (AZERTY) / Q (QWERTY) : lancer l'outil en main (maintenir pour lancer plus fort : un arc se remplit autour du réticule) ; son emplacement reste vide jusqu'à ce qu'on le ramasse (E ou clic dessus). Jeté dans le Collecteur ou le stockage, ou laissé à un autre étage, il retombe de l'extracteur après le prochain largage de blocs
- Y : inspecter l'outil en main (une variante de son animation de déploiement, sans le ranger) ; toute autre action l'arrête, Y la rejoue
- G (maintenu) : roue des emotes (saluer, lever la pioche, seau sur la tête, l'étoile) ; la souris choisit, relâcher la lance
- Livraison (colonne droite de la borne, repère ambre quand elle s'ouvre) : le seau, l'aspistolet, chaque Roombot et chaque pioche forgée en sortent ; forger : en quittant le terminal, l'ancienne pioche file au stockage (ses pépites y sont rendues) et la nouvelle sort
- Pioche : clic (ou clic maintenu, même cadence) pour frapper
- Seau (dès le -12) : clic droit ou E maintenus pour ramasser la pépite visée et ses voisines (15 pépites, plus avec ses améliorations) ; clic (ou E sans pépite visée) pour le renverser : les pépites en tombent une à une, devant le Collecteur ou le stockage
- Pistorateur : clic droit maintenu pour aspirer dans l'inventaire (réserve fixe, plus le sac à dos une fois débloqué), clic gauche maintenu pour expulser des pépites au hasard : vers le Collecteur pour les vendre, vers le collecteur de stockage (la poubelle à côté du terminal) pour les stocker. Seul moyen de vider l'inventaire
- Stockage personnel : affiché sur le grand écran à gauche de l'inventaire ; les pioches se forgent avec ses pépites
- E : prendre en main la pépite visée avec les gants (E maintenu : on continue, jusqu'à la prise des gants, de 1 à 10 ; la détection, au terminal, accepte une pépite proche du réticule) ; clic pour les lancer, E dans le vide pour les lâcher ; sur le Terminal, viser un bouton de l'écran avec le réticule puis clic ou E : gants, pioche, puis seau (dès le -12), aspistolet (dès le -11), inventaire (sac à dos, dès le -9), machine à sous (dès le -6), collecteur (dès le -3) ; flèches quand les onglets débordent
- Micro-ondes (à gauche de l'ascenseur) : E pour ouvrir / fermer la porte ; bouton orange « commander » (sans effet pour l'instant)
- Arrivée d'eau (à côté du micro-ondes) : E pour boire (sans effet pour l'instant)
- Machine à sous (à droite de l'ascenseur, à activer au terminal) : clic maintenu sur le levier en baissant la vue, seule façon de la lancer ; boutons − et + sous la vitre : la mise. Après 5 coups (8 au mieux), elle surchauffe et s'éteint ; un carillon annonce qu'elle est rallumée (5 minutes plus tard, 2 au mieux : « Refroidissement » au terminal)
- Toilettes : E pour relever / rabattre la lunette
- Nouvelle partie (ou premier lancement) : mains vides (1 pour prendre la pioche), HUD caché jusqu'à « Amusez-vous bien » (H pour le rafficher plus tôt) ; la cabine monte fermée depuis le -14 (affiché -13), le grand écran souhaite la bienvenue au prisonnier (numéro tiré de 1 à 3 333), puis, une fois sorti, montre en vue en jeu le bloc, les pépites, le collecteur, le terminal et l'ascenseur ; on peut jouer pendant ce temps. F9 pour la rejouer (remise à zéro)
- Ascenseur : action principale (clic gauche par défaut, réglable) sur le bouton orange à droite de la porte pour l'ouvrir ; dans la cabine, taper l'étage sur le pavé (clic sur chaque touche, ex. `-` `1` `2` `OK` ; le bouton rouge est l'appel d'urgence) : tout étage déjà atteint (gratuit, montée ou descente) ou le suivant (payant). On peut bouger pendant le trajet. Les portes se referment 5 s après ta sortie ; sur un nouvel étage, le prix du suivant ne s'affiche dans la cabine qu'une fois la porte refermée derrière toi.
- Étages : grille 3×3 dès le -11 ; au -9, -8, -7 et -6, des blocs par-dessus (1, 3 en ligne, 5 en croix, 9) qui retombent quand on casse celui du dessous. Resté sous un bloc (ou un boss) qui tombe, on est projeté contre les murs ; les pépites sous un bloc qui tombe sont écrasées
- Boss (-10) : il se lance en sortant de l'ascenseur (éteint pendant l'alerte) ; pas encore de combat : après le décompte, il est battu et donne de quoi payer le -9 (son prix s'affiche une fois le boss battu). Tout dépenser oblige à retourner au -11
- H : cacher / afficher le HUD (réglable, aussi dans Paramètres → Interface)
- F11 : plein écran / fenêtré (réglable, aussi dans Paramètres → Vidéo) ; fenêtré, l'image remplit toute la fenêtre
- Échap : menu (le jeu continue derrière ; au lancement, il attend en pause qu'on quitte le menu) : Jouer, Sauvegardes, Paramètres, Quitter (sauvegarde d'abord)
- Sauvegardes (menu) : 9 emplacements solo (3 en démo et en bêta fermée), 3 par page (chevrons dès qu'une page est pleine), avec vignette de l'étage, argent et étage ; jouer, renommer (au clavier, Entrée pour valider), supprimer (deux clics). Sauvegarde automatique toutes les 5 min (réglable de 2 à 20 min)
- Paramètres : langue, souris, champ de vision, sauvegarde automatique, interface (réticule, aides, secousses, HUD), vidéo et graphismes moyens / hauts / épiques, son (curseur de volume), touches (dont les actions principale et secondaire, clic gauche et clic droit par défaut ; clavier ou souris, en rouge si deux actions partagent la même ; la liste défile à la molette). Anglais par défaut, français dans Général. Enregistrés dans `user://settings.json`, ils survivent au reset.

## Mode dev (aussi dans les versions exportées ; sur Mac : fn + touche F)

- ² / ` (touche sous Échap) ou F1 : console admin (`money [n]`, `floor <n>`, `pick <palier>`, `boss`(rejoue le boss de l'étage),`reset`(partie),`resetall`(partie + paramètres),`help`), fermée tant que le code n'a pas été tapé au clavier de l'ascenseur
- F9 : réinitialise la sauvegarde en cours (`user://save_N.json`), sans confirmation

## Démo et bêta fermée

- `make build` demande la version, puis l'édition : complète, démo ou bêta fermée (ou directement `make build MODE=demo`, `beta`, `complet`). `make deploy` rappelle laquelle il envoie.
- La démo s'arrête à la sortie de la cabine, à la première chute au fond de la mine ; la bêta fermée, devant les portes du 0, à la deuxième montée. Un écran de fin prend le relais, et la partie se reprend telle quelle dans une édition plus longue.
- Pour l'essayer sans exporter : `mode demo`, `mode beta`, `mode off` (jeu complet) ou `mode auto` à la console admin.
- Ces deux éditions s'exportent en débogage (sinon Godot avale les erreurs de script) et écrivent des logs d'analyse (jeu, bugs, performance), sans pseudo ni rien qui désigne le testeur. Rien ne part tout seul : il ouvre le dossier (Paramètres → Général → Ouvrir le dossier des logs), le zippe et l'envoie.

  | Système | Dossier |
  |---|---|
  | Windows | `%APPDATA%\ZideStudio\Gruvalt\beta_logs\` |
  | macOS | `~/Library/Application Support/ZideStudio/Gruvalt/beta_logs/` |
  | Linux | `~/.local/share/ZideStudio/Gruvalt/beta_logs/` |

- Les lire : `python3 tools/beta_logs.py logs1.zip logs2.zip` (dossiers ou zips, autant qu'on veut) donne un résumé : temps par étage face au joueur simulé, achats, épreuves, boss, bugs, performances. Autres vues : `--sessions`, `--timeline <session>`, `--raw`.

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

Voir `AGENTS.md` (dossiers, règles de code) et le `CLAUDE.md` de chaque dossier (règles de son domaine).
