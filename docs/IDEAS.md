# Gruvalt — Épreuves retenues

Les épreuves retenues le 28 novembre 2026. Elles sont toutes codées (`scripts/world/events/`) ; le détecteur a été
retiré le 29 novembre 2026.

**Où les trouver :** chaque épreuve débute à un boss, puis les étages du dessus la tirent au hasard, avec celles
d'avant. La phase 2 commence avec toutes celles de la phase 1.
- **Phase 1 :**
  - -10 : mouvements, couleurs, pluie de blocs.
  - -5 : remplir l'ascenseur, lasers.
  - -1 : dino, Écho.
- **Phase 2 :**
  - -20 : plaque de pression, inondation.
  - -15 : cibles, « 1, 2, 3 soleil ».
  - -10 : fuite de gaz, Roombot volant.
  - -5 : infiltration.
  - -1 : anomalie.
- **Console :** `event <type> <niveau>` les lance.
- **Réglages :** dans `data/balance.json` (`events.<type>`), un par niveau : `[1, 2, 3]`.
- **Équilibrage :** environ 60 % de réussite chez le joueur moyen (`tools/balance_sim.py`).

**Commun à toutes les épreuves :**
- **Le titre :** « ÉVÉNEMENT » et le nom de l'épreuve, en grand, sur le grand écran.
- **Les règles :** tant que l'épreuve n'a jamais été réussie, ses règles s'affichent avant le départ.

## Écho (`echo`)
**Principe :** un piano géant, à hauteur de mains, tombe de l'extracteur. Il joue lentement une phrase connue, salve par
salve, et le joueur la rejoue à chaque étape, en visant les touches et en cliquant, de n'importe où.

**Les étapes :** les salves vont deux par deux, chacune puis les deux, puis tout depuis le début.
- **2 salves :** A, B, AB.
- **3 salves :** A, B, AB, C, ABC.
- **4 salves :** A, B, AB, C, D, CD, ABCD.

Le nombre et la longueur des salves dépendent du morceau et du niveau (`levels` dans `data/piano_songs.json`) : le
niveau 3 joue plus de notes, plus vite. Pendant la démo, les touches jouées sont cernées d'un contour lumineux, et un repère (celui du tutoriel, doré)
désigne la première note de chaque démo, le temps qu'elle sonne. Les
graves sont à gauche du joueur, comme sur un vrai piano. Pas de musique de fond : le piano seul.

**Les erreurs :** une fausse note, ou une attente trop longue, est une erreur, et la démo de l'étape rejoue. L'épreuve
est perdue au-delà des erreurs permises :
- **en tout :** `errors` ;
- **dans une même étape :** `step_errors`.

**En groupe :** tout le monde tombe sur le même morceau (graine tirée de l'ordre commun, `EventSync.shared`), parmi
ceux des trois niveaux.

**Morceau raté :** tant qu'il n'a jamais été réussi, il revient à l'épreuve suivante, même en groupe (au niveau le plus
proche s'il manque à celui de l'épreuve). Réussi une fois, un échec ne le fait plus revenir.

**Fin :**
- **Réussie :** la version électro part dès la dernière note, plus fort que l'ambiance et sans le jingle de réussite.
  Elle dure de 20 à 40 s, dans le rythme de l'œuvre (levée, mesure à 3 ou 4 temps) : la phrase une seule fois,
  puis sa suite dans l'œuvre (ou la phrase à l'octave), une pause au piano, et un dernier accord doux. Elle joue jusqu'au bout, puis la musique habituelle reprend. Pendant un boss, elle couvre la
  face suivante ; la prochaine épreuve l'efface en fondu.
- **Ratée :** le piano joue faux la marche funèbre de Chopin.

**Réglages :** `errors [5,3,1]`, `step_errors [2,2,1]`, `wait [8,7,6]` s, `tempo [0.5,0.56,0.66]`.

