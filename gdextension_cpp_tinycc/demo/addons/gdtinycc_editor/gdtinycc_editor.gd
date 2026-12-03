@tool
extends EditorPlugin

var highlighter: CSyntaxHighlighter

func _enter_tree() -> void:
    # 1. highlighter register
    highlighter = CSyntaxHighlighter.new()
    var script_editor = EditorInterface.get_script_editor()
    script_editor.register_syntax_highlighter(highlighter)

    # 2. .c und .h
    _add_text_extensions(["c", "h"])

func _exit_tree() -> void:
    if highlighter:
        EditorInterface.get_script_editor().unregister_syntax_highlighter(highlighter)

func _add_text_extensions(exts: Array) -> void:
    var settings = EditorInterface.get_editor_settings()
    var current = settings.get_setting("docks/filesystem/textfile_extensions")
    var list = current.split(",")
    for ext in exts:
        if not list.has(ext):
            list.append(ext)
    settings.set_setting("docks/filesystem/textfile_extensions", ",".join(list))
