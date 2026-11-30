@icon("res://addons/adbox/icon.png")
class_name DialogueBox
extends NinePatchRect

## Burbuja adaptable con paginación automática y revelado progresivo.
## API: talk([String, ...]), advance(), close(), is_open().

signal dialogue_exit()
signal page_changed(index: int)

@export var font: Font = null
@export var letter_delay: float = 0.022
@export var block_time: float = 0.12
@export var margin_top_bottom: float = 14.0
@export var margin_left_right: float = 18.0
@export var font_size: int = 16
@export var bubble_color: Color = Color(0.055, 0.045, 0.10, 0.96)
@export var border_color: Color = Color(0.86, 0.72, 0.35, 1.0)
@export var text_color: Color = Color(1, 1, 1, 1)

var text_pages: PackedStringArray = PackedStringArray()
var num: int = 0
var is_hidden: bool = true

var text_box: RichTextLabel = null
var _reveal_timer: Timer = null
var _block_timer: Timer = null
var _reveal_step: float = 0.0
var _source_pages: PackedStringArray = PackedStringArray()
var _page_source_indices: PackedInt32Array = PackedInt32Array()
var _layout_width: float = 640.0
var _layout_height: float = 128.0
var _layout_bottom: float = 16.0
var _is_rebuilding: bool = false


func _ready() -> void:
	if texture == null:
		texture = _make_bubble_texture()
	patch_margin_left = 16
	patch_margin_top = 16
	patch_margin_right = 16
	patch_margin_bottom = 16
	_build_text_box()
	_build_timers()
	if not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	_layout_to_viewport()
	hide()
	is_hidden = true


func _build_text_box() -> void:
	if text_box != null and is_instance_valid(text_box):
		return
	text_box = RichTextLabel.new()
	text_box.name = "TextBox"
	text_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text_box.fit_content = false
	text_box.scroll_active = false
	text_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.set("theme_override_font_sizes/font_size", font_size)
	text_box.set("theme_override_colors/default_color", text_color)
	if font != null:
		text_box.set("theme_override_fonts/normal_font", font)
	add_child(text_box)


func _build_timers() -> void:
	_reveal_timer = Timer.new()
	_reveal_timer.name = "RevealTimer"
	_reveal_timer.one_shot = false
	_reveal_timer.wait_time = maxf(letter_delay, 0.001)
	add_child(_reveal_timer)
	_reveal_timer.timeout.connect(_on_reveal_timeout)

	_block_timer = Timer.new()
	_block_timer.name = "BlockTimer"
	_block_timer.one_shot = true
	_block_timer.wait_time = block_time
	add_child(_block_timer)


func _layout_to_viewport() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(640.0, 360.0)
	_layout_width = minf(maxf(viewport_size.x - 24.0, 180.0), 860.0)
	_layout_height = minf(maxf(viewport_size.y * 0.25, 104.0), 220.0)
	_layout_height = minf(_layout_height, maxf(viewport_size.y - 18.0, 72.0))
	_layout_bottom = clampf(viewport_size.y * 0.035, 8.0, 24.0)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -_layout_width * 0.5
	offset_right = _layout_width * 0.5
	offset_top = -(_layout_height + _layout_bottom)
	offset_bottom = -_layout_bottom

	margin_left_right = clampf(_layout_width * 0.045, 14.0, 30.0)
	margin_top_bottom = clampf(_layout_height * 0.14, 30.0, 42.0)
	var bottom_margin: float = clampf(_layout_height * 0.12, 12.0, 22.0)
	font_size = 14 if viewport_size.y < 500.0 else (15 if viewport_size.y < 760.0 else 17)
	if text_box != null:
		text_box.offset_left = margin_left_right
		text_box.offset_right = -margin_left_right
		text_box.offset_top = margin_top_bottom
		text_box.offset_bottom = -bottom_margin
		text_box.set("theme_override_font_sizes/font_size", font_size)
		if font != null:
			text_box.set("theme_override_fonts/normal_font", font)
	if not _source_pages.is_empty() and not _is_rebuilding:
		var source_index: int = 0
		if num >= 0 and num < _page_source_indices.size():
			source_index = _page_source_indices[num]
		_rebuild_pages(source_index)
		if not is_hidden:
			_display_page()


func _on_viewport_size_changed() -> void:
	_layout_to_viewport()


func _make_bubble_texture() -> ImageTexture:
	var size: int = 32
	var radius: int = 8
	var border: int = 2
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
			var is_border: bool = x < border or y < border or x >= size - border or y >= size - border
			if in_corner_zone and Vector2(x - corner_x, y - corner_y).length() >= float(radius - border):
				is_border = true
			image.set_pixel(x, y, border_color if is_border else bubble_color)
	return ImageTexture.create_from_image(image)


