class_name Pose
extends RefCounted
## Pose d'un joueur telle qu'elle passe sur le réseau (Wire.POSE) : position dans le repère de sa salle, regard,
## posture, outil en main et geste en cours. Lue par la silhouette des voisins et par la vue d'un joueur.

var seq := 0  ## numéro du message : un plus ancien que le dernier reçu est ignoré
var pos := Vector3.ZERO  ## m, dans le repère de sa salle (MineFloor.level)
var yaw := 0.0  ## rad
var pitch := 0.0  ## rad, tangage de la caméra
var crouch := 0.0  ## 0 debout, 1 accroupi au plus bas
var on_floor := true
var sliding := false
var in_cabin := false
var tool := 0  ## Player.Tool
var gesture := 0.0  ## 0 à 1 : coup de pioche, seau renversé
