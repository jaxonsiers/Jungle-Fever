extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if FileAccess.file_exists("user://jungle.cfg"):
		push_error("Use a fresh HOME for tests")
		quit(1)
		return
	for mode in ["duel", "hunt", "story", "resume", "defense", "rush"]:
		var level = load("res://lodge.tscn").instantiate()
		root.add_child(level)
		await process_frame
		level.menu.selected.emit(mode, true)
		await physics_frame
		await process_frame
		var game = level.get_child(-1)
		if mode in ["duel", "hunt"]:
			assert(game.players.size() == 2)
			for i in range(3):
				game.countdown = 0
				if mode == "duel":
					game.players[1].life = 0
				else:
					game.carrier = 0
				game._physics_process(0.016)
			assert(game.finished and game.winner == 0)
		elif mode == "story":
			game._feed(0)
			game._feed(1)
			game._feed(2)
			assert(game.phase == game.Phase.BAG)
			game._clear_round()
			game.guardian.position = game.stage.scrap.position
			game._interact()
			assert(game.clue)
		elif mode == "resume":
			assert(game.clue and game.round_number == 1)
			assert(game.guardian.armor.is_unlocked(&"leafweave"))
		else:
			assert(game.fight.size() == 5)
			game._roar()
			assert(game.roar_wait > 0)
			if mode == "rush":
				assert(game._boss != null)
				game.round_number = 30
				game._clear_round()
				assert(game.rush_done)
		for i in range(10):
			await physics_frame
		level.queue_free()
		await process_frame
		print("PASS ", mode)
	quit()
