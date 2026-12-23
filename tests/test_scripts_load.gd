extends RefCounted
## Every script and scene in the game loads (catches a parse error in a
## screen that no other test opens).


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func _files(dir: String, ext: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension() == ext:
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_files(dir.path_join(sub), ext, out)


static func run() -> int:
	var f := 0
	var files := []
	_files("res://scripts", "gd", files)
	_files("res://scenes", "tscn", files)
	var bad := []
	for p in files:
		var res = load(p)
		if res == null or (res is GDScript and not res.can_instantiate()):
			bad.append(p)
	f += check(bad.is_empty(), "all %d scripts and scenes load %s" % [files.size(), "" if bad.is_empty() else str(bad)])
	return f
