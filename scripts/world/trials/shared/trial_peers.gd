class_name TrialPeers
extends RefCounted
## Ce qu'une épreuve commune dit des autres participants aux hologrammes (Holograms) et de nous au réseau (NetFeed) :
## par défaut, chacun là où il est dans sa salle, tous visibles, aucun appui. Le tri en rond (SortRing) le remplace.


## Repère où montrer l'hologramme du membre id, dans celui de notre étage (sa pose y est donnée dans le sien) ;
## settled : sa pose le dit replacé (Pose.settled).
func anchor(_id: int, _settled := false) -> Transform3D:
	return Transform3D.IDENTITY


## L'hologramme du membre id se montre pendant le jeu (en plus de TrialSync.meets).
func sees(_id: int) -> bool:
	return true


## Nos appuis, pour la pose (Pose.poke) : 0 si l'épreuve n'en a pas.
func poke() -> int:
	return 0


## Nous sommes replacés au repère commun après l'épreuve (Pose.settled : tri en rond).
func settled() -> bool:
	return false
