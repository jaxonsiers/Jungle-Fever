extends Node3D

enum Phase {
	FEED, BAG, PEEPHOLE, WITNESS, PICKUP, TEST, RETURN, FIRST_FIGHT, BACKUP, ROUND_ONE,
	COMPLETE, FAILED, VICTORY,
}

const Art = preload("res://den_art.gd")
const DenSet = preload("res://den_set.gd")
const RoundBook = preload("res://den_rounds.gd")
const Guardian = preload("res://guardian.gd")
const DenHud = preload("res://den_hud.gd")
const DenSound = preload("res://den_sound.gd")
const Poacher = preload("res://den_poacher.gd")
const VineShot = preload("res://den_vine_shot.gd")
const VineUpgrades = preload("res://den_vine_upgrades.gd")
const VineEffects = preload("res://den_vine_effects.gd")
const PartArt = preload("res://den_vine_part_art.gd")
const Workbench = preload("res://den_vine_workbench.gd")
const Loot = preload("res://den_loot.gd")
const BAG_SPOT := Vector3(-4.6, 0, -11.12)
const CUPBOARD_SPOT := Vector3(4.72, 0, -15.49)
const REACH := 1.70
const FRONT_THRESHOLD := -8.41
const MODULE_MOUNTS := {
	&"grip": [Vector3(-0.246, -0.130, 0.015), Vector3(0, 0, -0.20), 0.29],
	&"weave": [Vector3(0.307, 0.052, 0.0), Vector3(0, PI / 2.0, 0), 0.28],
	&"seed": [Vector3(0.090, 0.171, 0.023), Vector3(0, 0.15, PI / 2.0), 0.26],
	&"binding": [Vector3(-0.102, 0.047, 0.102), Vector3(0.0, 0.22, 0.11), 0.26],
}
const FIRST_POSITIONS: Array[Vector3] = [Vector3(1.7, 0, -1.15), Vector3(-2.35, 0, 0.55)]

var mode := "story"
var profile := ConfigFile.new()
var rush_time := 0.0
var rush_done := false
var roar_wait := 0.0
var clue := false
var clue_marker: Label3D
var phase := Phase.FEED
var fed: Array[bool] = [false, false, false]
var stage := DenSet.new()
var guardian := Guardian.new()
var hud := DenHud.new()
var sound := DenSound.new()
var fight: Array[Poacher] = []
var upgrades := VineUpgrades.new()
var workbench := Workbench.new()
var loot := Loot.new()
var round_number := 1
var _drops_given := 0
var _round_total := 5
var _round_title := ""
var _round_counter := ""
var _boss: Poacher
var guardian_hp := 100
var shelter_integrity := 100
var shelter_threatened := false
var _caption := ""
var _caption_left := 0.0
var _fire_queued := false
var _fan_side := 1.0
var _shot_cooldown := 0.0
var _checkpoint := Phase.FIRST_FIGHT
var _checkpoint_position := Vector3.ZERO
var _effects := VineEffects.new()
var _gun_modules: Dictionary[StringName, MeshInstance3D] = {}
var _shot_profile: Dictionary
var _splash_seen: Dictionary[Poacher, bool] = {}


