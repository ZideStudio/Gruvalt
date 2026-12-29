# Fin de la démo et de la bêta fermée

- **Où la partie s'arrête** (`EditionEnd`, règles dans `Edition.last_phase`) : démo, à la sortie de la cabine au fond de la
  phase 2 (`watch`, posé par `MineFloor.build_level`) ; bêta fermée, au 0 de la phase 2, « Vous n'auriez PAS dû » finie,
  portes encore closes (`SurfaceArrival._plan`). Une sauvegarde venue d'une édition plus longue s'arrête aux mêmes endroits.
- **Déroulé** : `GameState.finish()` (champ `finished`, pastille de la carte : `MenuSaves`), 3 s de fondu au noir où le
  joueur peut encore marcher et rien d'autre, puis pause (même à plusieurs, comme au lancement), 3D coupée
  (`disable_3d`), et le menu s'ouvre sur l'écran de fin. « Menu principal » (ou Échap) recharge la partie telle que
  sauvegardée : démo, l'écran revient à chaque sortie de cabine ; bêta, elle reprend au -1.
- **Écrans** : deux pages du menu (`PauseMenu`), donc son thème, sa pioche, ses sons. `EndScreen` (merci tout en haut,
  liste sous son petit titre, boutons tout en bas, trois vues à côté) et `WelcomeScreen` (édition plus longue que la dernière jouée : `GameState.upgraded`, une seule fois ;
  « Continuer » reprend la dernière sauvegarde, finie ou non). Console : `mode welcome [demo|beta]`.
- **Lignes** (`FeatureList`) : une icône, un titre court (`SOON_<clé>`), une phrase (`SOON_<clé>_TEXT`), sur deux
  lignes au plus dans la colonne la plus étroite (`EndScreen.COL`). `DEMO` : ce que la bêta contient déjà, seule liste de
  son écran d'accueil (`between`) ; `BETA` : ce qui est fermé dans les deux éditions. La fin de la démo montre les deux
  (`after`), sur deux colonnes, à côté de vues moins larges (`EndScreen.NARROW`). Jamais le nombre de
  phases, jamais « événement » ; pas de frénésie d'épreuves ni de salles de surveillance (demande du joueur : elles gardent leur surprise).
- **Vues** (`EndViews`) : rendues en direct dans des mondes à part, figées et gardées pour la session (`InfoShot.keep`) ;
  aucun fichier image. La troisième (outils au skin prestige) attend la vue des prestiges (TODO).
- **Steam** : `Edition.STEAM_URL` vide, le bouton « liste de souhaits » reste là, grisé.
