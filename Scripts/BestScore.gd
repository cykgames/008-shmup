extends RefCounted
class_name BestScore
## Persistent best-score store shared by the game-over card and the main menu.
## user:// maps to the app's private data dir on Android, so no permission is
## needed and the file survives restarts.

const PATH := "user://best_score.dat"

static func read() -> int:
	if not FileAccess.file_exists(PATH):
		return 0
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return 0
	var text := f.get_as_text().strip_edges()
	if not text.is_valid_int():
		return 0
	return text.to_int()

## Returns the best score after the update (i.e. the value to display).
static func record(score: int) -> int:
	var best := read()
	if score > best:
		best = score
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(str(best))
	return best
