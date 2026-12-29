# Gruvalt — Game Design Document

## Décisions (verrouillées)
- Godot 4 / GDScript, physique Jolt, rendu Forward+, rendu 640×360 agrandi en entier, touches physiques (ZQSD/WASD).
- Butin = fragments physiques → **Fourneau** (argent) ou **Enclume** (stock de forge).
- Fin = évasion + Cercles. Méga-blocs 3×3×3 dès -7, **-1 = boss**, **0 = cinématique**.
- Hypothèses retenues : « niveau 1 » = étage -1 ; remplissage par dalle entière (option par emplacement dans les données) ; le boss revient à chaque Cercle, Gruvalt en personne au dernier.

## Concept
**Pitch.** Réveil au -13 de la mine de Gruvalt : casser les blocs tombés du plafond, nourrir le Fourneau, payer l'ascenseur, remonter jusqu'à la surface.
**Piliers.** Coup satisfaisant · objectif toujours visible · chaos croissant · fin en 3–4 h puis Cercles.
**Boucle.** Frapper (3 états) → fragments → Fourneau ou Enclume → améliorations / forge → ascenseur → étage plus grand et plus riche.

| Étage | Grille | Méga-blocs | Nouveau minerai |
|---|---|---|---|
| -13…-8 | 1×1 → 6×6 | – | Cuivre (-13), Fer (-11), Cobalt (-9) |
| -7…-2 | 7×7 → 12×12 | 10 % → 85 % | Thorium (-7), Or (-5), Adamantite (-4/-3), Mithril (-2) |
| -1 | Boss | bloc géant | Cœur de Gruvalt |
| 0 | Sortie | – | Cinématique |

- **Blocs** : 3 états (≤ 2/3 PV, ≤ 1/3 PV, détruit) ; table d'apparition par étage ; dalle entière qui retombe (sirène, ombre, secousse), on creuse depuis les bords.
- **Méga-bloc** : même emprise, 27 sous-blocs de ~33 cm, cœur plus riche en minerai rare.
- **Spéciaux (plus tard)** : doré ×10, géode (Âmes), soufre (explose), maudit (fuit).
- **Bonus** (dès le -23 de la phase 2) : un bloc presque noir aux pépites en étoile tombe parfois avec la dalle ; cassé, ses étoiles tournent autour du joueur, puis un des huit bonus se lance (Frénésie, Turbo, Bonne affaire, Grande aspiration, Extracteur ouvert, Aspistolet survolté, Brise-colonne, Filon), de 15 s à 2 min, en musique, affiché en grand sur l'écran de la salle. Ni inventaire, ni malus. En réserve : Roombots turbo, coups offerts à la machine à sous, cours figés.
- **Missions** (dès le -8 de la phase 1) : cinq par étage et une prime, celles du dernier étage débloqué ; elles paient autant que les ventes : sans elles, l'étage dure deux fois plus longtemps. Missions globales sur toute l'ascension : séries à paliers (Mineur, Vendeur, Chasseur…) et exploits nommés (Gros lot, Virtuose, Raz-de-marée…), dont certains offrent un bonus deux fois plus long.
- **Pioches** (forgées : fragments + argent) : Bois · Cuivre (+dégâts) · Fer (critiques) · Cobalt (onde de choc) · Thorium (irradiation propagée) · Or (+50 % valeur) · Adamantite (zone 3×3×3) · Mithril (éclair en chaîne).
- **Améliorations (argent)** : aiguisage, vitesse, aimant, chance de minerai, vitesse des dalles, diablotins, tapis roulants.
- **Économie v0** (`data/balance.json`, i = étage + 13) : PV = 3 × dureté × 1,35^i · fragment = valeur × 1,25^i (3–5 par bloc) · ascenseur = 40 × 3^i · dégâts 1 → ~250. Rythme : ~2 min au -13, 3–4 h jusqu'à l'évasion, 1 h–1 h 30 par Cercle.
- **Boss (-1)** : bloc 7×7×7 ; sous-blocs rouges clignotants sur une face qui tourne (= dégâts, le reste = armure) ; phases plus rapides, ondes de choc, stalactites ; le cœur révélé à la fin, le dernier coup ouvre l'ascenseur.
- **Fin de la phase 2** : le boss du -1 arrache tous les outils et laisse un tournevis ; le joueur inverse les fusibles
  du tableau de la cabine, les portes s'ouvrent en grand au 0, les bouches aspirent ses outils, l'air du dehors tue ;
  il faut refermer les portes à la main, de l'intérieur, sans sortir (sorti, il meurt quand même) : leur fusible cède,
  chute douce au fond de la phase 3, remise à zéro ; par la vitre, les étages de maintenance sont devenus de vraies
  salles de monitoring (bureaux, suivi de tous les prisonniers, machine qui fabrique les blocs), revues à chaque trajet. Les vitres de la cabine mentaient (cratère vert) : le monde est
  mort. Fin de la phase 3 : au 0, mêmes portes à refermer, message des vitres en deux moitiés, « Bravo… », prestige (13 au plus, puis prestige supplémentaire : 13⁺¹…),
  recommencer.
