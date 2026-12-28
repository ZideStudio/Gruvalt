# Page Multijoueur

- `MenuGroup` assemble la page : profil et couleur en haut (`GroupProfile`, palette des 30 couleurs, favorites),
  milieu (`GroupLobby` : Rejoindre / Héberger, ou la partie ; `GroupMembers` : joueurs, icônes à infobulle, modale avant
  céder / exclure / bannir / fermer), amis à droite (`GroupFriends`), Retour et réglages rapides en bas (`GroupQuick`).
- Elle ne se refait que si sa `signature` change (jamais pour l'argent des autres) ; défilements, modale (`confirm`)
  et palette (`palette`) ouvertes vivent dans des statiques de `MenuGroup` et sont rouvertes après chaque reconstruction.
- Textes venus d'ailleurs (pseudos) : déjà passés par `SafeText` (`Net.name_of`), jamais comme format de `tr()`.
