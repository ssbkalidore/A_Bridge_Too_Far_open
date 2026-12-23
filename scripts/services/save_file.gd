extends RefCounted
## Crash-safe saving and loading for the game's ConfigFile saves
## (records.cfg, settings.cfg, championship.cfg).
##
## Saving never overwrites the good file in place: the new data is written
## to "<file>.tmp" first, the current file is copied to "<file>.bak", and
## only then is the temporary file renamed over the real one (a rename is
## atomic on Linux). A power cut or crash in the middle of a save therefore
## leaves either the old file or the new one, never half of each. (1.1.0:
## on Windows, Godot deletes the old file just before the rename. A crash
## in that instant leaves no main file, and loading then uses the backup.)
##
## Loading falls back to the backup when the main file is missing or can't
## be read. A damaged file is kept as "<file>.corrupt" for bug reports
## rather than deleted.

## What the last load_cfg() call found: "ok", "new" (no file yet),
## "recovered" (main file bad, backup used) or "reset" (both bad).
static var last_status := "new"


static func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


## Reads a ConfigFile, falling back to the backup. Always returns a
## ConfigFile (empty if nothing usable was found).
static func load_cfg(path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	var main_exists := FileAccess.file_exists(path)
	if main_exists and cfg.load(path) == OK:
		last_status = "ok"
		return cfg
	var bak := path + ".bak"
	if main_exists:
		push_warning("[save] %s is damaged; keeping it as %s.corrupt" % [path, path])
		DirAccess.remove_absolute(_abs(path + ".corrupt"))
		DirAccess.rename_absolute(_abs(path), _abs(path + ".corrupt"))
	if FileAccess.file_exists(bak):
		cfg = ConfigFile.new()
		if cfg.load(bak) == OK:
			push_warning("[save] restored %s from its backup" % path)
			last_status = "recovered"
			# Put the good copy back in place so the next start is normal.
			DirAccess.copy_absolute(_abs(bak), _abs(path))
			return cfg
		push_warning("[save] backup %s is damaged too; starting fresh" % bak)
	cfg = ConfigFile.new()
	last_status = "reset" if main_exists else "new"
	return cfg


## Writes a ConfigFile safely (temporary file, backup, atomic rename).
static func save_cfg(cfg: ConfigFile, path: String) -> Error:
	var tmp := path + ".tmp"
	var err := cfg.save(tmp)
	if err != OK:
		push_warning("[save] could not write %s (%s)" % [tmp, error_string(err)])
		return err
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(_abs(path), _abs(path + ".bak"))
	err = DirAccess.rename_absolute(_abs(tmp), _abs(path))
	if err != OK:
		push_warning("[save] could not replace %s (%s)" % [path, error_string(err)])
	return err


## Deletes a save and its helper files (tests and "start fresh").
static func remove(path: String) -> void:
	for suffix in ["", ".tmp", ".bak", ".corrupt"]:
		DirAccess.remove_absolute(_abs(path + suffix))
