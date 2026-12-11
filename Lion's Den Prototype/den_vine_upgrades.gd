extends RefCounted

signal changed

const SLOT_ORDER: Array[StringName] = [&"grip", &"weave", &"seed", &"binding"]
const SLOT_LABELS := {
	&"grip": "Grip",
	&"weave": "Guide",
	&"seed": "Ammo",
	&"binding": "Binding",
}
const SLOT_PARTS := {
	&"grip": [&"fastroot_grip", &"stonebark_grip", &"longstem_grip", &"reed_grip", &"runebud_grip"],
	&"weave": [&"twin_weave", &"bramble_fan", &"needle_weave", &"trellis_loop", &"longwire_weave"],
	&"seed": [&"barbed_shoot", &"pollen_pod", &"rime_creeper", &"glassvine_seed", &"sunleaf_seed"],
	&"binding": [&"sap_knot", &"creekstone_knot", &"burstbloom_knot", &"deepgrain_knot", &"wildseed_knot"],
}
const DEFAULT_VISUAL := {
	"color": Color("#426833"),
	"highlight": Color("#93bc53"),
	"width": 1.0,
	"style": &"leaf",
}

# Each group of four introduces a part in every slot. The first drops let a
# player try multi-strand, control, damage, and a faster cycle right away.
const REWARD_ORDER: Array[StringName] = [
	&"twin_weave", &"rime_creeper", &"fastroot_grip", &"deepgrain_knot",
	&"pollen_pod", &"reed_grip", &"needle_weave", &"sap_knot",
	&"stonebark_grip", &"barbed_shoot", &"creekstone_knot", &"bramble_fan",
	&"glassvine_seed", &"trellis_loop", &"longstem_grip", &"burstbloom_knot",
	&"wildseed_knot", &"sunleaf_seed", &"longwire_weave", &"runebud_grip",
]

