@tool
extends EditorPlugin

var highlighter: CSyntaxHighlighter
var toolbar: HBoxContainer
var compile_btn: Button
var recompile_btn: Button
var open_source_btn: Button

func _enter_tree() -> void:
    # 1. highlighter register
    highlighter = CSyntaxHighlighter.new()
    var script_editor = EditorInterface.get_script_editor()
    script_editor.register_syntax_highlighter(highlighter)

    # 2. .c und .h
    _add_text_extensions(["c", "h"])

    # 3. toolbar
    _create_toolbar()

func _exit_tree() -> void:
    if highlighter:
        EditorInterface.get_script_editor().unregister_syntax_highlighter(highlighter)
    if toolbar:
        remove_control_from_container(CONTAINER_TOOLBAR, toolbar)
        toolbar.queue_free()

func _create_toolbar() -> void:
    toolbar = HBoxContainer.new()
    
    compile_btn = Button.new()
    compile_btn.text = "Compile C"
    compile_btn.tooltip_text = "gdtinycc-node compile"
    compile_btn.pressed.connect(_on_compile_pressed)
    
    recompile_btn = Button.new()
    recompile_btn.text = "Recompile"
    recompile_btn.tooltip_text = "Hot-Reload (recompile())"
    recompile_btn.pressed.connect(_on_recompile_pressed)
    
    open_source_btn = Button.new()
    open_source_btn.text = "Open Source"
    open_source_btn.tooltip_text = "open source-file"
    open_source_btn.pressed.connect(_on_open_source_pressed)
    
    toolbar.add_child(compile_btn)
    toolbar.add_child(recompile_btn)
    toolbar.add_child(open_source_btn)
    
    add_control_to_container(CONTAINER_TOOLBAR, toolbar)

func _on_compile_pressed() -> void:
    var node = _get_selected_gdtinycc()
    if node:
        node.compile_file()
        print("GDTinyCC: compile_file()")
    else:
        push_warning("no gdtinycc-node")

func _on_recompile_pressed() -> void:
    var node = _get_selected_gdtinycc()
    if node and node.has_method("recompile"):
        node.recompile()
        print("GDTinyCC: recompile() (Hot-Reload)")
    else:
        push_warning("no gdtinycc-node or no recompile")

func _on_open_source_pressed() -> void:
    var node = _get_selected_gdtinycc()
    if node and node.source_file != "":
        EditorInterface.edit_script(load(node.source_file))
    else:
        push_warning("no sourcefile")

func _get_selected_gdtinycc() -> Node:
    var selection = EditorInterface.get_selection().get_selected_nodes()
    for n in selection:
        if n.get_class() == "GDTinyCC" or n is GDTinyCC:
            return n
    return null

func _add_text_extensions(exts: Array) -> void:
    var settings = EditorInterface.get_editor_settings()
    var current = settings.get_setting("docks/filesystem/textfile_extensions")
    var list = current.split(",")
    for ext in exts:
        if not list.has(ext):
            list.append(ext)
    settings.set_setting("docks/filesystem/textfile_extensions", ",".join(list))