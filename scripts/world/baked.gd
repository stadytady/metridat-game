class_name Baked
extends RefCounted
## Heavy geometry that depends on nothing but code and constants (the ground,
## the steppe's straw and grass, the flowers), built once at export and loaded
## ready in the exported game: in a browser the world is built on one thread
## behind the loading screen, and these few nodes were most of the wait.
##
## A district asks for its node with into(parent, key, build). In an exported
## build (feature "template") a scene baked for that key is instanced; anywhere
## else - the editor, tests, the walkthrough - it is built as before, so a baked
## file can never stand in for code that has changed since. tools/bake.gd fills
## DIR by building the world with record_to set; tools/export.sh bakes before the
## export and removes the files after, and the folder is not in git.

const DIR := "res://assets/baked/"

## Set by the bake tool: every node asked for is built and saved here.
static var record_to := ""
## Tests read a bake back outside an exported build.
static var force_read := ""


static func path_of(dir: String, key: String) -> String:
	return dir.path_join(key + ".scn")


## The children of the node `build` returns, put into `parent`: baked when an
## exported build has them, built otherwise (and saved when baking).
static func into(parent: Node, key: String, build: Callable) -> void:
	var n := node(key, build)
	for c: Node in n.get_children():
		n.remove_child(c)
		_disown(c)
		parent.add_child(c)
	n.free()


static func node(key: String, build: Callable) -> Node:
	var dir := force_read if force_read != "" else (DIR if OS.has_feature("template") else "")
	if dir != "" and record_to == "" and ResourceLoader.exists(path_of(dir, key)):
		var ps := load(path_of(dir, key)) as PackedScene
		if ps != null:
			return ps.instantiate()
	var n: Node = build.call()
	if record_to != "":
		save(n, path_of(record_to, key))
	return n


## Packs `n` with everything under it. Only plain nodes: a script under it
## would run its _ready again on load.
static func save(n: Node, path: String) -> Error:
	_own(n, n)
	var ps := PackedScene.new()
	var err := ps.pack(n)
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	return ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS)


## A loaded scene's nodes are owned by its root, which is freed here.
static func _disown(n: Node) -> void:
	n.owner = null
	for c: Node in n.get_children():
		_disown(c)


static func _own(n: Node, owner: Node) -> void:
	for c: Node in n.get_children():
		assert(c.get_script() == null, "a baked node carries a script: " + String(c.name))
		c.owner = owner
		_own(c, owner)
