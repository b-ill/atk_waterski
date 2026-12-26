extends Node
## Best scores and settings. An autoload: Godot creates it once at startup and
## every script can reach it by name, like a singleton.
##
## user:// is %APPDATA%/Godot/app_userdata/ATKWaterski on Windows and the
## browser's own storage on the web, so web scores stay with that browser.

## Renamed whenever the rules change enough that old scores stop comparing.
## Earlier files are left alone: save.cfg (chosen starting speed), scores.cfg
## (three misses), scores_v3.cfg (points multiplied by speed).
const DEFAULT_PATH := "user://scores_v4.cfg"
const TOP_RUNS_KEPT := 5

var path := DEFAULT_PATH
## Best first. Each run: score, top_buoys, top_kmh, top_rope, clean_passes.
var top_runs: Array[Dictionary] = []
var muted := false
var runs_finished := 0
## Where the player last chose to start.
var start_kmh := 46
var start_rope := 16.0


func _ready() -> void:
	load_from_disk()


func best_score() -> int:
	return 0 if top_runs.is_empty() else int(top_runs[0]["score"])


## Records a finished run. Returns its place in the table (0 is the best run
## ever), or -1 if it did not make it.
func record_run(run: Dictionary) -> int:
	runs_finished += 1
	var score := int(run["score"])
	var place := -1
	if score > 0:
		place = 0
		while place < top_runs.size() and int(top_runs[place]["score"]) >= score:
			place += 1
		if place < TOP_RUNS_KEPT:
			top_runs.insert(place, run)
			if top_runs.size() > TOP_RUNS_KEPT:
				top_runs.resize(TOP_RUNS_KEPT)
		else:
			place = -1
	save_to_disk()
	return place


func save_to_disk() -> void:
	var file := ConfigFile.new()
	file.set_value("scores", "top_runs", top_runs)
	file.set_value("scores", "runs_finished", runs_finished)
	file.set_value("settings", "muted", muted)
	file.set_value("settings", "start_kmh", start_kmh)
	file.set_value("settings", "start_rope", start_rope)
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save scores: %s" % error_string(error))


func load_from_disk() -> void:
	top_runs.clear()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return  # First launch.
	for run: Dictionary in file.get_value("scores", "top_runs", []):
		if run.has_all(["score", "top_buoys", "top_kmh", "top_rope", "clean_passes"]):
			top_runs.append(run)
	runs_finished = file.get_value("scores", "runs_finished", 0)
	muted = file.get_value("settings", "muted", false)
	start_kmh = file.get_value("settings", "start_kmh", start_kmh)
	start_rope = file.get_value("settings", "start_rope", start_rope)
