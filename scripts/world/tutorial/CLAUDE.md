# Tutoriel

- **Nouvelle partie** (`Tutorial`, `GameState.intro`) : le joueur part de la cabine éclairée, portes closes, boutons
  sans effet (`Elevator.locked`) ; il apprend à bouger, les portes s'ouvrent sur une salle éteinte (sauf EXIT), sans bloc ;
  il y entre : les lumières se relancent par à-coups (`RoomLights.ignite`), « Bienvenue Prisonnier n°X » (`GameState.prisoner`) au grand écran, le premier bloc tombe
  (les `tutorial_stone` premiers blocs sont de pierre : `GameState.stone_blocks`). Puis objectifs un à un (`Tutorial.STEPS`,
  contenu dans `TutorialSteps`, étape sauvegardée dans `GameState.tutorial` : changer la liste demande une migration ;
  avant l'entrée dans la salle, tout recommence ; seuils : prix exact de la première amélioration des gants,
  `TutorialSteps.UNLOCK`, comptés depuis l'affichage de la carte : `Tutorial.start`) : casser, vendre, consulter le terminal (onglet des gants : leur prix), gagner, stocker,
  acheter, ouvrir l'ascenseur et regarder l'écran du prix (une seule étape, un regard posé dessus
  suffit, sans entrer : `TutorialSteps._looks_at`). Aucune carte minutée avant le mot de la fin :
  chaque étape attend son geste ; une explication se glisse dans l'objectif qu'elle motive. Cartes **au panneau d'information du HUD** (`InfoPanel`, carte : image,
  titre, description ; images figées : `InfoShot` rend quelques images à l'ouverture ; `keep` les garde pour la session, `sharp` les affine en grand : écrans de fin), le repère (`InfoMarker`) pointant la
  cible ; minutée, la ligne verte du bas se vide puis la carte s'efface ; complétée ou passée, la ligne se remplit. Musique et épreuves reviennent avec le mot de la fin (15 s, passable) ;
  les hologrammes, eux, à sa fin (`Holograms.hush`, `InfoTips.tutorial_end`), avec l'info Multijoueur si un ami est
  déjà là (jamais avant : `InfoPanel.group`). Les faits suivis passent par
  `GameState.happened` (`break`, `sell`, `store`). Astuces hors tutoriel (`InfoTips`, une fois par joueur : `Settings` `tips`) :
  premier groupe (après le tutoriel), premier boss vaincu, premier boss perdu, arrivée en phase 2 (après « Déjà de retour ? », `Comeback`), suivie de ses nouveautés (image : l'écran d'Ascension animé, `BoardPhase.art`) ; le principe des besoins vitaux ouvre leur première leçon au -22 (leurs gestes sont un tutoriel forcé : `NeedsTutorial`, `scripts/world/needs/CLAUDE.md`), s'accroupir (2 min de jeu après le tutoriel), premier bloc de cuivre posé (`BlockFall._landed`, au -12 : il ouvre la Bourse de la partie, `Journal` « market »), missions débloquées (au -8, repère sur le terminal : qui les ignore croirait les prix trop hauts), premier versement du seau avec « vitesse de vidage » achetée (`Bucket.pour` : le secouer le vide plus vite).
  Toutes se relisent aux Archives du terminal.
  Fin de la phase 2 (`InfoTips.story`) : « Réparer l'ascenseur » (caisse du boss, après le tourbillon ; repère sur le
  tableau électrique), « Tu as compris » (deuxième mort dehors : refermer les portes là-haut ; repère sur les portes) ; arrivée en phase 3 sans prestige : « Ils te mentent ».
