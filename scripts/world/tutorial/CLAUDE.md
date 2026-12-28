# Tutoriel

- **Nouvelle partie** (`Tutorial`, `GameState.intro`) : le joueur part de la cabine éclairée, portes closes, boutons
  sans effet (`Elevator.locked`) ; il apprend à bouger, les portes s'ouvrent sur une salle éteinte (sauf EXIT), sans bloc ;
  il y entre : les lumières se relancent par à-coups (`RoomLights.ignite`), « Bienvenue Prisonnier n°X » (`GameState.prisoner`) au grand écran, le premier bloc tombe
  (les `tutorial_stone` premiers blocs sont de pierre : `GameState.stone_blocks`). Puis objectifs un à un (`Tutorial.STEPS`,
  contenu dans `TutorialSteps`, étape sauvegardée dans `GameState.tutorial` ; avant l'entrée dans la salle, tout recommence ;
  seuils : prix exact de la première amélioration des gants, `TutorialSteps.UNLOCK`), **au panneau d'information du HUD** (`InfoPanel`, carte : image,
  titre, description ; images figées : `InfoShot` rend quelques images à l'ouverture), le repère (`InfoMarker`) pointant la
  cible ; minutée, la ligne verte du bas se vide puis la carte s'efface ; complétée ou passée, la ligne se remplit. Musique et épreuves reviennent avec le mot de la fin (15 s, passable). Les faits suivis passent par
  `GameState.happened` (`break`, `sell`, `store`). Astuces hors tutoriel (`InfoTips`, une fois par joueur : `Settings` `tips`) :
  premier groupe, premier boss vaincu, premier boss perdu, arrivée en phase 2 (suivie du principe des besoins vitaux ; leurs gestes sont un tutoriel forcé : `NeedsTutorial`, `scripts/world/needs/CLAUDE.md`), s'accroupir (2 min de jeu après le tutoriel), premier bloc de cuivre posé (`BlockFall._landed`, au -12 : il ouvre la Bourse de la partie, `Journal` « market »), premier versement du seau avec « coup de poignet » acheté (`Bucket.pour` : le secouer le vide plus vite).
