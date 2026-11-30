extends SceneTree
## Asigna skins LPC / de animales a los NPCs y enemigos de scenes/Mundo.tscn
## (la mazmorra, que no se genera con build_ref_maps.gd).
##
##   Godot --headless --path <proyecto> --script res://tools/apply_mundo_skins.gd

const SKINS: Dictionary = {
	"Enemigos/Rata_1": ["res://assets/animales/skins/rata.png", {}],
	"Enemigos/Rata_2": ["res://assets/animales/skins/rata.png", {}],
	"Enemigos/Rata_3": ["res://assets/animales/skins/rata.png", {}],
	"Enemigos/Rata_4": ["res://assets/animales/skins/rata.png", {}],
	"Enemigos/Capitan": ["res://assets/lpc/skins/capitan.png", {}],
	"Enemigos/Espectro": ["res://assets/lpc/skins/espectro.png", {}],
	"Enemigos/Guardian": ["res://assets/lpc/skins/guardia_oscuro.png", {}],
	"NPCs/Guia": ["res://assets/lpc/skins/guia.png", {}],
	"NPCs/Bibliotecaria": ["res://assets/lpc/skins/bibliotecaria.png", {}],
	"NPCs/Guardia": ["res://assets/lpc/skins/caballero_herido.png", {"lpc_pose": "sit"}],
	"NPCs/Sabia": ["res://assets/lpc/skins/sabia.png", {}],
	"NPCs/Mercader": ["res://assets/lpc/skins/tendero.png", {}],
}


func _init() -> void:
	var path: String = "res://scenes/Mundo.tscn"
	var packed: PackedScene = load(path) as PackedScene
	var root: Node = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	for np in SKINS.keys():
		var n: Node = root.get_node_or_null(np)
		if n == null:
			print("No encontrado: ", np)
			continue
		n.set("lpc_skin", load(String(SKINS[np][0])))
		if n.get("skin_tint") != null:
			n.set("skin_tint", Color(1, 1, 1, 1))
		var extra: Dictionary = SKINS[np][1]
		for k in extra.keys():
			n.set(k, extra[k])
		print("skin ", np)
	var out := PackedScene.new()
	out.pack(root)
	print("guardado err=", ResourceSaver.save(out, path))
	root.free()
	quit()
