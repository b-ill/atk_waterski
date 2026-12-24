extends Node
## Best scores and settings. An autoload: Godot creates it once at startup and
## every script can reach it by name, like a singleton.
##
## user:// is %APPDATA%/Godot/app_userdata/ATKWaterski on Windows and the
## browser's own storage on the web, so web scores stay with that browser.

const DEFAULT_PATH := "user://save.cfg"
const TOP_RUNS_KEPT := 5

var path := DEFAULT_PATH
## Best first. Each run: score, start_kmh, top_buoys, top_kmh, clean_passes.
var top_runs: Array[Dictionary] = []
## Starting boat speed in km/h -> best score from that start.
var best_by_start: Dictionary = {}
var start_index := 2
var muted := false
var runs_finished := 0


func _ready() -> void:
	load_from_disk()


func best_score() -> int:
	return 0 if top_runs.is_empty() else int(top_runs[0]["score"])


func best_from(start_kmh: int) -> int:
	return int(best_by_start.get(start_kmh, 0))


## Records a finished run. Returns its place in the table (0 is the best run
## ever), or -1 if it did not make it.
func record_run(run: Dictionary) -> int:
	runs_finished += 1
	var score := int(run["score"])
	var start_kmh := int(run["start_kmh"])
	if score > best_from(start_kmh):
		best_by_start[start_kmh] = score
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
	file.set_value("scores", "best_by_start", best_by_start)
	file.set_value("scores", "runs_finished", runs_finished)
	file.set_value("settings", "start_index", start_index)
	file.set_value("settings", "muted", muted)
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save scores: %s" % error_string(error))


func load_from_disk() -> void:
	top_runs.clear()
	best_by_start.clear()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return  # First launch.
	for run: Dictionary in file.get_value("scores", "top_runs", []):
		if run.has_all(["score", "start_kmh", "top_buoys", "top_kmh", "clean_passes"]):
			top_runs.append(run)
	best_by_start = file.get_value("scores", "best_by_start", {})
	runs_finished = file.get_value("scores", "runs_finished", 0)
	start_index = file.get_value("settings", "start_index", start_index)
	muted = file.get_value("settings", "muted", false)
