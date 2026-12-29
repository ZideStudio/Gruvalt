# Réseau

- **Réseau (multijoueur)** : le réseau ne fait que montrer les autres ; rien de ce qu'il apporte ne modifie la partie
  locale (argent, sauvegarde, objets), sauf le départ d'une épreuve commune (`TrialSync`, `Wire.TRIAL` : suivi seulement
  si notre dernière épreuve de salle date d'au moins `trials.sync_gap` s, en temps réel) et le moment où changent les
  cours du marché (`MarketSync` : signal de l'hôte seul, `Wire.MARKET`, `WireMarket` : un cours vient de changer ou non, et le temps d'ici
  le suivant, borné) : ni valeurs, ni ventes, ni pénuries, chacun a les siennes. Résultat d'une épreuve commune (`Wire.RANK`, `WireRank` : repère, gagné, deux nombres finis bornés, gain ou perte d'argent borné comme l'argent) envoyé à
  tout le groupe à sa fin, gardé seulement par ceux de la même (`TrialRanking`). Avancée d'un membre (`Wire.CLIMB`, `WireClimb` : étape, étage, phase bornés), à tout le groupe au départ de l'ascenseur vers un étage jamais atteint (pas un boss raté retenté), vers le 0, ou à la chute dans la phase suivante (« passé au statut » de son nouveau titre, `NetPeople.rank`) : avis du `Chat`, écrit chez le destinataire (`NetClimb`) (étage d'une autre phase que la nôtre : « son étage supérieur »). Les statistiques
  multijoueur du Registre (classements des épreuves communes, ce que fait le groupe) entrent dans la sauvegarde :
  affichage seul, sans effet sur la partie, chaque valeur reçue bornée (au-delà du plausible : ignorée) : `GroupWatch`, à chaque publication de nos données de membre, additionne les hausses des données `k` (blocs cassés de leur partie) et `m` des autres. Tout passe par `Net` : expéditeur membre du groupe, ni exclu ni en sourdine, débit
  (`NetGuard`), type attendu de cet expéditeur, forme exacte (`Wire` : taille vérifiée avant toute lecture). Jamais de
  décodage générique de données reçues (`bytes_to_var`, `str_to_var`, JSON), ni RPC ou `MultiplayerSynchronizer` ; aucun
  `call`, `get_node`, `load`, `Expression` piloté par le réseau. Steam : relais seulement (ICE désactivé : aucune IP
  échangée, aucun port). Texte venu d'ailleurs (pseudos, chat) : `SafeText`, filtre de Steam, `Label` sans BBCode, jamais
  comme format de `tr()`/`format()`. `Net.version()` : protocole, version du jeu et édition ; un groupe n'accueille que la même (la salle d'un ami bien plus avancé dévoilerait la suite à qui joue la démo). Nouveau type de message : `Wire`, `Net.PROTOCOL` augmenté, `tools/net_fuzz.gd`
  complété. App ID dans le réglage de GodotSteam `steam/initialization/app_data/app_id` (480, Spacewar, jusqu'à la
  publication) ; sous Windows, hors de Steam, l'API ne le voit que par `steam_appid.txt` à côté de l'exe.
  Fermeture : `Net._exit_tree` appelle `NetLink.shutdown()` (quitter le groupe, débrancher les signaux de l'extension,
  arrêter Steam) tant que le moteur vit : GodotSteam est détruit après lui et faisait planter le jeu en groupe. Tout
  signal branché sur l'extension passe par la liste `_links` de `SteamLink`.
