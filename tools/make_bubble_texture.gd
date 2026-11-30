extends SceneTree
## Genera la textura 9-slice de la burbuja de diálogo.
## Godot --headless --path <proyecto> --script res://tools/make_bubble_texture.gd

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui")
	var size: int = 32
	var radius: int = 8
	var border: int = 2
	var bubble_color := Color(0.055, 0.045, 0.10, 0.96)
	var border_color := Color(0.86, 0.72, 0.35, 1.0)
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)

	for y in range(size):
		for x in range(size):
			var corner_x: int = x
			var corner_y: int = y
			var in_corner_zone: bool = false
			if x < radius and y < radius:
				corner_x = radius
				corner_y = radius
				in_corner_zone = true
			elif x >= size - radius and y < radius:
				corner_x = size - radius - 1
				corner_y = radius
				in_corner_zone = true
			elif x < radius and y >= size - radius:
				corner_x = radius
				corner_y = size - radius - 1
				in_corner_zone = true
			elif x >= size - radius and y >= size - radius:
				corner_x = size - radius - 1
				corner_y = size - radius - 1
				in_corner_zone = true

			var inside: bool = true
			if in_corner_zone:
				inside = Vector2(x - corner_x, y - corner_y).length() <= float(radius)

			if not inside:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var is_border: bool = (
				x < border or y < border or x >= size - border or y >= size - border
				or (in_corner_zone and Vector2(x - corner_x, y - corner_y).length() >= float(radius - border))
			)
			image.set_pixel(x, y, border_color if is_border else bubble_color)

	var err: int = image.save_png("res://assets/ui/dialogue_bubble.png")
	print("Textura de burbuja guardada, error=", err)
	quit(0)
