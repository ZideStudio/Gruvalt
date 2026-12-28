class_name ToolboxStand
extends StaticBody3D
## Socle de la caisse à outils (Toolbox) : le bloc du boss du -1 en miniature, roche sombre, pépites noires et visage
## triste de sa dernière face (BossNubs, BossFace), construit à sa vraie taille puis réduit : c'est bien lui. Origine
## au centre de sa base ; calque 1 : on ne le traverse pas, E n'y trouve rien.

const SIDE := MineFloor.CELL * 0.85  # côté du socle : un peu moins qu'un bloc de minerai, pour voir dans la caisse


static func build(w: MineFloor, f: int) -> ToolboxStand:
	var s := ToolboxStand.new()
	s.collision_layer = 1
	s.collision_mask = 0
	var size := float(Economy.boss(f).size)
	var mini := Node3D.new()
	mini.scale = Vector3.ONE * SIDE / size
	s.add_child(mini)
	var rock := MeshInstance3D.new()
	rock.mesh = w.cube(size)
	rock.material_override = w.surface("rock", MineFloor.GREY)
	rock.set_instance_shader_parameter("seed", Vector3(randf(), randf(), randf()) * 50.0)
	rock.set_instance_shader_parameter("tone", BossBlock.TONE)
	rock.position.y = size / 2.0
	mini.add_child(rock)
	var nubs := BossNubs.new()
	mini.add_child(nubs)
	nubs.setup(w, size, 0)  # aucune pépite rouge : il est battu
	nubs.face_on(BossNubs.FRONT, BossFace.SAD, 1.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * SIDE
	col.shape = shape
	col.position.y = SIDE / 2.0
	s.add_child(col)
	return s