**Console :** `event echo <niveau> <n>` lance le morceau n (dans l'ordre ci-dessous, ceux de tous les niveaux
d'abord) ; refusé s'il manque à ce niveau.

**Morceaux actifs** (`data/piano_songs.json`, numéros de la console) :
1. Für Elise ;
2. Hymne à la joie ;
3. Dans l'antre du roi de la montagne ;
4. French cancan ;
5. Symphonie n° 40 (Mozart) ;
6. Symphonie n° 5 (Beethoven) ;
7. Le Printemps (Vivaldi) ;
8. Sonate au clair de lune ;
9. Valse des fleurs (Tchaïkovski) ;
10. Danse hongroise n° 5 (Brahms), au niveau 1 seulement.

**À valider à l'oreille :** la Danse hongroise n° 5 et sa suite, la Sonate au clair de lune et la suite du Printemps
(transcriptions de mémoire).

**Suites encore à trouver :** le French cancan rejoue sa phrase avec la cadence ; la Symphonie n° 5 et le Clair de lune
la rejouent à l'octave ; la Valse des fleurs s'arrête à la fin de son refrain.

**En réserve, à ajouter plus tard** (domaine public) :
- Toccata et fugue en ré mineur ;
- Marche turque et Une petite musique de nuit ;
- Guillaume Tell ;
- La Chevauchée des Walkyries ;
- L'Entrée des gladiateurs ;
- The Entertainer (version de 1902) ;
- Le Lac des cygnes et La Danse de la fée Dragée ;
- Ainsi parlait Zarathoustra ;
- Au matin ;
- Marche nuptiale ;
- Dies Irae ;
- La Cucaracha ;
- Habanera ;
- Danse macabre ;
- Le Beau Danube bleu ;
- Korobeiniki.

**Pour ajouter un morceau :**
1. Ajouter sa partition à `data/piano_songs.json` : les notes, les salves de chaque niveau dans `levels`, et sa version
   électro (`a` : les accords de la phrase, sa levée ; `b` : sa suite, ou `shift` ; `meter`, `feel` : voir `_doc`).
2. Ajouter la clé `SONG_*` dans `data/lang/en.json` et `fr.json`.
3. Lancer `python3 tools/synth/render.py echo <id>`, puis `tools/music_levels.py`.

## Les lasers (`lasers`)
**Principe :** des faisceaux traversent la salle, d'un mur de bout à l'autre.
- **Bas :** il faut sauter.
- **Haut :** il faut s'accroupir ou glisser.
- **Aux niveaux 2 et 3 :** des rideaux percés d'une brèche.

**Déroulé :**
- Les premiers faisceaux viennent de face, du mur du grand écran.
- Le premier qui vient de dos s'annonce : « ATTENTION DERRIÈRE ! ».
- Chaque touche coûte une vie. Touché par un faisceau haut, le joueur voit la carte « s'accroupir ».

**Réglages :** `time [30,35,40]`, `lives 3`, `speed [3.6,4.0,4.4]`, `gap [1.7,1.55,1.45]`, `double [0.15,0.25,0.3]`,
`curtain [0,0.1,0.2]`.

## Le Roombot volant (`flight`)
**Principe :** un Roombot à hélices se glisse sous le joueur et le porte, au-dessus du sol.
- Avancer vole là où l'on regarde, en hauteur aussi : regarder en l'air fait monter.
- Sauter fait monter, s'accroupir fait descendre.

**Les cerceaux :** ils jalonnent un parcours tracé, une boucle autour du milieu de la salle qui monte et descend en
vagues. Chacun est tourné dans le sens de la route. Il faut traverser celui qui est allumé, puis le suivant s'allume,
un peu plus loin sur la boucle. Leur bord est solide : on glisse dessus, on ne passe pas au travers. Le temps est tiré
de la longueur du parcours.

**Aide :** si le joueur reste au-dessus du cerceau allumé sans descendre, la carte « s'accroupir » s'affiche.

**Fin :** le robot redescend le joueur, puis rentre dans l'extracteur.

**Réglages :** `count [5,7,9]`, `radius [2.0,1.75,1.5]` m, `slack [1.8,1.5,1.3]`, `speed 6`, `moving [0,0,0.4]`.

## Fuite de gaz (`gas`)
**Principe :** dans un noir, des vannes apparaissent. Chacune siffle et amasse sa nappe de gaz, puis la brume
jaune-vert envahit peu à peu la salle.

**Fermer une vanne :** on la tient, puis on décrit des cercles avec la vue autour du volant, sans lâcher : le volant
suit le regard, on la visse. Dans l'autre sens, on la dévisse. Au survol, deux flèches courbes (en haut, en bas)
montrent le sens. Elles s'effacent quand on tourne bien et clignotent si l'on tourne à l'envers.

**Déroulé :**
- La jauge monte selon le nombre de vannes ouvertes.
- Au niveau 3, une vanne se rouvre.
- À la fin, le collecteur se rallume et aspire la brume, qui s'efface peu à peu.
- Les vannes disparaissent dans le noir de la fin.

**Réglages :** `valves [3,4,5]`, `fog [8,5,3.5]` m, `fill [45,50,55]` s, `close [6,8,10]` rad (tours de regard autour
du volant), `reopen [0,0,1]`.

## Infiltration (`stealth`)
**Mise en place :** dans un noir, le joueur est poussé vers son départ, et des blocs à pépites d'or, lumineux,
tombent du plafond.

**Les caméras :** quatre, pendues au plafond près des projecteurs. Elles balaient lentement le sol, chacune selon son
schéma :
- un va-et-vient ;
- un cercle ;
- un huit ;
- un va-et-vient avec pauses.

Chacune projette un cône et une tache rouges : la base du cône est posée à plat sur la tache, au sol.

**Principe :** il faut casser tous les blocs sans rester dans une tache. Repéré, le joueur perd une vie. Un chemin est
toujours possible, mais serré (`StealthPlan`).

**Réglages :** `blocks [6,9,12]`, `cone [3.3,4.0,4.7]` m, `time [70,90,110]`, `sweep 0.28`, `grace 0.35`,
`lives 3`, `hits 3`.

## Inondation (`flood`)
**Principe :** le plafond de « Pluie de blocs » lâche, par vagues, des dalles de 2 × 2 blocs à pépites, au centre des
cases. Elles forment des piles séparées d'un mètre de vide.

**Déroulé :**
- **La pile du joueur ne monte pas d'elle-même :** une voisine plus haute l'attend, et il faut sauter de pile en pile.
- **Attaques :** parfois, une dalle vise la pile du joueur. Elle le soulève et le projette : à lui de s'être placé
  pour retomber sur une voisine.
- **L'eau :** elle monte (jusqu'à juste sous le haut des piles), tient, puis se vide.
- **Zones annoncées :** posées sur la pile visée, au-dessus de l'eau : on les voit à ses pieds.
- **Dans l'eau :** la marche ralentit avec la profondeur ; la tête sous l'eau, la vue se trouble (image qui ondule,
  teintée, brume courte). Une petite jauge en bas au milieu de l'écran montre le temps qui reste avant de perdre.

