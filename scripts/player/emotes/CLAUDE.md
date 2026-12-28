# Emotes

- **Menu radial** (`EmoteWheel`, HUD) : touche « emote » maintenue (G par défaut, ou la première libre de
  `Settings.SPARE` si G est déjà prise) ; fond flouté et assombri, anneau de quatre secteurs ; la souris vise un
  secteur sans tourner la vue ; relâcher ou cliquer lance l'emote.
- **Les quatre** (`Emotes`) : signe (seuls les autres le voient), pioche levée et seau sur la tête (l'outil sort pour de
  vrai, la main de la vue les joue : `ToolDeploy.emote`, `Emotes.hand` ; l'outil ne sert pas tant qu'il y est), étoile
  (outil rangé, œil au sol tourné vers le plafond, regard libre une fois couché). Signe et pioche finissent seuls
  (`TIMED`) ; un geste (`STOPS`, avalé), un outil pris, et pour l'étoile bouger, sauter ou s'accroupir, y mettent fin.
  Couché ou en train de se relever, le joueur ne marche pas (`pinned`).
- **Montrées aux autres** : `Pose.emote` (celle en cours, jusqu'au début de sa fin) ; chacun la rejoue à ses durées
  (`Emotes.follow`) : hologrammes (`HologramEmote`), silhouettes des voisins (`RemoteAvatar`), vue regardée
  (`SpectateHand` : main de la vue, œil au sol). Étoile chez eux : `Emotes.starfish`.