- **Fin et Cercles (ancienne idée)** : cinématique et générique au 0 ; retour au -13 dans le Cercle suivant (9 au total, 3–5 à la sortie), un modificateur par Cercle, des Âmes pour l'arbre de talents (Force, Avidité, Automatisation, Chance). Vraie fin : battre Gruvalt et devenir **Gruvalt II**.
- **Asynchrone Steam** : classements (temps et compteurs en int32), étage des amis dans l'ascenseur, Rich Presence, succès, Steam Cloud. Coop P2P après la sortie.
- **DA** : look PSX par le code (basse résolution, textures 32–64 px sans filtrage, vertex snapping, brouillard). Blockbench, Pixelorama, packs CC0 (Kenney, Quaternius, KayKit, ambientCG), jsfxr. Budget prioritaire : la capsule Steam. L'usage d'IA générative se déclare à Steam.
- **Cosmétiques** : skins de la salle, de l'ascenseur et des outils (terminal). Saisons gagnées en jouant pendant leur période (Noël, Nouvel An, Pâques, Halloween), portées d'elles-mêmes le temps de la saison ; pack DLC payant « Néon » (Steam, plus tard).

## Steam : l'essentiel
- Compte Steamworks gratuit, ouvert au **nom légal** (Sole Proprietorship) ; « Zide Studio » = nom affiché comme développeur et éditeur + Creator Homepage (à confirmer avec le support).
- Coûts : Steam Direct 100 $ par jeu, Apple Developer 99 $/an (notarisation Mac) → **≈ 200 € minimum**, 500–1 100 € en confortable (capsule, INPI, domaine).
- Délais : vérification fiscale jusqu'à 30 j · 21 j entre le paiement et la sortie · page Coming soon ≥ 2 semaines (des mois en pratique pour les wishlists) · revue de 1 à 5 j.
- Valve garde 30 % ; formulaire W-8BEN → 0 % de retenue US ; micro-entreprise conseillée dès les premières ventes.

## Feuille de route
0 Prototype (maintenant) → 1 Boucle -13 → -2 (6–10 sem.) → 2 Boss, fin, Cercles (4–6 sem.) → 3 Steam : GodotSteam, builds, notarisation (1–2 sem., inscription lancée dès la phase 1) → 4 Art et son (en continu) → 5 Coming soon, démo -13 → -9 pour un Next Fest → 6 Sortie à 4,99–9,99 €, FR/EN, dans 6 à 9 mois.


## Sources
[P.I.T.T. sur Steam](https://store.steampowered.com/app/4026250/Project_PITT/) · [Steam Direct](https://partner.steamgames.com/doc/gettingstarted/appfee) · [Onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding) · [Notarisation macOS](https://partner.steamgames.com/doc/store/application/platforms) · [GodotSteam (licence)](https://godotsteam.com/blog/2026/06/24/new-godot-new-godotsteam-and-more/)
