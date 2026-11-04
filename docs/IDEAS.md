# Gruvalt — Pistes pour varier l'expérience

Rapport du 3 novembre 2026. Il complète le [GDD](GDD.md) et part de l'état actuel de l'alpha.
Effort : **S** (moins d'une journée), **M** (2 à 4 jours), **L** (une semaine ou plus).

## Constat
La boucle actuelle fonctionne mais tourne vite en rond :
- elle se résume à frapper, ramasser, vendre, améliorer, puis prendre l'ascenseur ;
- chaque dalle ressemble à la précédente ;
- d'un étage à l'autre, seuls la taille de la grille et la table des minerais changent ;
- l'attente entre deux dalles est un temps mort ;
- peu de choix ont un vrai coût, car on finit par tout acheter.

La machine à sous et le balisage au sol apportent déjà du rythme et de l'ambiance. Les pistes ci-dessous suivent cinq principes :
- **casser le rythme** avec des événements ;
- **donner des objectifs courts** ;
- **récompenser l'adresse** ;
- **donner une identité à chaque étage** ;
- **réserver des surprises rares**.

---

## 1. Priorité haute : rapide, fort impact

### 1.1 Blocs spéciaux (S–M)
Ils sont prévus « plus tard » dans le GDD et ce sont eux qui varient le plus la boucle de base.
- **Doré** : rare, brillant, il vaut ×10. Le repérer dans la dalle devient un petit jeu.
- **Soufre** : il explose quand on le casse. Il abîme ses voisins et projette les pépites, ce qui permet des réactions en chaîne.
- **Maudit** : frappé, il saute d'une case sur la grille ; il faut le coincer contre un autre bloc.
- **Minuté** : un compte à rebours s'affiche sur une face. Cassé à temps, il paie double ; sinon il implose et emporte son butin.
- **Géode** : coque dure, mais elle libère d'un coup une gerbe de pépites rares.

Où : `Blocks._block_body()` pour le visuel et le comportement, un drapeau dans `BlockField` pour l'état, et des chances par étage dans `balance.json` (table `"specials"`).

### 1.2 Contrats sur le grand écran (M)
Le grand écran propose un contrat à la fois, renouvelé une fois accompli. Exemples :
- « Livre 30 cuivres en 2 min » ;
- « Casse une dalle sans rater un coup » ;
- « Remplis le sac en 60 s ».

La récompense est de l'argent, ou un **jeton** qui sert à la machine à sous (un coup sans surchauffe) ou à une amélioration rare. On obtient ainsi un objectif toujours visible, ce qui est un pilier du GDD.

Où : un nouvel onglet de `Board`, et `data/balance.json` (`"contracts"` : type, cible, durée, gain).

### 1.3 Combo de frappe et point faible (S)
- **Combo** : des coups rapprochés font monter un multiplicateur de valeur (×1,1 puis ×1,2… jusqu'à ×2). Il s'affiche près du réticule et retombe après 2 s sans frapper.
- **Point faible** : un carré lumineux apparaît sur une face du bloc. Le frapper compte double et change de place. Cela donne une touche d'adresse sans pénaliser le joueur occasionnel.

Où : `Player._use()`, `Blocks.hit()`, `Hud`.

### 1.4 Dalles à événement (M)
Une dalle sur 8 environ est spéciale. Les gyrophares de l'extracteur changent de couleur et le grand écran l'annonce.
- **Ruée** : beaucoup de petits blocs vite cassés.
- **Lourde** : blocs plus durs, butin ×3.
- **Panne** : la salle s'éteint, seul le balisage au sol reste allumé. Une lampe frontale s'achète au terminal.
- **Secousse** : les blocs glissent d'une case et les pépites roulent.
- **Pluie d'or** : la dalle ne contient que des minerais.

Où : `Blocks._drop_slab()`, `Extractor.spit()` (couleur des gyrophares), et `ArtStyle` ou les lumières de `RoomBuilder` pour la panne.

### 1.5 Le panini du micro-ondes (S)
Il est déjà annoncé. Le bouton orange commande un panini payant, qui descend par le tuyau après 20 s. Le manger donne un bonus temporaire : par exemple, cadence ×1,5 pendant 60 s.

L'arrivée d'eau pourrait aussi donner un petit bonus (glissade plus longue). Il faut éviter les corvées de survie, comme une faim obligatoire.

Où : `Microwave` (la commande existe déjà visuellement), plus un minuteur de bonus dans `GameState`.

### 1.6 Suites de la machine à sous (S–M)
- Symbole **joker** et symbole **dispersé** : trois dispersés n'importe où donnent 5 coups gratuits.
- **Quitte ou double** après un gain : plus haut / plus bas sur une carte affichée sur la vitre.
- **Jackpot progressif** alimenté par une part des mises et affiché sur le fronton.
- Un gain rare « bloc doré » qui fait tomber un bloc doré dans la grille. Cela relie le jeu de hasard à la mine.

---

## 2. Priorité moyenne : nouveaux systèmes

### 2.1 Automatisation progressive (M–L)
C'est la colonne vertébrale d'un incrémental. Elle reprend les « diablotins » et les « tapis roulants » du GDD.
- **Diablotins** : de petits ouvriers qui frappent lentement le bloc le plus proche ; on les nourrit de paninis.
- **Tapis** de la grille au collecteur, achetés tronçon par tronçon.
- **Aspiration automatique** du collecteur par impulsions, déjà amorcée avec la puissance d'aspiration.

Le jeu actif doit toujours rester plus rentable que l'automatique.

### 2.2 Identité des étages (M par étage)
Chaque étage reçoit une contrainte et une ambiance :
- **-12, inondé** : l'eau au sol ralentit et les pépites flottent ;
- **-11, gaz** : une vanne à ouvrir régulièrement, sinon le brouillard s'épaissit ;
- **-10, glace** : on glisse et les blocs aussi ;
- **-9, cobalt magnétique** : les pépites collent aux murs métalliques ;
- **-8, noir** : seul le balisage éclaire.

L'environnement change avec `ArtStyle` (couleur de brume, lumières), et les règles avec un champ `"hazard"` par étage dans `balance.json`.

### 2.3 Consommables (S chacun)
On les achète au terminal et on les choisit avec la touche 3 :
- **bombe**, qui casse un bloc et entame ses voisins ;
- **aimant**, qui attire les pépites pendant 10 s ;
- **fusée éclairante**, utile pendant une panne.

Ils créent des choix d'achat à court terme.

### 2.4 Maîtrise d'étage (S–M)
Trois étoiles par étage : casser N blocs, gagner N $, finir un contrat. Chaque étoile donne un petit bonus permanent. C'est un avant-goût des Âmes et des Cercles, et une raison de redescendre dans les étages déjà faits.

### 2.5 Secrets et exploration (M)
- Une section de mur fissurée par étage, qui se casse à la pioche et ouvre une petite pièce. On y trouve un mot sur l'histoire de Gruvalt ou un objet de collection.
- Des conduits d'aération où l'on passe accroupi ou en glissade, des mécaniques déjà en place.
- Le bouton d'alarme de la cabine qui déclenche un easter egg.

### 2.6 La voix du superviseur (S–M)
Des messages courts et drôles s'affichent sur le grand écran : « Rendement en baisse, matricule 4417. » Ils réagissent aux événements (jackpot, surchauffe, toilettes, chute dans le vide) et donnent les contrats. Ils servent de liant narratif, sans doublage.

---

## 3. Plus tard : gros chantiers

### 3.1 Le boss, à refaire (L)
Le méga-bloc de debug est retiré. Quelques idées pour la refonte :
- Le **balisage au sol** annonce les attaques : les croix virent au rouge là où tomberont les stalactites.
- L'**extracteur** devient l'arme du boss : il largue des blocs piégés.
- Des **phases** marquées par la rotation de la face vulnérable, prévue dans le GDD.

### 3.2 Coopération (L)
Les fenêtres sans tain le prévoient déjà. Les rôles se dessinent naturellement : un mineur, un porteur, un joueur qui gère les machines.

### 3.3 Cercles et modificateurs (L)
Exemples de modificateurs :
- « dalles pressées » ;
- « gravité basse » ;
- « pépites fragiles », qui perdent de la valeur à chaque rebond ;
- « machine à sous déréglée », sans surchauffe mais avec une mise ×5.

### 3.4 Cosmétiques (M)
- Apparences de pioche gagnées au jackpot ou par les succès.
- Décoration de la salle achetable : posters, plantes, tapis.
- Couleur du nom sur le grand écran.

---

## 4. Ressenti, petits plus (S chacun)
- Micro-pause d'impact (hit-stop) quand un bloc casse ; léger ralenti sur un jackpot.
- Compteur d'argent qui défile au lieu de sauter.
- Page **Statistiques** sur le grand écran : blocs cassés, meilleur jackpot, mètres glissés, temps passé aux toilettes.
- Succès Steam : ils sont bon marché à faire et prolongent la durée de vie.

---

## Ordre recommandé
1. **Blocs spéciaux** : doré, soufre, maudit. C'est le meilleur rapport entre variété et effort, au cœur de la boucle.
2. **Contrats sur le grand écran** : des objectifs courts et une raison de rejouer chaque minute.
3. **Combo et point faible** : l'adresse rend la frappe plus vivante.
4. **Dalles à événement**, dont la panne qui met en valeur le balisage au sol.
5. **Panini** : il fait vivre le micro-ondes et sert de premier bonus temporaire.
6. Ensuite viennent l'automatisation, l'identité des étages, puis le boss.
