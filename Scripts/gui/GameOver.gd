extends CanvasLayer
## Game-over card (008-shmup). W6 polish: shows the wave the run ended on and
## a persistent best score (user:// file), so a finished run reports something
## more interesting than a bare number.

func setup(final_score, wave_info := ""):
	var score_label := find_child("score")
	if score_label != null:
		score_label.text = "Your Score: " + str(final_score)
	var wave_label := find_child("wave")
	if wave_label != null:
		if String(wave_info) == "":
			wave_label.text = ""
		else:
			wave_label.text = "Fell during: " + String(wave_info)
	var best_label := find_child("best")
	if best_label != null:
		best_label.text = "Best: " + str(BestScore.record(int(final_score)))

func _on_restart_pressed():
	get_tree().call_group("restartable", "restart");
	get_parent().remove_child(self)
	queue_free()

func _on_quit_pressed():
	get_tree().quit()
