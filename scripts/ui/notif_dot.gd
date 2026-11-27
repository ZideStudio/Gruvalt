class_name NotifDot
extends Control
## Pastille de notification : rond rouge qui pulse, par-dessus le coin haut droit de son parent (onglet, icône, flèche ;
## un parent qui n'est pas un conteneur), sans y prendre de place. Son tween est porté par elle : il meurt avec la page.

const RED := Color(0.95, 0.15, 0.12)

var radius := 3.5
var pulse := 0.0:
	set(v):
		pulse = v
		queue_redraw()


static func on(parent: Control, r := 3.5) -> NotifDot:
	var d := NotifDot.new()
	d.radius = r
	d.size = Vector2.ONE * r * 4.0
	parent.add_child(d)
	d.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	d.position += Vector2(r, -r)  # à cheval sur le coin
	return d


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_loops()
	tw.tween_property(self, "pulse", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "pulse", 0.0, 0.6).set_trans(Tween.TRANS_SINE)


func _draw() -> void:
	var c := size / 2
	draw_circle(c, radius * (1.3 + pulse * 0.7), Color(RED, 0.4 * (1.0 - pulse)))  # halo qui s'élargit en pâlissant
	draw_circle(c, radius + 0.8, Color(0.25, 0.02, 0.02))
	draw_circle(c, radius, RED.lightened(pulse * 0.3))
