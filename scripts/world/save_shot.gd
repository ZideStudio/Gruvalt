class_name SaveShot
extends RefCounted
## Vignette de la sauvegarde en cours, pour le menu : une seule image de l'étage (le nombre de blocs dit lequel
## c'est), vue du fond de la salle vers l'ascenseur. Rendue une fois dans un petit SubViewport qui partage le monde,
## enregistrée en PNG, puis libérée : rien ne tourne en temps réel.

const SIZE := Vector2i(256, 144)


static func take(w: MineFloor) -> void:
	var r := MineFloor.room_half(Economy.grid_size(w.level_floor))
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.positional_shadow_atlas_16_bits = false  # biais faibles des projecteurs : acné en 16 bits
	var cam := Camera3D.new()
	cam.fov = 60
	vp.add_child(cam)
	w.level.add_child(vp)
	cam.global_position = w.level.to_global(Vector3(0, 5.5, r * 0.55))
	cam.look_at(w.level.to_global(Vector3(0, 1.0, -r)), Vector3.UP)
	cam.current = true
	var slot := GameState.current
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	if img and not img.is_empty() and slot == GameState.current:
		img.save_png(GameState.shot_path(slot))
	vp.queue_free()
