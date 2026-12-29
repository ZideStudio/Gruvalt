# Boss

- **Boss** (`BossTrial`, -10, -5, -1 en phase 1 ; réglages dans `bosses`) : salle presque noire (surfaces `boss_wall`, `boss_floor`, `boss_ceiling` : moitié moins d'imperfections que la salle), tapis noir et rouge ; salle éteinte (sauf EXIT) jusqu'à la sortie de l'ascenseur, puis rallumée par à-coups en rouge (`RoomLights.ignite`, couleur `tint`) ; le boss se lance alors (hors tension
  jusqu'à la fin, stockage personnel hors service, bouton du terminal qui s'enfonce sans rien allumer), en temps limité. Un bloc géant (`BossBlock`) tombe de l'extracteur ; ses pépites rouges (`BossNubs`, un coup de
  pioche, zone de frappe ×1,5). Deux déroulés (`frenzy` d'un boss dans `balance.json`). **Sans frénésie** (phase 1, -20 à
  -5 de la phase 2), à casser face par face : devant (face à l'ascenseur), un côté au choix (le premier touché ;
  l'autre repasse au noir), derrière, l'autre côté ; autant de tours que `rounds` (-5 : 2, -1 : 3 ; pépites revenues, côté
  à rechoisir), bloc de côté `size` (plus grand à chaque boss). Chaque pépite rouge est d'abord noire et rougit en s'allumant.
  Le bloc est tiré d'une graine par combat (`BossBlock.key` : change à chaque échec, phase, prestige) : celui de la salle de monitoring est le même (`statue`).
  **Avec frénésie** (-1 de la phase 2, les sept de la phase 3 ; `BossTrial.quad`) : les quatre faces à la suite, sans
  épreuve : devant d'abord, puis en faisant le tour (sens au hasard), une traînée longeant le bloc d'une face à la
  suivante (`BossTrail.around`) ; puis le bloc tourbillonne et projette des blocs à pépites noires dans la salle (`BossScatter`,
  `blocks`, `boss_block_hits` coups chacun) : le premier, près du joueur, est désigné par le repère et par une traînée partie du bloc du boss ; chacun cassé envoie
  une traînée au plus proche de ceux qui restent ; décompte arrêté tant qu'aucun n'est rouge ; puis le bloc remonte et `frenzy` épreuves
  s'enchaînent (5 aux -1, 3 ailleurs ; `BossFrenzy` ; la première vécue ouvre celles de salle, `TrialFrenzy` ; l'Écho, s'il est tiré, clôt toujours la salve : sa musique électro couvre la suite) ; l'intro de chacune est « ÉPREUVE 2/5 ! » et son nom sur un fond qui file (`RoomTrial.rush`, `BoardRush` : blocs, pépites et boss lancés du centre, traînées). `rounds` tours (3), puis les quatre faces une
  dernière fois, sans blocs ni frénésie : la fin du combat.
  Repère (`Hud.cue`, `BossDisplay`) au-dessus de la face à frapper la plus proche ; parti dès sa première pépite rouge
  cassée, revenu une fois la face finie. Visage de pépites noires (`BossFace` : yeux, pupilles, sourcils, bouche, en relief) sur la face à attaquer (les deux côtés au
  choix) ; la face finie, il rentre dans la roche et ressort sur la suivante, ou à la repose du bloc (`BossMask`) : en colère la première moitié des faces, surpris ensuite, triste sur la dernière ; variantes à chaque face. Entre deux faces (ou à la frénésie) : le bloc remonte dans l'extracteur, épreuves de
  salle (`Trials.for_boss`, parmi les `trials` du boss, cumulés : phase 1, -10 mouvements, remplir l'ascenseur, pluie de blocs ; -5 plus
  couleurs et lasers ; -1 plus dino, Écho et « reproduis le cube » ; phase 2 (ses premiers étages : toutes celles de la phase 1), -20
  plus tri des déchets ; -15 plus cibles ; -10 plus fuite de gaz et plaque ; -5 plus infiltration et inondation ; -1 plus l'anomalie
  et Roombot volant ; phase 3 : toutes dès le boss du -30, aucune au minage avant le -29 ; « 1, 2, 3 soleil » dans aucune liste,
  console seulement ; chacun une fois avant qu'un autre ne revienne, ceux qu'ouvre ce boss toujours joués : `Economy.boss_debuts`, sans argent, chaque ratée retire `penalty`
  secondes, cumulées ; « remplissez l'ascenseur » largue la grille de l'étage du dessous), décompte en pause et caché ; il revient,
  puis le bloc retombe ; le joueur pris dessous est filé contre les murs, plus fort que sous un bloc (`BossBlock.BLOW`, `BlockFall.blast`) : du temps perdu, son malus. Dernière pépite : le bloc explose ; pas d'argent, mais
  l'étage du dessus est débloqué gratuitement (`GameState.unlock_price`). Temps écoulé : le bloc
  remonte, « je ne veux plus vous voir ici » ; l'étage se reverrouille une fois quitté (`GameState.kick`, `kicked`),
  remontée moins chère à chaque échec (`boss_retry`, part de ce que paient les ventes : les missions de l'étage d'en dessous sont déjà faites). Battu, le grand écran affiche « BOSS VAINCU ».
  **Fuite** (`BossFlee`) : de l'alerte à la fin du combat, le bouton d'appel de l'ascenseur luit en rouge, « Fuir le boss » ;
  pressé, même défaite sur-le-champ (épreuve en cours ratée d'abord : `RoomTrial.abort`), et les portes s'ouvrent après le
  message. E le presse même quand une épreuve capte le réticule (`Player.pointer`) ; sans effet pendant le tourbillon.
  Phase 2 (`single_red`) : une seule pépite rouge allumée à la fois (les deux côtés au choix : une sur chacun), une
  traînée de pixels rouges (`BossTrail`) va de la cassée à la suivante ; pépites
  dorées (`BossNubs`, fluide animé `ArtShaders.GOLD_NUB`, ternes, aux endroits malcommodes) : `gold_time` s de plus au décompte.
  Pas de frappe continue (`PickAuto`) sur le bloc ni ses pépites : métadonnée `manual`.
  Dernier boss des phases 2 et 3 (`BossVortex`, rotation et vent : `BossSpin`) : au lieu d'exploser, le bloc tourbillonne de plus en plus vite et
  arrache au joueur tout ce qu'il porte, ses lunettes RA d'abord (leur HUD s'éteint : `ArOverlay.cut`), puis un objet à la fois (`ToolStrip`, `items/` : sorti de force en main, il
  tremble, est aspiré en spirale et détruit au contact), pépites de la salle et portées comprises ; arrêt net, silence, explosion sans butin, puis la
  caisse à outils (`Toolbox`, `items/`) et la carte « Réparer l'ascenseur ». Outils et lunettes ne reviennent qu'en phase 3
  (`GameState.stripped`).