const PARTS := {
	&"fastroot_grip": {
		"slot": &"grip", "name": "Fastroot Grip", "type": "Hooked hardwood handle",
		"description": "Refreshes 21% sooner. Each strand deals 1 less damage.",
		"mods": {"cooldown_scale": 0.79, "damage_add": -1},
	},
	&"stonebark_grip": {
		"slot": &"grip", "name": "Stonebark Grip", "type": "Stone-inlaid bark handle",
		"description": "Adds 4 damage per strand. Takes 19% longer to regrow.",
		"mods": {"damage_add": 4, "cooldown_scale": 1.19, "width_scale": 1.08},
	},
	&"longstem_grip": {
		"slot": &"grip", "name": "Longstem Grip", "type": "Brass-capped cane handle",
		"description": "Adds 7 meters of reach with an 8% slower regrow.",
		"mods": {"range_add": 7.0, "cooldown_scale": 1.08},
	},
	&"reed_grip": {
		"slot": &"grip", "name": "Steady Reed Grip", "type": "Bound reed handle",
		"description": "Narrows wide shots by 8 degrees and refreshes 5% sooner.",
		"mods": {"spread_add": -8.0, "cooldown_scale": 0.95},
	},
	&"runebud_grip": {
		"slot": &"grip", "name": "Runebud Grip", "type": "Bud-inlaid forked handle",
		"description": "Adds 2 damage and refreshes 12% sooner. Loses 4 meters of reach.",
		"mods": {"damage_add": 2, "cooldown_scale": 0.88, "range_add": -4.0},
	},
	&"twin_weave": {
		"slot": &"weave", "name": "Twin Weave", "type": "Twin copper guide loops",
		"description": "Adds a strand over a narrow fan. Each deals 74% damage and regrows 10% slower.",
		"mods": {"strands_add": 1, "spread_add": 7.0, "damage_scale": 0.74, "cooldown_scale": 1.10, "width_scale": 0.92},
		"visual": {"path": &"twine"},
	},
	&"bramble_fan": {
		"slot": &"weave", "name": "Bramble Fan", "type": "Three-prong bramble guide",
		"description": "Adds two strands for close crowds. Each deals 55% damage and regrows 16% slower.",
		"mods": {"strands_add": 2, "spread_add": 18.0, "damage_scale": 0.55, "cooldown_scale": 1.16, "range_add": -2.0, "width_scale": 0.83},
		"visual": {"path": &"fan"},
	},
	&"needle_weave": {
		"slot": &"weave", "name": "Needle Weave", "type": "Steel weaving shuttle",
		"description": "Continues through one extra attacker. Adds 3 meters of reach and regrows 12% slower.",
		"mods": {"pierce_add": 1, "range_add": 3.0, "cooldown_scale": 1.12, "width_scale": 0.86},
		"visual": {"path": &"needle"},
	},
	&"trellis_loop": {
		"slot": &"weave", "name": "Trellis Loop", "type": "Braided lattice ring",
		"description": "Bounces sap onto nearby attackers within 1.9 meters. Loses 3 meters of reach.",
		"mods": {"splash_radius_add": 1.9, "splash_add": 0.06, "range_add": -3.0, "cooldown_scale": 1.12, "width_scale": 1.12},
		"visual": {"path": &"loop"},
	},
	&"longwire_weave": {
		"slot": &"weave", "name": "Longwire Weave", "type": "Wire spool",
		"description": "Sends a narrow strand 9 meters farther for 2 extra damage. Regrows 10% slower.",
		"mods": {"range_add": 9.0, "damage_add": 2, "cooldown_scale": 1.10, "width_scale": 0.78},
		"visual": {"path": &"longwire"},
	},
	&"barbed_shoot": {
		"slot": &"seed", "name": "Barbed Shoot", "type": "Thorned seed capsule",
		"description": "Rust-colored thorns add 4 damage. Regrows 12% slower.",
		"mods": {"damage_add": 4, "cooldown_scale": 1.12},
		"visual": {"color": Color("#763f2a"), "highlight": Color("#f1a656"), "style": &"thorn", "width": 1.14},
	},
	&"pollen_pod": {
		"slot": &"seed", "name": "Pollen Pod", "type": "Pollen-filled flower pod",
		"description": "Bursts over 2.1 meters around a hit. Each strand deals 2 less direct damage.",
		"mods": {"splash_radius_add": 2.1, "splash_add": 0.08, "damage_add": -2},
		"visual": {"color": Color("#8c5686"), "highlight": Color("#efb9cb"), "style": &"bloom", "width": 1.09},
	},
	&"rime_creeper": {
		"slot": &"seed", "name": "Rime Creeper", "type": "Frosted vine cutting",
		"description": "Icy blue creepers halve an attacker’s movement for about one second.",
		"mods": {"snare_add": 0.95, "snare_factor": 0.50, "cooldown_scale": 1.05},
		"visual": {"color": Color("#237678"), "highlight": Color("#a4eddc"), "style": &"rime", "width": 0.99},
	},
	&"glassvine_seed": {
		"slot": &"seed", "name": "Glassvine Seed", "type": "Faceted crystal seed",
		"description": "Passes through one extra attacker and reaches 2 meters farther. Deals 1 less damage.",
		"mods": {"pierce_add": 1, "range_add": 2.0, "damage_add": -1, "cooldown_scale": 1.08},
		"visual": {"color": Color("#545584"), "highlight": Color("#b9b8f4"), "style": &"glass", "width": 0.84},
	},
	&"sunleaf_seed": {
		"slot": &"seed", "name": "Sunleaf Seed", "type": "Golden winged seed",
		"description": "A thick golden vine deals 6 extra damage and regrows 26% slower.",
		"mods": {"damage_add": 6, "cooldown_scale": 1.26},
		"visual": {"color": Color("#996e30"), "highlight": Color("#f0cf70"), "style": &"sun", "width": 1.30},
	},
	&"sap_knot": {
		"slot": &"binding", "name": "Sap Knot", "type": "Amber resin clasp",
		"description": "Refreshes 7% sooner and adds 2 damage. Loses 2 meters of reach.",
		"mods": {"damage_add": 2, "cooldown_scale": 0.93, "range_add": -2.0},
	},
	&"creekstone_knot": {
		"slot": &"binding", "name": "Creekstone Knot", "type": "River pebble lashing",
		"description": "Slows movement by 32% for a short time. Also extends Rime Creeper’s snare.",
		"mods": {"snare_add": 0.65, "snare_factor": 0.68, "cooldown_scale": 0.97},
	},
	&"burstbloom_knot": {
		"slot": &"binding", "name": "Burstbloom Knot", "type": "Bloom-bound wicker cup",
		"description": "Adds a small burst or widens an existing one by 0.9 meters.",
		"mods": {"splash_radius_add": 0.9, "splash_add": 0.09, "cooldown_scale": 1.04, "width_scale": 1.06},
	},
	&"deepgrain_knot": {
		"slot": &"binding", "name": "Deepgrain Knot", "type": "Corded hardwood toggle",
		"description": "Adds 3 damage and 2 meters of reach. Regrows 11% slower.",
		"mods": {"damage_add": 3, "range_add": 2.0, "cooldown_scale": 1.11},
	},
	&"wildseed_knot": {
		"slot": &"binding", "name": "Wildseed Knot", "type": "Three-seed cord charm",
		"description": "Splits a shot into one extra strand. Each deals 84% damage and regrows 16% slower.",
		"mods": {"strands_add": 1, "spread_add": 6.0, "damage_scale": 0.84, "cooldown_scale": 1.16, "width_scale": 0.9},
	},
}

var _owned: Dictionary = {}
var _equipped: Dictionary = {}
var _claimed_waves: Dictionary = {}


func get_part(id: StringName) -> Dictionary:
	if not PARTS.has(id):
		return {}
	var entry: Dictionary = PARTS[id].duplicate(true)
	entry["id"] = id
	return entry


func has_part(id: StringName) -> bool:
	return _owned.has(id)


