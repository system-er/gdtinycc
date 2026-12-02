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

func _highlight_words(text: String, words: Array[String], color: Color, color_map: Dictionary) -> void:
    for word in words:
        var search_pos := 0
        while true:
            var pos := text.find(word, search_pos)
            if pos == -1:
                break

            var before_ok := (pos == 0) or (not text[pos - 1].is_valid_identifier())
            var after_ok := true
            var end_pos := pos + word.length()
            if end_pos < text.length():
                after_ok = not text[end_pos].is_valid_identifier()

            if before_ok and after_ok:
                if not color_map.has(pos):
                    color_map[pos] = { "color": color }

            search_pos = pos + 1

func _highlight_strings(text: String, color_map: Dictionary) -> void:
    var in_string := false
    var start := -1
    var i := 0
    while i < text.length():
        var c := text[i]
        if c == "\\" and in_string:
            i += 2
            continue
        if c == "\"":
            if not in_string:
                in_string = true
                start = i
            else:
                color_map[start] = { "color": COLOR_STRING }
                in_string = false
        i += 1

func _highlight_numbers(text: String, color_map: Dictionary) -> void:
    var i := 0
    while i < text.length():
        if text[i].is_valid_int() or text[i] == ".":
            var start := i
            while i < text.length() and (text[i].is_valid_int() or text[i] == "." or text[i] == "f" or text[i] == "F"):
                i += 1
            if not color_map.has(start):
                color_map[start] = { "color": COLOR_NUMBER }
        else:
            i += 1

func _get_name() -> String:
    return "C (GDTinyCC)"

func _get_supported_languages() -> PackedStringArray:
    return ["C", "TextFile"]

func _get_line_syntax_highlighting(line: int) -> Dictionary:
    var color_map: Dictionary = {}
    var text_edit := get_text_edit()
    if text_edit == null:
        return color_map

    var text: String = text_edit.get_line(line)
    if text.is_empty():
        return color_map

    var stripped := text.strip_edges()

    # comments
    if stripped.begins_with("//") or stripped.begins_with("/*") or stripped.begins_with("*") or stripped.begins_with("*/"):
        color_map[0] = { "color": COLOR_COMMENT }
        return color_map

    # Preprocessor
    if stripped.begins_with("#"):
        color_map[0] = { "color": COLOR_PREPROCESSOR }
        return color_map

    # Strings
    _highlight_strings(text, color_map)

    # Keywords
    var keywords: Array[String] = [
        "if", "else", "for", "while", "do", "switch", "case", "break", "continue",
        "return", "goto", "sizeof", "typedef", "struct", "enum", "union",
        "const", "static", "extern", "volatile", "register", "auto"
    ]
    
    var types: Array[String] = [
        "void", "int", "float", "double", "char", "bool", "short", "long",
        "unsigned", "signed", "size_t", "true", "false", "NULL"
    ]

    var godot_funcs: Array[String] = [
        "godot_print", "godot_get_node", "godot_get_variant", "godot_set_variant",
        "godot_call", "godot_call_deferred", "godot_create", "godot_instantiate",
        "godot_add_child_deferred", "godot_draw_rect", "godot_draw_circle",
        "godot_draw_line", "godot_draw_string", "godot_get_input",
        "godot_is_action_pressed", "godot_randf", "godot_get_ticks_msec"
    ]

    _highlight_words(text, keywords, COLOR_KEYWORD, color_map)
    _highlight_words(text, types, COLOR_TYPE, color_map)
    _highlight_words(text, godot_funcs, COLOR_GODOT, color_map)

    # Zahlen
    _highlight_numbers(text, color_map)

    return color_map