func _ready() -> void:
	add_child(stage)
	guardian.position = Vector3(0, 0.07, 5.65)
	add_child(guardian)
	add_child(hud)
	add_child(sound)
	add_child(_effects)
	_effects.prepare(sound.play_cue)
	add_child(workbench)
	add_child(loot)
	loot.part_collected.connect(_collect_upgrade)
	upgrades.changed.connect(_refresh_loadout)
	_refresh_loadout()
	workbench.closed.connect(_leave_workbench)
	guardian.interact_requested.connect(_interact)
	guardian.vine_requested.connect(_queue_vine)
	clue_marker = Art.marker(stage, stage.scrap.position + Vector3.UP, "Torn note", Color("#7feaff"))
	clue_marker.hide()
	profile.load("user://jungle.cfg")
	if mode == "story":
		if profile.has_section("story"):
			profile.erase_section("story")
			profile.save("user://jungle.cfg")
	else:
		_skip_intro()
	guardian.armor.equipment_changed.connect(func(_id: StringName) -> void: _save_break())
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if workbench.is_open() or guardian.armor.is_open():
		return
	if event.is_action_pressed("restart"):
		get_tree().call_deferred("reload_current_scene")
	elif phase == Phase.FAILED and event.is_action_pressed("interact"):
		_retry_checkpoint()
	elif event.is_action_pressed("armor") and _at_workbench():
		guardian.open_armor_menu()
	elif event.is_action_pressed("armor") and _in_fight() and roar_wait <= 0:
		_roar()
	elif phase in [Phase.COMPLETE, Phase.VICTORY] and event.is_action_pressed("next_round") and not rush_done:
		round_number += 10 if mode == "rush" else 1
		_drops_given = 0
		_checkpoint_position = guardian.position
		_start_round_one()


func _physics_process(delta: float) -> void:
	if workbench.is_open() or guardian.armor.is_open():
		return
	roar_wait = maxf(0, roar_wait - delta)
	if mode == "rush" and _in_fight():
		rush_time += delta
	_caption_left = maxf(_caption_left - delta, 0.0)
	_shot_cooldown = maxf(_shot_cooldown - delta, 0.0)
	if _fire_queued:
		_fire_queued = false
		_fire()
	if phase == Phase.RETURN and guardian.position.z > FRONT_THRESHOLD:
		_checkpoint_position = guardian.position
		_start_first_fight()
	if _in_fight():
		_advance_fight(delta)
	if _in_fight() or phase in [Phase.COMPLETE, Phase.VICTORY]:
		loot.collect_near(guardian.global_position)
	_update_hud()


func _interact() -> void:
	if workbench.is_open() or guardian.armor.is_open():
		return
	if clue_marker.visible and _within(stage.scrap.position):
		clue = true
		stage.scrap.hide()
		clue_marker.hide()
		sound.play_cue("feed")
		_say("Transfer order 01   /   Cub alive. Follow the three blue waves to the Underwater Cave.   — M.V.", 9)
		_save_break()
		return
	if _at_workbench():
		_fire_queued = false
		guardian.input_enabled = false
		workbench.open(upgrades)
		return
	match phase:
		Phase.FEED:
			var index := _near_bowl()
			if index >= 0:
				_feed(index)
		Phase.BAG:
			if _within(BAG_SPOT):
				phase = Phase.PEEPHOLE
				stage.bags.hide()
				stage.bag_marker.hide()
				stage.peephole.show()
				sound.play_cue("steps")
				_say("[Footsteps on the other side of the wall.]", 4.2)
		Phase.PEEPHOLE:
			if _at_peephole():
				_witness()
		Phase.PICKUP:
			if _within(CUPBOARD_SPOT):
				phase = Phase.TEST
				stage.cupboard.hide()
				stage.target_marker.show()
				guardian.equip_prop(stage.rusty_gun)
				guardian.position = Vector3(0.1, 0, -12.65)
				guardian.face_point(stage.target.global_position)
				_say("I stashed this here after a poacher dropped it on the last hunt.", 5.4)
		Phase.FIRST_FIGHT:
			if not stage.shelter_closed and _within(DenSet.LEVER_SPOT):
				stage.secure_shelter()
				_say("The lions are moving into the den.", 2.4)


func _at_workbench() -> bool:
	return mode != "rush" and phase in [Phase.RETURN, Phase.COMPLETE, Phase.VICTORY] and _within(DenSet.WORKBENCH_SPOT)


func _leave_workbench() -> void:
	guardian.input_enabled = true
	_save_break()


