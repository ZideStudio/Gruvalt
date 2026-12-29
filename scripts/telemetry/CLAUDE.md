# Logs d'analyse

- **Quand** : démo et bêta fermée seulement (`Telemetry.check`, appelé au lancement et quand la console change d'édition) ;
  en jeu complet, rien ne tourne et rien ne s'écrit. Rien ne part tout seul : le testeur ouvre le dossier (Paramètres ›
  Général) et l'envoie.
- **Où** : `user://beta_logs/<date>_<4 hexa>/`, une session par dossier : `jeu.glog` (équilibrage, chronologie),
  `bugs.glog`, `perf.glog`, et `en_cours` tant que le jeu tourne. `installation` : identifiant tiré au hasard, il relie les
  sessions d'une même machine. Plafond de 1 Go : les plus anciennes partent. Débit mesuré : environ 120 Ko par heure.
- **Format** (`LogSession.pack`) : des blocs `GLG1`, taille (4 octets, petit-boutiste), puis gzip brouillé par un XOR avec
  `KEY` : de l'encodage, pas un secret. Dedans, une ligne JSON par fait : `t` (s depuis le début) et `k` (genre) ; les
  mesures de `perf` sont des listes, dans l'ordre de la ligne `cols`. Un bloc toutes les 15 s, écrit depuis un autre fil ;
  une erreur nouvelle, tout de suite.
- **Lire** : `python3 tools/beta_logs.py <dossiers ou zips>` (résumé), `--sessions`, `--timeline <nom>`, `--raw`.

| Fichier | Genres |
|---|---|
| tous | `session` (édition, version, installation ; `forced`, `dev` : partie faussée) |
| `jeu` | `save`, `floor`, `state` (photo : `LogState`), `time` (actif `on`, `afk`, `menu`, `bg`, puis activités et outils), `page`, `story`, `group`, `settings`, `ride`, `refused`, `buy`, `slot`, `mission`, `floor_missions` (missions d'étage finies, toutes ou en montant), `trial`, `boss` (`res` : `won`, `time`, `fled`), `bonus`, `tally` (tout ce que compte `Journal.record`, par 10 s), `end`, `dev`, `quit` |
| `bugs` | `bug` (une fois par endroit, avec sa pile), `again` (nombre total), `crash` (constaté au lancement suivant : `LogCrash` ; `how` : `crash` ou `killed`) |
| `perf` | `cols`, `machine`, une liste toutes les 2 s (30 s au menu ou joueur parti), `hitch` (image de plus de 100 ms), `gap` (plus de 10 s : veille ou gros gel) |

- **Anonymat** : jamais de pseudo, d'identifiant Steam, de nom de sauvegarde, ni de message du chat. Un texte libre (erreur,
  pile, journal de Godot) passe par `LogScrub`. Un réglage n'est noté que s'il est dans `Telemetry.SETTINGS`.
- **Erreurs de script** : un export « release » les avale (un objet nul passe sans bruit) ; la démo et la bêta s'exportent donc en débogage (`Makefile`). Une erreur sans gravité
  répétée noie les vraies : `get_meta(nom, null)` en écrit une à chaque fois que la clé manque, tester `has_meta` d'abord.
- **Ajouter un fait** : s'il se compte, `Journal.record` suffit ; s'il a son heure, `Telemetry.note(genre, {…})` là où il
  arrive, des nombres et des clés, jamais un texte du joueur. Puis `NEEDS` (`tools/beta_logs.py`) et le résumé
  (`tools/beta_report.py`). `Telemetry` (autoload) ne nomme aucune classe du monde (chargement en boucle) : ce qui
  s'observe dans la salle va dans `WorldWatch`.
- **AFK** : 60 s sans geste ; tout ce temps-là est alors retiré du temps actif, pas seulement la suite.