func talk(pages: Array) -> void:
	if text_box == null:
		_build_text_box()
	if _reveal_timer == null:
		_build_timers()
	_source_pages.clear()
	for page in pages:
		_source_pages.append(str(page))
	if _source_pages.is_empty():
		_source_pages.append("")
	_rebuild_pages(0)
	num = 0
	show()
	is_hidden = false
	_display_page()
	page_changed.emit(num)


func _rebuild_pages(start_source_index: int) -> void:
	if text_box == null:
		return
	_is_rebuilding = true
	text_pages.clear()
	_page_source_indices.clear()
	var measure_font: Font = font
	if measure_font == null:
		measure_font = ThemeDB.fallback_font
	var max_width: float = maxf(_layout_width - margin_left_right * 2.0, 80.0)
	var line_height: float = maxf(measure_font.get_height(font_size), float(font_size))
	var text_height: float = maxf(_layout_height - margin_top_bottom - clampf(_layout_height * 0.12, 12.0, 22.0), line_height * 2.0)
	var lines_per_page: int = maxi(int(floor(text_height / line_height)), 2)
	for source_index in range(_source_pages.size()):
		var wrapped_lines: PackedStringArray = _wrap_text(_source_pages[source_index], max_width, measure_font)
		if wrapped_lines.is_empty():
			wrapped_lines.append("")
		var first_page_index: int = text_pages.size()
		var line_start: int = 0
		while line_start < wrapped_lines.size():
			var page_lines: PackedStringArray = PackedStringArray()
			var line_end: int = mini(line_start + lines_per_page, wrapped_lines.size())
			for line_index in range(line_start, line_end):
				page_lines.append(wrapped_lines[line_index])
			text_pages.append("\n".join(page_lines))
			_page_source_indices.append(source_index)
			line_start = line_end
		if source_index == start_source_index:
			num = first_page_index
	if text_pages.is_empty():
		text_pages.append("")
		_page_source_indices.append(0)
	num = clampi(num, 0, text_pages.size() - 1)
	_is_rebuilding = false


func _wrap_text(source: String, max_width: float, measure_font: Font) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var paragraphs: PackedStringArray = source.replace("\r", "").split("\n", true)
	for paragraph in paragraphs:
		if paragraph.is_empty():
			result.append("")
			continue
		var line: String = ""
		for word in paragraph.split(" ", false):
			var chunks := _split_wide_word(word, max_width, measure_font)
			for chunk in chunks:
				var candidate: String = chunk if line.is_empty() else line + " " + chunk
				if not line.is_empty() and _text_width(candidate, measure_font) > max_width:
					result.append(line)
					line = chunk
				else:
					line = candidate
		if not line.is_empty():
			result.append(line)
	return result


func _split_wide_word(word: String, max_width: float, measure_font: Font) -> PackedStringArray:
	var chunks: PackedStringArray = PackedStringArray()
	var chunk: String = ""
	for character_index in range(word.length()):
		var character: String = word[character_index]
		var candidate: String = chunk + character
		if not chunk.is_empty() and _text_width(candidate, measure_font) > max_width:
			chunks.append(chunk)
			chunk = character
		else:
			chunk = candidate
	if not chunk.is_empty():
		chunks.append(chunk)
	return chunks


func _text_width(value: String, measure_font: Font) -> float:
	return measure_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


func advance() -> void:
	if is_hidden:
		return
	if text_box.visible_ratio < 1.0:
		text_box.visible_ratio = 1.0
		_reveal_timer.stop()
		return
	if num < text_pages.size() - 1:
		num += 1
		_display_page()
		page_changed.emit(num)
		return
	close()


func close() -> void:
	if is_hidden:
		return
	is_hidden = true
	_reveal_timer.stop()
	_block_timer.stop()
	hide()
	dialogue_exit.emit()


func is_open() -> bool:
	return not is_hidden


func _display_page() -> void:
	if text_box == null or text_pages.is_empty():
		return
	text_box.text = text_pages[num]
	_reveal_step = 1.0 / maxf(float(text_box.text.length()), 1.0)
	text_box.visible_ratio = 0.0
	_reveal_timer.wait_time = maxf(letter_delay, 0.001)
	_reveal_timer.start()


func _on_reveal_timeout() -> void:
	if text_box == null:
		return
	if text_box.visible_ratio < 1.0:
		text_box.visible_ratio = minf(text_box.visible_ratio + _reveal_step, 1.0)
	else:
		_reveal_timer.stop()
