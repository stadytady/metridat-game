extends SceneTree
## Bakes the world's pure geometry (Baked) into assets/baked/*.scn for an export.
##   godot --headless --path . -s res://tools/bake.gd [-- --out=res://assets/baked/]
## tools/export.sh runs it before exporting and removes the folder after: the
## files are build output, never in git, so they cannot go stale against code.

## Nodes whose _ready goes through Baked.into: key -> script.
const NODES := {
	"terrain": "res://scripts/world/terrain.gd",
	"flora": "res://scripts/world/flora.gd",
	"steppe": "res://scripts/world/steppe.gd",
}


var _out := Baked.DIR
var _t0 := 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	for key: String in NODES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Baked.path_of(_out, key)))
	Baked.record_to = _out
	_t0 = Time.get_ticks_msec()
	for key: String in NODES:
		root.add_child((load(NODES[key]) as GDScript).new())


## Nodes added in _initialize get _ready before the first frame: check then.
func _process(_delta: float) -> bool:
	Baked.record_to = ""
	var code := 0
	for key: String in NODES:
		var path := Baked.path_of(_out, key)
		if FileAccess.file_exists(path):
			print("baked %s -> %s (%d KB)" % [key, path, FileAccess.get_file_as_bytes(path).size() / 1024])
		else:
			push_error("bake: %s was not written" % path)
			code = 1
	print("bake took %d ms" % (Time.get_ticks_msec() - _t0))
	quit(code)
	return true
