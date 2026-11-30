extends SceneTree
## Vista general de un mapa con las posiciones de sus nodos (para planificar).
##   Godot --path <proyecto> --script res://tools/dump_layout.gd -- <dir> <escena>

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var scene_name: String = args[1]
	change_scene_to_file("res://scenes/%s.tscn" % scene_name)
	for i in range(20):
		await process_frame
	var sc: Node2D = current_scene
	var size: Vector2
	if sc.get("map_width_tiles") != null:
		size = Vector2(int(sc.get("map_width_tiles")), int(sc.get("map_height_tiles"))) * float(sc.get("tile_size"))
	else:
		size = Vector2(193, 130) * 32.0
	var lines: PackedStringArray = ["size %s" % str(size)]
	for g in ["Enemigos", "NPCs", "Entradas", "Hogueras", "Objetos", "Coleccionables", "Guarida/Dragon", "Guarida/Hoguera", "Player"]:
		var n: Node = sc.get_node_or_null(g)
		if n == null:
			continue
		if n is Node2D and n.get_child_count() == 0 or g == "Player" or g.begins_with("Guarida"):
			lines.append("%s %s" % [g, str((n as Node2D).global_position)])
			continue
		for c in n.get_children():
			if c is Node2D:
				lines.append("%s/%s %s %s" % [g, c.name, str((c as Node2D).global_position), str(c.get("enemy_id")) if c.get("enemy_id") != null else ""])
	var f := FileAccess.open(out.path_join(scene_name + "_layout.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	# Vista completa.
	for l in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	var cam := Camera2D.new()
	sc.add_child(cam)
	cam.global_position = size * 0.5
	var vp: Vector2 = Vector2(root.get_visible_rect().size)
	var z: float = minf(vp.x / size.x, vp.y / size.y)
	cam.zoom = Vector2(z, z)
	cam.make_current()
	var pc: Node = sc.get_node_or_null("ProCamera")
	if pc != null:
		pc.set_process(false)
		pc.set_physics_process(false)
	for i in range(10):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(scene_name + "_vista.png"))
	quit()
