class_name HologramTag
extends Node3D
## Étiquette au-dessus de la tête d'un hologramme (Hologram) : son pseudo, et dessous, plus petit, son statut (titre
## de son Ascension) et son étage. Police du texte (UiKit.TEXT_FONT), contour sombre, face à nous, non traduite (le
## statut l'est déjà) ; même fondu que son corps. Repère global (top_level).

const NAME := Vector2(64, 0.36)  ## taille de police, hauteur au-dessus de la tête (m)
const STATUS := Vector2(30, 0.19)
const DIM := 0.7  ## opacité du statut, plus discret que le pseudo

var _name := _label(int(NAME.x), 14)
var _status := _label(int(STATUS.x), 7)


func _ready() -> void:
	top_level = true
	add_child(_name)
	add_child(_status)


func write(title: String, status: String, tint: Color) -> void:
	_name.text = title
	_status.text = status
	_name.modulate = tint.lightened(0.35)
	_status.modulate = tint.lightened(0.6)


## top : sommet de la tête (global) ; alpha : celle du corps.
func place(top: Vector3, alpha: float) -> void:
	global_position = top
	_name.position.y = NAME.y
	_status.position.y = STATUS.y
	for l in [_name, _status]:
		var a := alpha * (DIM if l == _status else 1.0)
		l.modulate.a = a
		l.outline_modulate = Color(0, 0, 0, 0.85 * a)


static func _label(size: int, outline: int) -> Label3D:
	var l := Label3D.new()
	l.font = UiKit.TEXT_FONT
	l.font_size = size
	l.pixel_size = 0.0035
	l.outline_size = outline
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.shaded = false
	l.double_sided = true
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # un pseudo ne se traduit pas
	return l