- **Débit** (`NetGuard` côté récepteur : 120 messages et 48 Ko par seconde et par émetteur) : la vue d'un joueur
  regardé coûte ~3 Ko/s en régime et ≤ 12 Ko/s en pointe par spectateur (jusqu'à 29) ; tout passe par les relais de
  Steam, donc tout ajout se chiffre (console `net spectate` : débits par type). `POSE` part à tout le groupe tant
  qu'on est en salle ou en épreuve commune synchrone (hologrammes, `Holograms` ; elle porte aussi l'emote, un compteur de coups de pioche sur 2 bits et le repère d'épreuve commune `Pose.trial`, ignoré par les voisines et la vue regardée, et, dans l'octet des lunettes RA `Pose.glasses`, le besoin des règles `Pose.rules` et les appuis du tri `Pose.poke` : compteur sur 4 bits et dernier bouton, et `Pose.settled` : replacé au repère commun du rond ; dans l'octet de l'accroupi, sur 7 bits, `Pose.bonus` ; un dernier octet, `Pose.out` : a perdu l'épreuve commune) : 19 o × 20/s × 29 ≈ 11 Ko/s montants au plus ; reçue de tout membre, comme `LOOK` (ses outils
  d'hologramme : envoyé une fois à chaque membre, puis à chaque changement). `POSE` et `FRAGS` portent l'heure de
  l'émetteur (`NetClock`), `STATUS` le remplissage du sac, `LOOK` les skins (indices dans `data/cosmetics.json`).
- **Groupe** (`Net`) : jusqu'à 30 joueurs (`Seating.MAX` ; Steam en permet 250 par lobby), chacun dans sa salle et sa partie. **Ouvert
  aux amis** : chaque membre pour les siens (réglage `friends_open`, `Net.set_open`, donnée de membre `t`) : il annonce
  la partie dans sa présence Steam (`connect`), ses amis la rejoignent même sans être amis de l'hôte ; l'hôte ouvre le
  lobby (Steam, donnée du groupe `t`) dès qu'un membre l'ouvre (`NetRoster.sync_open`). **Multijoueur automatique** (`NetAuto`, paramètre `auto_multiplayer` de la page Multijoueur, actif par défaut, si le compte
  Steam est connecté) : au lancement, la partie ouverte d'un ami est rejointe (plusieurs : au hasard parmi celles des
  amis favoris, réglage `favorite_friends`, identifiants en texte, sinon parmi toutes : `NetGames`), sinon une partie est hébergée en
  silence ; seul dans la sienne, on rejoint celle d'un ami, sauf s'il y est seul lui aussi (présence `ga`) et
  qu'elle est plus récente (numéro plus grand) ; une action du joueur (menu, Steam,
  exclusion) l'arrête pour la session. L'interface multijoueur (liste du grand écran, chat) n'apparaît qu'à deux
  (`Net.social()`). La phase s'affiche en mot (Novice, Vétéran, Légende : `NetPeople.rank`, rien qui trahisse le retour
  au fond) ; listes triées par avancée (`NetPeople.ranking`) ; argent des autres en donnée de membre `m` et blocs cassés de leur partie en `k` (3 s au plus) ; plus haut étage `u`, prestige `g` et supplémentaire `x` (salle de monitoring, `ControlPeople`) ; places en anneau tirées par l'hôte (`Seating`, donnée du groupe `o`). Une partie à la fois
  (`Net.join_group` quitte d'abord la sienne ; les autres parties ouvertes de nos amis s'affichent sous les joueurs,
  présences `gn` : joueurs, `gh` : hôte ; leurs joueurs : leur donnée `j` lue de loin, `SteamLink.members_of`,
  `requestLobbyData` toutes les 10 s au plus). Personne ne ferme la partie pour tous : l'hôte qui la quitte (ou quitte le
  jeu) passe la main au plus ancien membre (ordre d'arrivée tenu par l'hôte, donnée du groupe `j` ; `Net._hand_over`,
  et si Steam en a désigné un autre, celui-ci la lui rend : `NetRoster.eldest`), le groupe continue
  (`Net.host_changed`, avis dans le chat) ; il peut aussi céder sa place (`Net.give_host`). **Exclure** (`Net.kick`, donnée `y`) : l'exclu honnête part
  (`NET_KICKED`), les autres l'ignorent, l'hôte le retire de `y` dès qu'il a quitté le lobby (il peut revenir) ;
  **bannir** (`Net.exclude`, donnée `x`) jusqu'au prochain changement d'hôte : le nouvel hôte vide `x` et `y`. Invitation
  seul (`Net.invite`) : la partie se crée (ouverte selon `friends_open`), l'ami est invité à l'entrée (`_queued`).
  **Couleurs d'hologramme** (`NetColors`, textes lus par `HoloPalette`, pur, dans le fuzz) : nos favorites (réglage
  `holo_colors`, global) en donnée de membre `h` ; l'hôte seul attribue (donnée du groupe `h`, ordre d'arrivée, jamais
  deux fois la même : 1re favorite libre, sinon la suivante, sinon une libre au hasard ; on garde la sienne, on reprend
  une favorite mieux placée qui se libère). **Présence Steam** `gv` (« étage:phase », `NetRoster.presence`, en groupe ou
  non) : titre et étage des amis qui jouent (`NetPeople.friend`, entiers bornés). **Avatars** (`NetAvatars`) : petit
  avatar Steam (`SteamLink.avatar` : taille ≤ 184 et tampon vérifiés), carré à l'initiale en attendant, mis à jour sur
  place (`avatar_image_loaded`, profil demandé par `requestUserInformation`). Menu Échap > Multijoueur (`MenuGroup`),
  chat sur la touche `chat` (Entrée) : lignes de 5 s au milieu à gauche (`Chat`), avis d'arrivée et de départ ; saisie
  ouverte, historique de la session qui défile (`ChatHistory`, vidé en entrant dans un groupe et en le quittant) ;
  journal en clair `user://chat/AAAA-MM-JJ.txt` (`ChatLog` : 30 jours, 4 Mo en tout). Chacun
  joue sa propre sauvegarde. Le nom du prisonnier prend le pseudo Steam (« X » sans Steam).
