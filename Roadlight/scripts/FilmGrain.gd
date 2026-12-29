extends CanvasLayer
## Standalone film-grain post-process layer (autoload), applied to the 3D scene below the HUD.
## Kept independent of Main/Hud wiring so UI refactors don't accidentally remove the effect:
## reads/writes the same view_settings.cfg [view] grain_scale value as FirstPersonView, and makes
## sure the Hud CanvasLayer stays above it.
const CFG_PATH="user://view_settings.cfg"
const FILM_SHADER=preload("res://shaders/film_grain.gdshader")
var strength:=0.5
var mat:ShaderMaterial
var rect:ColorRect

func _ready():
	layer=1
	mat=ShaderMaterial.new()
	mat.shader=FILM_SHADER
	mat.set_shader_parameter("strength",strength)
	rect=ColorRect.new()
	rect.color=Color(1,1,1,1)
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.material=mat
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_strength()
	apply()
	# Ensure any Hud CanvasLayer added later draws above the grain layer (layer >= 2).
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n:Node):
	if n is CanvasLayer and n!=self:
		var sc=n.get_script() as Script
		if sc!=null and sc.resource_path.ends_with("Hud.gd"):
			n.set_layer(maxi(n.get_layer(),2))

func load_strength():
	var cf=ConfigFile.new()
	if cf.load(CFG_PATH)==OK:
		strength=clampf(float(cf.get_value("view","grain_scale",strength)),0.0,1.0)
	apply()

func set_strength(v:float):
	strength=clampf(v,0.0,1.0)
	apply()

func apply():
	if mat!=null:mat.set_shader_parameter("strength",strength)
	visible=strength>0.001