func equipped(slot: StringName) -> StringName:
	return _equipped.get(slot, &"")


func unlocked_count() -> int:
	return _owned.size()


func equip(id: StringName) -> bool:
	if not _owned.has(id) or not PARTS.has(id):
		return false
	var slot: StringName = PARTS[id]["slot"]
	if equipped(slot) == id:
		return true
	_equipped[slot] = id
	changed.emit()
	return true


func clear_slot(slot: StringName) -> bool:
	if not _equipped.erase(slot):
		return false
	changed.emit()
	return true


func next_reward(excluding: Array = []) -> StringName:
	for id: StringName in REWARD_ORDER:
		if not _owned.has(id) and not excluding.has(id) and not excluding.has(String(id)):
			return id
	return &""


func unlock(id: StringName) -> bool:
	if not PARTS.has(id) or _owned.has(id):
		return false
	_owned[id] = true
	changed.emit()
	return true


func claim_wave_reward(wave: int) -> StringName:
	if wave < 0 or _claimed_waves.has(wave):
		return &""
	var id := next_reward()
	if id.is_empty():
		return &""
	_claimed_waves[wave] = true
	unlock(id)
	return id


func stats() -> Dictionary:
	var damage_add := 0
	var damage_scale := 1.0
	var cooldown := 0.36
	var reach := 18.0
	var strands := 1
	var spread := 4.0
	var pierce := 0
	var splash_radius := 0.0
	var splash_multiplier := 0.38
	var snare_seconds := 0.0
	var snare_factor := 1.0
	var width := 1.0
	var visual: Dictionary = DEFAULT_VISUAL.duplicate()
	for slot: StringName in SLOT_ORDER:
		var id := equipped(slot)
		if id.is_empty():
			continue
		var part: Dictionary = PARTS[id]
		var mods: Dictionary = part["mods"]
		damage_add += int(mods.get("damage_add", 0))
		damage_scale *= float(mods.get("damage_scale", 1.0))
		cooldown *= float(mods.get("cooldown_scale", 1.0))
		reach += float(mods.get("range_add", 0.0))
		strands += int(mods.get("strands_add", 0))
		spread += float(mods.get("spread_add", 0.0))
		pierce += int(mods.get("pierce_add", 0))
		splash_radius += float(mods.get("splash_radius_add", 0.0))
		splash_multiplier += float(mods.get("splash_add", 0.0))
		snare_seconds += float(mods.get("snare_add", 0.0))
		snare_factor = minf(snare_factor, float(mods.get("snare_factor", 1.0)))
		width *= float(mods.get("width_scale", 1.0))
		if part.has("visual"):
			visual.merge(part["visual"], true)
	visual["width"] = clampf(float(visual.get("width", 1.0)) * width, 0.62, 1.65)
	return {
		"damage": clampi(roundi((14 + damage_add) * damage_scale), 4, 32),
		"cooldown": clampf(cooldown, 0.19, 0.78),
		"range": clampf(reach, 9.0, 39.0),
		"strands": clampi(strands, 1, 5),
		"spread_degrees": clampf(spread, 4.0, 38.0) if strands > 1 else 0.0,
		"pierce": clampi(pierce, 0, 2),
		"splash_radius": clampf(splash_radius, 0.0, 4.0),
		"splash_multiplier": clampf(splash_multiplier, 0.0, 0.58),
		"snare_seconds": clampf(snare_seconds, 0.0, 1.60),
		"snare_factor": snare_factor,
		"visual": visual,
	}


func serialize() -> Dictionary:
	var owned: Array[String] = []
	for id: StringName in REWARD_ORDER:
		if _owned.has(id):
			owned.append(String(id))
	var active := {}
	for slot: StringName in SLOT_ORDER:
		if _equipped.has(slot):
			active[String(slot)] = String(_equipped[slot])
	var claimed := _claimed_waves.keys()
	claimed.sort()
	return {"owned": owned, "equipped": active, "claimed_waves": claimed}


func restore(data: Dictionary) -> void:
	_owned.clear()
	_equipped.clear()
	_claimed_waves.clear()
	var owned: Variant = data.get("owned", [])
	if owned is Array:
		for item: Variant in owned:
			if item is String or item is StringName:
				var id := StringName(item)
				if PARTS.has(id):
					_owned[id] = true
	var active: Variant = data.get("equipped", {})
	if active is Dictionary:
		for slot: StringName in SLOT_ORDER:
			var value: Variant = active.get(String(slot), &"")
			if value is String or value is StringName:
				var id := StringName(value)
				if _owned.has(id) and PARTS[id]["slot"] == slot:
					_equipped[slot] = id
	var claimed: Variant = data.get("claimed_waves", [])
	if claimed is Array:
		for item: Variant in claimed:
			if (item is int or item is float) and item >= 0 and is_equal_approx(float(item), floorf(float(item))):
				_claimed_waves[int(item)] = true
	changed.emit()
