@tool
extends EditorSyntaxHighlighter
class_name CSyntaxHighlighter

const COLOR_KEYWORD := Color(0.78, 0.47, 0.85)		# pink
const COLOR_TYPE := Color(0.36, 0.71, 0.91)			# blue
const COLOR_STRING := Color(0.60, 0.76, 0.47)		# green
const COLOR_COMMENT := Color(0.45, 0.50, 0.55)		# grey
const COLOR_NUMBER := Color(0.82, 0.60, 0.40)		# orange
const COLOR_GODOT := Color(0.34, 0.71, 0.76)		# cyan
const COLOR_PREPROCESSOR := Color(0.90, 0.55, 0.35)	# orange-red

const KEYWORDS = [
	"if", "else", "for", "while", "do", "switch", "case", "break", "continue",
	"return", "goto", "sizeof", "typedef", "struct", "enum", "union",
	"const", "static", "extern", "volatile", "register", "auto"
]

const TYPES = [
	"void", "int", "float", "double", "char", "bool", "short", "long",
	"unsigned", "signed", "size_t", "true", "false", "NULL"
]

const GODOT_FUNCS = [
	"godot_print", "godot_get_node", "godot_get_variant", "godot_set_variant",
	"godot_call", "godot_call_deferred", "godot_create", "godot_instantiate",
	"godot_add_child_deferred", "godot_draw_rect", "godot_draw_circle",
	"godot_draw_line", "godot_draw_string", "godot_get_input",
	"godot_is_action_pressed", "godot_randf", "godot_get_ticks_msec"
]

func _get_name() -> String:
	return "C (GDTinyCC)"

func _get_supported_languages() -> PackedStringArray:
	return ["C", "TextFile"]

func _default_color() -> Color:
	var text_edit := get_text_edit()
	if text_edit != null:
		return text_edit.get_theme_color("font_color")
	return Color(1, 1, 1)

func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"

func _is_hex_digit(c: String) -> bool:
	return _is_digit(c) or (c >= "a" and c <= "f") or (c >= "A" and c <= "F")

func _is_ident_start(c: String) -> bool:
	return c == "_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")

func _is_ident_char(c: String) -> bool:
	return _is_ident_start(c) or _is_digit(c)

func _is_number_suffix(c: String) -> bool:
	return c == "f" or c == "F" or c == "u" or c == "U" or c == "l" or c == "L"

func _scan_string(text: String, start: int) -> int:
	var quote := text[start]
	var i := start + 1
	while i < text.length():
		if text[i] == "\\":
			i += 2
			continue
		if text[i] == quote:
			return i + 1
		i += 1
	return text.length()

func _finish_number_suffix(text: String, start: int) -> int:
	var i := start
	while i < text.length() and _is_number_suffix(text[i]):
		var j := i
		while j < text.length() and _is_number_suffix(text[j]):
			j += 1
		if j == text.length() or not _is_ident_char(text[j]):
			return j
		break
	return i

func _scan_number(text: String, start: int) -> int:
	var i := start
	if text[i] == "0" and i + 1 < text.length() and (text[i + 1] == "x" or text[i + 1] == "X"):
		i += 2
		while i < text.length() and _is_hex_digit(text[i]):
			i += 1
		return _finish_number_suffix(text, i)

	while i < text.length() and _is_digit(text[i]):
		i += 1

	# Nur ein Punkt mit mindestens einer Ziffer dahinter ist eine Zahl (.5, 1.0).
	# ".." bleibt dadurch uncoloriert.
	if i < text.length() and text[i] == "." and not (i + 1 < text.length() and text[i + 1] == "."):
		i += 1
		while i < text.length() and _is_digit(text[i]):
			i += 1

	if i < text.length() and (text[i] == "e" or text[i] == "E"):
		var j := i + 1
		if j < text.length() and (text[j] == "+" or text[j] == "-"):
			j += 1
		if j < text.length() and _is_digit(text[j]):
			i = j
			while i < text.length() and _is_digit(text[i]):
				i += 1

	return _finish_number_suffix(text, i)

func _scan_identifier(text: String, start: int) -> int:
	var i := start + 1
	while i < text.length() and _is_ident_char(text[i]):
		i += 1
	return i

func _identifier_color(word: String, default_color: Color) -> Color:
	if KEYWORDS.has(word):
		return COLOR_KEYWORD
	if TYPES.has(word):
		return COLOR_TYPE
	if GODOT_FUNCS.has(word):
		return COLOR_GODOT
	return default_color

func _fill(colors: Array, start: int, end: int, color: Color) -> void:
	for i in range(start, end):
		colors[i] = color

# Eine Highlight-Region endet in Godot erst beim nächsten color_map-Eintrag.
# Deshalb muss auch die Rückkehr zur Standardfarbe ein eigener Eintrag sein,
# sonst wird der Rest der Zeile mitgefärbt.
func _colors_to_map(colors: Array, default_color: Color) -> Dictionary:
	var color_map: Dictionary = {}
	var previous := default_color
	for i in range(colors.size()):
		var current: Color = colors[i]
		if current != previous:
			color_map[i] = { "color": current }
			previous = current
	return color_map

func _get_line_syntax_highlighting(line: int) -> Dictionary:
	var text_edit := get_text_edit()
	if text_edit == null:
		return {}

	var text: String = text_edit.get_line(line)
	if text.is_empty():
		return {}

	var default_color := _default_color()
	var stripped := text.strip_edges()

	# Ganze Zeilen wie bisher behandeln.
	if stripped.begins_with("//") or stripped.begins_with("/*") or stripped.begins_with("*") or stripped.begins_with("*/"):
		return { 0: { "color": COLOR_COMMENT } }
	if stripped.begins_with("#"):
		return { 0: { "color": COLOR_PREPROCESSOR } }

	var colors: Array = []
	colors.resize(text.length())
	for idx in range(colors.size()):
		colors[idx] = default_color

	var i := 0
	var end := 0
	while i < text.length():
		var c := text[i]

		if c == "/" and i + 1 < text.length() and text[i + 1] == "/":
			_fill(colors, i, text.length(), COLOR_COMMENT)
			break

		if c == "/" and i + 1 < text.length() and text[i + 1] == "*":
			end = text.find("*/", i + 2)
			if end == -1:
				end = text.length()
			else:
				end += 2
			_fill(colors, i, end, COLOR_COMMENT)
			i = end
			continue

		if c == "\"" or c == "'":
			end = _scan_string(text, i)
			_fill(colors, i, end, COLOR_STRING)
			i = end
			continue

		if _is_digit(c) or (c == "." and i + 1 < text.length() and _is_digit(text[i + 1])):
			end = _scan_number(text, i)
			_fill(colors, i, end, COLOR_NUMBER)
			i = end
			continue

		if _is_ident_start(c):
			end = _scan_identifier(text, i)
			var word := text.substr(i, end - i)
			var color := _identifier_color(word, default_color)
			if color != default_color:
				_fill(colors, i, end, color)
			i = end
			continue

		i += 1

	return _colors_to_map(colors, default_color)