func _feed(index: int) -> void:
	fed[index] = true
	stage.bowl_markers[index].hide()
	var bowl_position := stage.bowls[index].position
	Art.ball(stage, bowl_position + Vector3(0, 0.13, 0), Vector3(0.61, 0.18, 0.57), Color("#b78352"))
	stage.lions[index].eat_at(bowl_position)
	sound.play_cue("feed")
	if fed.count(true) == fed.size():
		phase = Phase.BAG
		stage.dirt.show()
		stage.bag_marker.show()
		_say("One of the lions left a mess. The spare bags are in back.", 4.3)


func _witness() -> void:
	phase = Phase.WITNESS
	guardian.input_enabled = false
	stage.peephole.hide()
	stage.lookout.make_current()
	stage.truck.show()
	sound.play_cue("engine")
	_say("An engine. Someone's at the gate.", 2.7)
	var approach := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	approach.tween_property(stage.truck, "position:x", 8.76, 1.45)
	await approach.finished

	var destinations: Array[Vector3] = [
		Vector3(4.75, 0, -3.05), Vector3(2.2, 0, 0.1), Vector3(-1.2, 0, 2.0)
	]
	var arrivals := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for index: int in range(stage.poachers.size()):
		var poacher := stage.poachers[index]
		poacher.show()
		_face(poacher, destinations[index])
		var duration := poacher.position.distance_to(destinations[index]) / 3.0
		arrivals.tween_property(poacher, "position", destinations[index], duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sound.play_cue("steps")
	_say("Three poachers step into the clearing.", 2.4)
	await arrivals.finished

	var driver := stage.poachers[0]
	var taken_lion := stage.lions[2]
	_face(driver, taken_lion.position)
	taken_lion.freeze_motion()
	sound.play_cue("crack")
	_say("[A sharp crack. The cub is asleep!]", 2.35)
	var fall := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_property(taken_lion, "rotation:z", PI * 0.47, 0.32)
	fall.tween_property(taken_lion, "position:y", 0.22, 0.32)
	await fall.finished
	await get_tree().create_timer(0.78).timeout

	var gate := Vector3(8.15, 0, 5.93)
	_face(driver, taken_lion.position)
	var lift := driver.lift_lion(taken_lion)
	await lift.finished
	_face(driver, gate)
	var take := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	take.tween_property(driver, "position", gate, driver.position.distance_to(gate) / 2.72) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await take.finished
	taken_lion.hide()
	driver.hide()
	stage.scrap.show()
	sound.play_cue("engine")
	_say("The driver takes the cub. The other two stay behind.", 2.45)
	var leave := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	leave.tween_property(stage.truck, "position:x", 23.0, 1.65)
	for i: int in range(FIRST_POSITIONS.size()):
		var poacher := stage.poachers[i + 1]
		_face(poacher, FIRST_POSITIONS[i])
		leave.parallel().tween_property(poacher, "position", FIRST_POSITIONS[i], 1.4) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await leave.finished
	_face(stage.poachers[1], stage.lions[1].position)
	_face(stage.poachers[2], stage.lions[0].position)
	stage.truck.hide()
	await get_tree().create_timer(0.60).timeout
	guardian.position = Vector3(0.8, 0, -13.0)
	guardian.face_point(CUPBOARD_SPOT)
	guardian.camera.make_current()
	guardian.input_enabled = true
	stage.cupboard.show()
	stage.rusty_gun.show()
	phase = Phase.PICKUP
	_say("I need something to protect the other lions.", 3.4)


func _queue_vine() -> void:
	_fire_queued = true


func _fire() -> void:
	if not _is_armed() or _shot_cooldown > 0.0:
		return
	var shot := _shot_profile
	_splash_seen.clear()
	_shot_cooldown = shot["cooldown"]
	var aim := get_viewport().get_visible_rect().size * 0.5
	var eye := guardian.camera.project_ray_origin(aim)
	var forward := guardian.camera.project_ray_normal(aim)
	var sight_end := eye + forward * float(shot["range"])
	var sight := _ray(eye, sight_end)
	var muzzle := guardian.vine_origin()
	var travel: Vector3 = sight.get("position", sight_end) - muzzle
	if travel.length_squared() < 0.001:
		return
	var strands: int = shot["strands"]
	_fan_side *= -1.0
	for i: int in range(strands):
		var offset := 0.0
		if i > 0:
			var wing := float((i + 1) >> 1) / (strands - 1)
			offset = wing * (1.0 if i % 2 == 1 else -1.0) * _fan_side
		var fan := Basis(Vector3.UP, deg_to_rad(offset * float(shot["spread_degrees"])))
		# The center strand aims at the reticle; piercing strands trace past the first target.
		var reach: float = shot["range"]
		if i == 0 and int(shot["pierce"]) == 0:
			reach = travel.length() + 0.07
		_cast_strand(muzzle, fan * travel.normalized(), reach, shot)
	guardian.recoil_vine()
	sound.play_cue("vine")


func _cast_strand(origin: Vector3, direction: Vector3, reach: float, shot: Dictionary) -> void:
	var end := origin + direction * reach
	var excluded: Array[RID] = []
	var from := origin
	var drawn_to := origin
	var last_target := false
	var layers := (1 | 4) if phase == Phase.TEST else (1 | 8)
	for hit_index: int in range(int(shot["pierce"]) + 1):
		var hit := _ray(from, end, layers, excluded)
		var tip: Vector3 = hit.get("position", end)
		var collider := hit.get("collider") as Area3D
		var caught: Poacher
		last_target = false
		if collider != null and _in_fight():
			var enemy := collider.get_parent() as Poacher
			if enemy != null:
				last_target = true
				caught = _hit_enemy(enemy, int(shot["damage"]), origin, shot)
				_splash_from(enemy, tip, origin, shot)
		elif phase == Phase.TEST and collider == stage.target:
			stage.target_marker.hide()
			phase = Phase.RETURN
			_say("It works. I’m ready to protect the den.", 4.7)
		if caught != null or not last_target or hit_index == int(shot["pierce"]):
			_throw_vine(drawn_to, tip, caught, shot["visual"], not hit.is_empty())
			drawn_to = tip
		if not last_target:
			break
		excluded.append(collider.get_rid())
		from = tip + direction * 0.018
		if (end - from).dot(direction) <= 0.0:
			break


func _hit_enemy(enemy: Poacher, damage: int, origin: Vector3, shot: Dictionary) -> Poacher:
	if enemy.take_vine_hit(damage, origin):
		_drop_upgrade(enemy.global_position)
		return enemy
	if enemy.hp > 0 and float(shot["snare_seconds"]) > 0.0:
		enemy.apply_vine_slow(shot["snare_seconds"], shot["snare_factor"])
	return null


func _splash_from(direct: Poacher, tip: Vector3, origin: Vector3, shot: Dictionary) -> void:
	var radius: float = shot["splash_radius"]
	if radius <= 0.0:
		return
	if not _splash_seen.has(direct):
		_splash_seen[direct] = true
		_effects.splash(tip, radius, shot["visual"])
	var damage := maxi(1, roundi(float(shot["damage"]) * float(shot["splash_multiplier"])))
	for enemy: Poacher in fight:
		var center := enemy.global_position + Vector3.UP * 0.85
		if enemy == direct or enemy.hp <= 0 or center.distance_squared_to(tip) > radius * radius:
			continue
		if not _ray(tip, center, 1).is_empty():
			continue
		var caught := _hit_enemy(enemy, damage, origin, shot)
		if caught != null:
			_throw_vine(tip, center, caught, shot["visual"], true)


func _throw_vine(
	origin: Vector3, tip: Vector3, caught: Poacher, visual: Dictionary, impact := false
) -> void:
	var anchor := Vector3.ZERO
	if caught != null:
		var feet := caught.global_position
		var inset := VineShot.anchor_point(origin, feet)
		var ground := _ray(inset + Vector3.UP * 0.16, inset - Vector3.UP * 2.0, 1)
		var normal: Vector3 = ground.get("normal", Vector3.ZERO)
		anchor = ground["position"] if normal.dot(Vector3.UP) > 0.5 else feet
	var appearance := visual
	if impact:
		appearance = visual.duplicate()
		appearance["impact"] = true
	_effects.fire(origin, tip, caught, anchor, appearance)


func _ray(from: Vector3, to: Vector3, mask := 13, excluded: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, excluded)
	query.collide_with_areas = true
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func _drop_upgrade(at: Vector3) -> void:
	if mode == "rush":
		return
	var limit := 1 if phase == Phase.FIRST_FIGHT else 2
	if _drops_given >= limit:
		return
	var id := upgrades.next_reward(loot.pending_parts())
	if id.is_empty():
		return
	at.x = clampf(at.x, -11.36, 11.65)
	at.z = maxf(at.z, -8.0)
	loot.scatter(id, at)
	_drops_given += 1


func _collect_upgrade(id: StringName) -> void:
	if upgrades.unlock(id):
		_save_break()
		sound.play_cue("feed")
		_say("Recovered %s. Use the workbench between rounds." % upgrades.get_part(id)["name"], 4.0)


func _refresh_loadout() -> void:
	_shot_profile = upgrades.stats()
	for slot: StringName in VineUpgrades.SLOT_ORDER:
		var id := upgrades.equipped(slot)
		var existing := _gun_modules.get(slot) as MeshInstance3D
		if existing != null and existing.name == id:
			continue
		if existing != null:
			stage.rusty_gun.remove_child(existing)
			existing.queue_free()
			_gun_modules.erase(slot)
		if id.is_empty():
			continue
		var module := PartArt.create(id)
		if module == null:
			continue
		var mount: Array = MODULE_MOUNTS[slot]
		module.name = id
		module.position = mount[0]
		module.rotation = mount[1]
		module.scale = Vector3.ONE * float(mount[2])
		stage.rusty_gun.add_child(module)
		_gun_modules[slot] = module


func _start_first_fight() -> void:
	phase = Phase.FIRST_FIGHT
	_checkpoint = phase
	stage.reset_shelter()
	guardian_hp = 100
	shelter_integrity = 100
	fight.clear()
	_boss = null
	for i: int in range(FIRST_POSITIONS.size()):
		var poacher := stage.poachers[i + 1]
		poacher.enlist(FIRST_POSITIONS[i], 24, i == 0, 0.48 + i * 0.32)
		fight.append(poacher)
	sound.play_cue("radio")
	_say("One just called for backup. I need to close the lions' shelter.", 3.8)


func _bring_backup() -> void:
	phase = Phase.BACKUP
	_drops_given = 0
	sound.play_cue("engine")
	_say("[An engine approaches the outer gate.]", 2.6)
	await stage.bring_backup_truck()
	_checkpoint_position = guardian.position
	_start_round_one()


func _start_round_one() -> void:
	phase = Phase.ROUND_ONE
	roar_wait = 0
	_checkpoint = phase
	guardian_hp = 100
	shelter_integrity = 100
	shelter_threatened = false
	stage.depart_backup_truck()
	var expanded := stage.extend_trail(round_number)
	stage.enlist_backup(round_number)
	fight.assign(stage.backups)
	_round_total = fight.size()
	_boss = null
	for enemy: Poacher in fight:
		if enemy.is_boss():
			_boss = enemy
			break
	var plan := RoundBook.info(round_number)
	_round_title = plan["title"]
	_round_counter = "Round %d / %d" % [round_number, RoundBook.CAMPAIGN_ROUNDS]
	if round_number > RoundBook.CAMPAIGN_ROUNDS:
		_round_counter = "Endless · Round %d" % round_number
	var briefing: String = plan["brief"]
	if expanded:
		briefing = "The southern trail opens farther. " + briefing
	_say(briefing, 6.4 if _boss != null else 5.0)


func _advance_fight(delta: float) -> void:
	shelter_threatened = false
	var outside := guardian.position.z > FRONT_THRESHOLD
	for enemy: Poacher in fight:
		if enemy.hp <= 0:
			continue
		if phase == Phase.ROUND_ONE and enemy.position.x > 11.48:
			var gate_lane := Vector3(9.74, 0, clampf(enemy.position.z, 4.98, 8.18))
			enemy.swing_at(gate_lane, false, delta, fight)
			continue
		if enemy.targets_shelter:
			shelter_threatened = shelter_threatened or enemy.position.distance_to(DenSet.SHELTER_LATCH) < 1.70
			if enemy.swing_at(DenSet.SHELTER_LATCH, true, delta, fight):
				shelter_integrity = maxi(shelter_integrity - enemy.shelter_attack_damage(stage.shelter_closed), 0)
				sound.play_cue("hit")
		else:
			var destination := guardian.position if outside else Vector3(-2.5, 0, -7.45)
			var route := _den_approach(enemy, destination)
			if enemy.swing_at(route, outside and route == destination, delta, fight):
				guardian_hp = maxi(guardian_hp - guardian.damage_after_armor(enemy.attack_damage), 0)
				sound.play_cue("hit")
	if guardian_hp == 0 or shelter_integrity == 0:
		phase = Phase.FAILED
		guardian.input_enabled = false
		shelter_threatened = false
		_say("The guardian fell." if guardian_hp == 0 else "The poachers breached the den.", 6.0)
		return
	if fight.any(func(enemy: Poacher) -> bool: return enemy.hp > 0 or enemy.finishing):
		return
	if phase == Phase.FIRST_FIGHT:
		if stage.shelter_ready:
			_bring_backup()
	else:
		_clear_round()


func _clear_round() -> void:
	if mode == "rush":
		phase = Phase.COMPLETE
		if round_number == 30:
			rush_done = true
			var best := minf(rush_time, float(profile.get_value("records", "rush", INF)))
			profile.set_value("records", "rush", best)
			profile.save("user://jungle.cfg")
			_say("Boss Rush cleared in %.2f s     /     Best %.2f s" % [rush_time, best], 15)
		return
	if mode == "story" and not clue:
		clue_marker.show()
	if round_number == RoundBook.CAMPAIGN_ROUNDS:
		phase = Phase.VICTORY
		_save_break()
		_say("The siege is over. Both lions are safe.", 8.0)
		return
	phase = Phase.COMPLETE
	var earned := guardian.armor.unlock_next()
	_save_break()
	if not earned.is_empty():
		_say("New guardian protection is available at the workbench.", 6.0)
	elif not loot.pending_parts().is_empty():
		_say("Pick up the dropped gear before the next round.", 5.0)
	else:
		_say("", 0.0)


func _den_approach(enemy: Poacher, destination: Vector3) -> Vector3:
	var entering := destination.z < -4.74 and absf(destination.x - DenSet.SHELTER_LATCH.x) < 1.28
	if not entering or enemy.position.z < -4.43:
		return destination
	var entrance := DenSet.SHELTER_LATCH
	if (enemy.position - entrance).length_squared() >= 0.67 * 0.67:
		return entrance
	if stage.shelter_closed:
		return entrance
	return destination


func _retry_checkpoint() -> void:
	_effects.clear()
	guardian.position = _checkpoint_position
	guardian.velocity = Vector3.ZERO
	guardian.input_enabled = true
	_shot_cooldown = 0.0
	shelter_threatened = false
	if _checkpoint == Phase.ROUND_ONE:
		_start_round_one()
	else:
		_start_first_fight()


func _in_fight() -> bool:
	return phase == Phase.FIRST_FIGHT or phase == Phase.ROUND_ONE


func _is_armed() -> bool:
	return phase == Phase.TEST or phase == Phase.RETURN or _in_fight()


func _enemies_left() -> int:
	var count := 0
	for enemy: Poacher in fight:
		if enemy.hp > 0:
			count += 1
	return count


func _within(at: Vector3) -> bool:
	var offset := guardian.position - at
	offset.y = 0.0
	return offset.length_squared() <= REACH * REACH


func _near_bowl() -> int:
	for index: int in range(fed.size()):
		if not fed[index] and _within(stage.bowls[index].position):
			return index
	return -1


func _at_peephole() -> bool:
	var aperture := DenSet.PEEPHOLE_SPOT
	return guardian.position.z < aperture.z and _within(aperture)


func _face(actor: Node3D, destination: Vector3) -> void:
	var offset := destination - actor.position
	actor.rotation.y = atan2(-offset.x, -offset.z)


func _say(line: String, duration: float) -> void:
	_caption = line
	_caption_left = duration


func _update_hud() -> void:
	var objective := ""
	var prompt := ""
	var round_detail := ""
	match phase:
		Phase.FEED:
			objective = "Feed the lions  ·  %d of 3" % fed.count(true)
			if _near_bowl() >= 0:
				prompt = "E  ·  Fill feeding bowl"
		Phase.BAG:
			objective = "Get a cleanup bag from the back hollow"
			if _within(BAG_SPOT):
				prompt = "E  ·  Take a bag"
		Phase.PEEPHOLE:
			objective = "Look through the peephole"
			if _at_peephole():
				prompt = "E  ·  Look through peephole"
		Phase.PICKUP:
			objective = "Search the supply cupboard"
			if _within(CUPBOARD_SPOT):
				prompt = "E  ·  Pick up the rusty vine gun"
		Phase.TEST:
			objective = "Fire a vine at the wooden target"
		Phase.RETURN:
			objective = "Return to the clearing to protect the lions"
		Phase.FIRST_FIGHT:
			var remaining := _enemies_left()
			objective = "First fight  ·  %d of 2 poachers left" % remaining
			if not stage.shelter_closed:
				if remaining == 0:
					objective = "Close the den gate"
				if _within(DenSet.LEVER_SPOT):
					prompt = "E  ·  Close the den gate"
			elif remaining == 0 and not stage.shelter_ready:
				objective = "Wait until both lions reach the den"
		Phase.BACKUP:
			objective = "Backup headlights at the rocky pass"
		Phase.ROUND_ONE:
			objective = _round_title
			round_detail = "%s  ·  %d of %d poachers left" % [_round_counter, _enemies_left(), _round_total]
		Phase.COMPLETE:
			objective = "Round %d cleared" % round_number
			round_detail = _round_title
			prompt = "Enter  ·  Start Round %d" % (round_number + 1)
		Phase.VICTORY:
			objective = "Lion’s Den defended"
			round_detail = "All %d rounds cleared" % RoundBook.CAMPAIGN_ROUNDS
			prompt = "Enter  ·  Continue in endless mode"
		Phase.FAILED:
			objective = "Shelter breached" if shelter_integrity == 0 else "Guardian defeated"
			if _checkpoint == Phase.ROUND_ONE:
				round_detail = "%s  ·  %s" % [_round_counter, _round_title]
			prompt = "E  ·  Retry this fight"
	if mode == "rush":
		round_detail = "Boss Rush   ·   %d / 3   ·   %.1f s" % [round_number / 10, rush_time]
		if phase == Phase.COMPLETE:
			prompt = "M  ·  Return to menu" if rush_done else "Enter  ·  Next boss"
			objective = "Boss Rush complete" if rush_done else "Encounter cleared"
	elif clue_marker.visible and phase in [Phase.COMPLETE, Phase.VICTORY]:
		objective = "Read the note by the pass"
		if _within(stage.scrap.position):
			prompt = "E   ·   Read the torn note"
	if _in_fight():
		round_detail += "   ·   Q Roar " + ("ready" if roar_wait <= 0 else "%d s" % ceili(roar_wait))
	stage.bench_marker.visible = mode != "rush" and phase in [Phase.RETURN, Phase.COMPLETE, Phase.VICTORY]
	if _at_workbench():
		prompt = "E  ·  Vine gun upgrades     Q  ·  Armor"
		if phase == Phase.COMPLETE:
			prompt = "E  Workbench   ·   Q  Armor   ·   Enter  Next round"
		elif phase == Phase.VICTORY:
			prompt = "E  Workbench   ·   Q  Armor   ·   Enter  Endless"
	hud.update_hud(
		objective, prompt, _caption if _caption_left > 0.0 else "",
		phase == Phase.WITNESS, _is_armed(), round_detail
	)
	hud.update_fight(
		_in_fight() or phase in [Phase.BACKUP, Phase.COMPLETE, Phase.FAILED, Phase.VICTORY],
		guardian_hp, shelter_integrity, stage.shelter_closed, shelter_threatened
	)
	_update_boss_hud()


func _update_boss_hud() -> void:
	if phase != Phase.ROUND_ONE or _boss == null or (_boss.hp <= 0 and not _boss.finishing):
		hud.update_boss("", 0, 1, "")
		return
	var status := _boss.attack_cue()
	if _boss.finishing:
		status = "Defeated"
	elif not _boss.is_visible_in_tree():
		status = "Approaching through the pass"
	elif status.is_empty() and _boss.shield_hp > 0:
		status = "Front guard · %d" % _boss.shield_hp
	hud.update_boss(_boss.display_name(), _boss.hp, _boss.max_hp, status)


func _skip_intro() -> void:
	for marker in stage.bowl_markers:
		marker.hide()
	stage.lions[2].hide()
	stage.bag_marker.hide()
	stage.secure_shelter()
	guardian.equip_prop(stage.rusty_gun)
	guardian.position = Vector3(-3, 0.1, 1)
	guardian.face_point(Vector3(10, 1, 6))
	_checkpoint_position = guardian.position
	if mode == "resume":
		round_number = int(profile.get_value("story", "round", 1))
		upgrades.restore(profile.get_value("story", "parts", {}))
		for i in range(mini(5, round_number)):
			guardian.armor.unlock_next()
		guardian.armor.equip(profile.get_value("story", "armor", &""))
		clue = profile.get_value("story", "clue", false)
		stage.scrap.visible = not clue
		clue_marker.visible = not clue
		for item in profile.get_value("story", "drops", []):
			loot.scatter(item, Vector3(-2, 0, 0))
		mode = "story"
		phase = Phase.COMPLETE
		stage.extend_trail(round_number)
		_round_title = RoundBook.info(round_number)["title"]
		return
	if mode == "rush":
		round_number = 10
		for id in [&"twin_weave", &"barbed_shoot", &"fastroot_grip", &"deepgrain_knot"]:
			upgrades.unlock(id)
			upgrades.equip(id)
	_start_round_one()


func _save_break() -> void:
	if mode != "story" or phase not in [Phase.COMPLETE, Phase.VICTORY]:
		return
	profile.set_value("story", "round", round_number)
	profile.set_value("story", "parts", upgrades.serialize())
	profile.set_value("story", "armor", guardian.armor.equipped_id)
	profile.set_value("story", "clue", clue)
	profile.set_value("story", "drops", loot.pending_parts())
	if profile.save("user://jungle.cfg") != OK:
		_say("Could not save this checkpoint.", 5)


func _roar() -> void:
	roar_wait = 9.0
	sound.play_cue("pull")
	_effects.splash(guardian.position, 6.0, _shot_profile["visual"])
	for enemy in fight:
		if enemy.hp > 0 and guardian.position.distance_to(enemy.position) <= 6:
			enemy.apply_vine_slow(2.5, 0.18)
	_say("Lion roar   ·   Nearby poachers slowed", 1.5)