**L'eau, selon les graphismes :**
- **Moyen :** opaque.
- **Haut :** transparente au bord, opaque dès quelques dizaines de centimètres (rien d'enfoui ne se voit), avec un
  léger reflet de la salle ; l'écume ne cerne que ce qui traverse la surface.
- **Épique :** réfraction et éclaboussures en plus.

**Réglages :** `peak [2,3,4]` m, `rise [0.09,0.11,0.13]` m/s, `every [2.0,1.8,1.6]` s, `zones [2,2,3]`,
`attack [0.1,0.18,0.28]`, `hold [5,7,9]` s, `grace [3.0,2.2,1.5]` s, `drain 6` s.

## Poids des épreuves
Chaque épreuve a un poids (`events.<type>.weight`) : une épreuve de poids 3 revient trois fois plus souvent qu'une de
poids 1. Il compte au tirage solo, en groupe (mélange pondéré de l'ordre commun), entre les faces d'un boss, et dans
`balance_sim.py` (moyenne pondérée des durées et réussites).
- **3 :** Écho, couleurs, lasers, inondation, fuite de gaz.
- **2 :** cibles, pluie de blocs, anomalie, dino.
- **1 :** mouvements, remplir l'ascenseur, plaque de pression, « 1, 2, 3 soleil », Roombot volant, infiltration.

## Musiques des épreuves
Chaque épreuve ajoutée reprend la musique d'une autre (`Music.ALIASES`). Un fichier `sounds/event/<type>.mp3`
prend sa place dès qu'il existe.
