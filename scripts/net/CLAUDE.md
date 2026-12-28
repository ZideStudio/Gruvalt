# Réseau

- **Réseau (multijoueur)** : le réseau ne fait que montrer les autres ; rien de ce qu'il apporte ne modifie la partie
  locale (argent, sauvegarde, objets), sauf le départ d'une épreuve commune (`TrialSync`, `Wire.TRIAL` : suivi seulement
  si notre dernière épreuve de salle date d'au moins `trials.sync_gap` s, en temps réel) et le cours du marché, commun
  au groupe (`MarketSync` : l'hôte seul envoie les cotes, `Wire.MARKET`, bornées ; chaque membre ne lui envoie que ses
  ventes et les minerais qu'il atteint, `Wire.SALES`, toutes les `market.report` s ; `WireMarket`). Tout passe par `Net` : expéditeur membre du groupe, ni exclu ni en sourdine, débit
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
- **Débit** (`NetGuard` côté récepteur : 120 messages et 48 Ko par seconde et par émetteur) : la vue d'un joueur
  regardé coûte ~3 Ko/s en régime et ≤ 12 Ko/s en pointe par spectateur (jusqu'à 29) ; tout passe par les relais de
  Steam, donc tout ajout se chiffre (console `net spectate` : débits par type). `POSE` part à tout le groupe tant
  qu'on est en salle (hologrammes, `Holograms` ; elle porte aussi l'emote et un compteur de coups de pioche sur 2 bits) : 16 o × 20/s × 29 ≈ 9 Ko/s montants au plus ; reçue de tout membre, comme `LOOK` (ses outils
  d'hologramme : envoyé une fois à chaque membre, puis à chaque changement). `POSE` et `FRAGS` portent l'heure de
  l'émetteur (`NetClock`), `STATUS` le remplissage du sac, `LOOK` les skins (indices dans `data/cosmetics.json`).
- **Groupe** (`Net`) : jusqu'à 30 joueurs (`Seating.MAX` ; Steam en permet 250 par lobby), chacun dans sa salle et sa partie ; sur invitation par défaut ou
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
