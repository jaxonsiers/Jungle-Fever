extends RefCounted

const CAMPAIGN_ROUNDS := 35
const MAX_ACTIVE := 8
const Profiles = preload("res://den_poacher_profiles.gd")
const BOSSES: Array[StringName] = [&"boss_warden", &"boss_breaker", &"boss_overseer"]

# These index the east pass positions in DenSet.BACKUP_SPOTS.
enum Pad { NORTH, SOUTH, MID_NORTH, MID_SOUTH, CENTER, REAR_NORTH, REAR_SOUTH, REAR_CENTER }
const GUARDIAN := false
const SHELTER := true

# Each unit lists its profile, arrival pad, delay in seconds, and target.
const CAMPAIGN := [
	{
		"title": "Headlights at the Pass",
		"brief": "Two poachers arrive first. Listen for three more at the pass.",
		"health": 30,
		"units": [
			[&"standard", Pad.NORTH, 0.30, SHELTER],
			[&"standard", Pad.SOUTH, 0.46, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 1.65, GUARDIAN],
			[&"standard", Pad.MID_SOUTH, 1.99, GUARDIAN],
			[&"standard", Pad.CENTER, 2.33, GUARDIAN],
		],
	},
	{
		"title": "Fast Feet",
		"brief": "Runners spread across the pass while a poacher heads for the shelter.",
		"health": 31,
		"units": [
			[&"runner", Pad.NORTH, 0.23, GUARDIAN],
			[&"runner", Pad.SOUTH, 0.39, GUARDIAN],
			[&"standard", Pad.CENTER, 1.34, SHELTER],
			[&"standard", Pad.MID_SOUTH, 1.72, GUARDIAN],
			[&"runner", Pad.REAR_NORTH, 2.68, GUARDIAN],
		],
	},
	{
		"title": "The Shield Line",
		"brief": "A shield pair leads down the middle. The others follow after a pause.",
		"health": 34,
		"units": [
			[&"shieldbearer", Pad.CENTER, 0.24, GUARDIAN],
			[&"shieldbearer", Pad.MID_NORTH, 0.44, GUARDIAN],
			[&"standard", Pad.NORTH, 2.02, SHELTER],
			[&"runner", Pad.SOUTH, 2.30, GUARDIAN],
			[&"standard", Pad.REAR_CENTER, 2.62, GUARDIAN],
		],
	},
	{
		"title": "Running Start",
		"brief": "A charger draws you south. A second charger waits at the other edge.",
		"health": 36,
		"units": [
			[&"charger", Pad.SOUTH, 0.27, GUARDIAN],
			[&"runner", Pad.CENTER, 0.64, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 1.28, SHELTER],
			[&"runner", Pad.MID_SOUTH, 2.05, GUARDIAN],
			[&"charger", Pad.REAR_NORTH, 3.31, GUARDIAN],
		],
	},
	{
		"title": "Fire from the Brush",
		"brief": "Bursters hang back on both sides while a runner closes in.",
		"health": 39,
		"units": [
			[&"runner", Pad.CENTER, 0.25, GUARDIAN],
			[&"burster", Pad.MID_NORTH, 0.67, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 0.90, GUARDIAN],
			[&"standard", Pad.NORTH, 1.82, SHELTER],
			[&"shieldbearer", Pad.SOUTH, 2.18, GUARDIAN],
			[&"standard", Pad.REAR_CENTER, 2.64, GUARDIAN],
		],
	},
	{
		"title": "Rattle the Gate",
		"brief": "The first rush covers a breaker approaching the lions' gate.",
		"health": 42,
		"units": [
			[&"charger", Pad.CENTER, 0.25, GUARDIAN],
			[&"runner", Pad.SOUTH, 0.49, GUARDIAN],
			[&"breaker", Pad.NORTH, 1.65, SHELTER],
			[&"shieldbearer", Pad.MID_NORTH, 1.83, GUARDIAN],
			[&"standard", Pad.MID_SOUTH, 2.32, GUARDIAN],
			[&"runner", Pad.REAR_CENTER, 3.20, GUARDIAN],
		],
	},
	{
		"title": "Tangled Ground",
		"brief": "A snarer tries to hold you in place while three runners fan out.",
		"health": 44,
		"units": [
			[&"snarer", Pad.CENTER, 0.28, GUARDIAN],
			[&"runner", Pad.NORTH, 0.61, GUARDIAN],
			[&"runner", Pad.SOUTH, 0.86, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 1.54, SHELTER],
			[&"runner", Pad.REAR_SOUTH, 2.33, GUARDIAN],
			[&"snarer", Pad.REAR_CENTER, 3.57, GUARDIAN],
		],
	},
	{
		"title": "Radio Relay",
		"brief": "A captain rallies a pair of rushers behind the first shield.",
		"health": 46,
		"units": [
			[&"shieldbearer", Pad.CENTER, 0.24, GUARDIAN],
			[&"captain", Pad.MID_SOUTH, 0.61, GUARDIAN],
			[&"charger", Pad.SOUTH, 0.91, GUARDIAN],
			[&"runner", Pad.NORTH, 1.13, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 2.89, SHELTER],
			[&"burster", Pad.REAR_SOUTH, 3.41, GUARDIAN],
		],
	},
	{
		"title": "Second Wind",
		"brief": "A mender follows the shieldbearers and keeps the gate breaker fighting.",
		"health": 49,
		"units": [
			[&"shieldbearer", Pad.CENTER, 0.28, GUARDIAN],
			[&"breaker", Pad.NORTH, 0.98, SHELTER],
			[&"shieldbearer", Pad.MID_NORTH, 1.17, GUARDIAN],
			[&"mender", Pad.REAR_NORTH, 1.64, GUARDIAN],
			[&"burster", Pad.SOUTH, 2.83, GUARDIAN],
			[&"standard", Pad.REAR_CENTER, 3.36, GUARDIAN],
		],
	},
	{
		"title": "The Warden Arrives",
		"brief": "The Warden enters between two escorts. A late runner heads for the shelter.",
		"health": 51,
		"units": [
			[&"shieldbearer", Pad.NORTH, 0.28, GUARDIAN],
			[&"shieldbearer", Pad.SOUTH, 0.48, GUARDIAN],
			[&"boss_warden", Pad.CENTER, 0.94, GUARDIAN],
			[&"runner", Pad.MID_NORTH, 2.90, SHELTER],
			[&"standard", Pad.REAR_SOUTH, 3.43, GUARDIAN],
		],
	},
	{
		"title": "Crossfire",
		"brief": "Two bursts from the north get your attention before the south side fills in.",
		"health": 53,
		"units": [
			[&"burster", Pad.NORTH, 0.22, GUARDIAN],
			[&"burster", Pad.MID_NORTH, 0.66, GUARDIAN],
			[&"runner", Pad.CENTER, 1.30, SHELTER],
			[&"charger", Pad.SOUTH, 2.08, GUARDIAN],
			[&"snarer", Pad.MID_SOUTH, 2.53, GUARDIAN],
			[&"standard", Pad.REAR_SOUTH, 3.82, GUARDIAN],
		],
	},
	{
		"title": "Three Quick Steps",
		"brief": "Short bursts of runners cross the pass, then a charger brings up the rear.",
		"health": 54,
		"units": [
			[&"runner", Pad.SOUTH, 0.22, GUARDIAN],
			[&"runner", Pad.NORTH, 0.40, GUARDIAN],
			[&"runner", Pad.CENTER, 1.35, SHELTER],
			[&"runner", Pad.MID_SOUTH, 1.51, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 2.30, GUARDIAN],
			[&"runner", Pad.REAR_NORTH, 2.62, GUARDIAN],
			[&"charger", Pad.REAR_CENTER, 3.36, GUARDIAN],
		],
	},
	{
		"title": "The Snare Net",
		"brief": "Three snare groups take turns. The middle one brings a shield.",
		"health": 55,
		"units": [
			[&"snarer", Pad.NORTH, 0.34, GUARDIAN],
			[&"runner", Pad.MID_NORTH, 0.58, GUARDIAN],
			[&"shieldbearer", Pad.CENTER, 1.65, GUARDIAN],
			[&"snarer", Pad.REAR_CENTER, 1.88, GUARDIAN],
			[&"standard", Pad.SOUTH, 2.64, SHELTER],
			[&"snarer", Pad.MID_SOUTH, 3.96, GUARDIAN],
			[&"runner", Pad.REAR_SOUTH, 4.25, GUARDIAN],
		],
	},
	{
		"title": "Heavy Company",
		"brief": "A breaker and a shieldbearer both push toward the gate.",
		"health": 57,
		"units": [
			[&"breaker", Pad.NORTH, 0.29, SHELTER],
			[&"shieldbearer", Pad.CENTER, 0.51, SHELTER],
			[&"burster", Pad.MID_NORTH, 0.85, GUARDIAN],
			[&"mender", Pad.REAR_NORTH, 1.65, GUARDIAN],
			[&"charger", Pad.SOUTH, 2.94, GUARDIAN],
			[&"standard", Pad.MID_SOUTH, 3.26, GUARDIAN],
		],
	},
	{
		"title": "Quiet Before the Rush",
		"brief": "Two scouts come early. A full second group follows after the lull.",
		"health": 59,
		"units": [
			[&"runner", Pad.NORTH, 0.22, GUARDIAN],
			[&"standard", Pad.SOUTH, 0.46, GUARDIAN],
			[&"charger", Pad.CENTER, 3.20, GUARDIAN],
			[&"runner", Pad.MID_NORTH, 3.36, GUARDIAN],
			[&"standard", Pad.MID_SOUTH, 3.58, SHELTER],
			[&"burster", Pad.REAR_SOUTH, 3.92, GUARDIAN],
			[&"breaker", Pad.REAR_NORTH, 4.36, SHELTER],
		],
	},
	{
		"title": "Hold the Center",
		"brief": "A narrow file crosses the middle with a mender tucked behind it.",
		"health": 62,
		"units": [
			[&"shieldbearer", Pad.CENTER, 0.23, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 0.58, GUARDIAN],
			[&"mender", Pad.REAR_CENTER, 0.91, GUARDIAN],
			[&"breaker", Pad.NORTH, 1.89, SHELTER],
			[&"snarer", Pad.MID_SOUTH, 2.39, GUARDIAN],
			[&"burster", Pad.REAR_NORTH, 2.72, GUARDIAN],
			[&"charger", Pad.SOUTH, 3.44, GUARDIAN],
		],
	},
	{
		"title": "Medic Swap",
		"brief": "Two menders enter with different groups. A late runner slips toward the den.",
		"health": 63,
		"units": [
			[&"shieldbearer", Pad.SOUTH, 0.32, GUARDIAN],
			[&"mender", Pad.MID_SOUTH, 0.65, GUARDIAN],
			[&"burster", Pad.CENTER, 0.95, GUARDIAN],
			[&"charger", Pad.NORTH, 1.97, GUARDIAN],
			[&"mender", Pad.MID_NORTH, 2.19, GUARDIAN],
			[&"runner", Pad.REAR_NORTH, 3.78, SHELTER],
			[&"standard", Pad.REAR_SOUTH, 4.21, GUARDIAN],
		],
	},
	{
		"title": "Countercharge",
		"brief": "Three chargers arrive at separate beats while snare support blocks the middle.",
		"health": 64,
		"units": [
			[&"charger", Pad.NORTH, 0.25, GUARDIAN],
			[&"snarer", Pad.CENTER, 0.63, GUARDIAN],
			[&"charger", Pad.SOUTH, 1.61, GUARDIAN],
			[&"standard", Pad.MID_NORTH, 2.18, SHELTER],
			[&"runner", Pad.MID_SOUTH, 2.51, GUARDIAN],
			[&"charger", Pad.REAR_CENTER, 3.37, GUARDIAN],
			[&"shieldbearer", Pad.REAR_SOUTH, 3.67, GUARDIAN],
		],
	},
	{
		"title": "Two Radios",
		"brief": "A second captain reinforces the first. A late breaker tests the gate.",
		"health": 66,
		"units": [
			[&"captain", Pad.NORTH, 0.30, GUARDIAN],
			[&"runner", Pad.CENTER, 0.52, GUARDIAN],
			[&"shieldbearer", Pad.MID_NORTH, 0.88, GUARDIAN],
			[&"captain", Pad.SOUTH, 1.90, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 2.22, GUARDIAN],
			[&"charger", Pad.REAR_SOUTH, 2.46, GUARDIAN],
			[&"breaker", Pad.REAR_NORTH, 3.56, SHELTER],
			[&"runner", Pad.REAR_CENTER, 3.90, GUARDIAN],
		],
	},
	{
		"title": "Meet the Breaker",
		"brief": "The Breaker charges down the middle. A gate crew arrives after the first clash.",
		"health": 67,
		"units": [
			[&"runner", Pad.SOUTH, 0.32, GUARDIAN],
			[&"boss_breaker", Pad.CENTER, 0.62, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 1.50, GUARDIAN],
			[&"shieldbearer", Pad.NORTH, 2.91, SHELTER],
			[&"standard", Pad.MID_NORTH, 3.17, SHELTER],
			[&"snarer", Pad.REAR_CENTER, 4.12, GUARDIAN],
		],
	},
	{
		"title": "Behind the Dust",
		"brief": "Midrange attackers trickle in while a shieldbearer crosses for the shelter.",
		"health": 69,
		"units": [
			[&"burster", Pad.CENTER, 0.25, GUARDIAN],
			[&"snarer", Pad.NORTH, 0.77, GUARDIAN],
			[&"shieldbearer", Pad.MID_NORTH, 1.17, SHELTER],
			[&"burster", Pad.SOUTH, 1.91, GUARDIAN],
			[&"runner", Pad.MID_SOUTH, 2.56, GUARDIAN],
			[&"captain", Pad.REAR_CENTER, 3.41, GUARDIAN],
			[&"charger", Pad.REAR_SOUTH, 3.84, GUARDIAN],
		],
	},
	{
		"title": "Half the Clearing",
		"brief": "Snarers crowd the south end while a runner and breaker push the gate.",
		"health": 72,
		"units": [
			[&"snarer", Pad.SOUTH, 0.24, GUARDIAN],
			[&"snarer", Pad.MID_SOUTH, 0.57, GUARDIAN],
			[&"runner", Pad.NORTH, 0.91, SHELTER],
			[&"runner", Pad.CENTER, 1.43, GUARDIAN],
			[&"breaker", Pad.MID_NORTH, 2.17, SHELTER],
			[&"mender", Pad.REAR_NORTH, 2.58, GUARDIAN],
			[&"shieldbearer", Pad.REAR_CENTER, 3.68, GUARDIAN],
			[&"snarer", Pad.REAR_SOUTH, 3.96, GUARDIAN],
		],
	},
	{
		"title": "False Retreat",
		"brief": "Three runners are the opening act. Heavy reinforcements follow the pause.",
		"health": 73,
		"units": [
			[&"runner", Pad.NORTH, 0.18, GUARDIAN],
			[&"runner", Pad.SOUTH, 0.38, GUARDIAN],
			[&"runner", Pad.CENTER, 0.75, GUARDIAN],
			[&"breaker", Pad.MID_NORTH, 3.05, SHELTER],
			[&"shieldbearer", Pad.MID_SOUTH, 3.22, GUARDIAN],
			[&"mender", Pad.REAR_NORTH, 3.65, GUARDIAN],
			[&"burster", Pad.REAR_SOUTH, 4.12, GUARDIAN],
		],
	},
	{
		"title": "Behind the Shields",
		"brief": "Two ranged teams use the shield line to close in on the clearing.",
		"health": 75,
		"units": [
			[&"shieldbearer", Pad.NORTH, 0.22, GUARDIAN],
			[&"shieldbearer", Pad.SOUTH, 0.44, GUARDIAN],
			[&"snarer", Pad.MID_NORTH, 0.89, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 1.15, GUARDIAN],
			[&"breaker", Pad.CENTER, 2.10, SHELTER],
			[&"mender", Pad.REAR_SOUTH, 2.85, GUARDIAN],
			[&"burster", Pad.REAR_NORTH, 4.10, GUARDIAN],
		],
	},
	{
		"title": "Relay Line",
		"brief": "Three groups alternate between the south edge, the gate, and the center.",
		"health": 76,
		"units": [
			[&"charger", Pad.SOUTH, 0.20, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 0.52, GUARDIAN],
			[&"breaker", Pad.NORTH, 1.44, SHELTER],
			[&"shieldbearer", Pad.MID_NORTH, 1.73, GUARDIAN],
			[&"mender", Pad.REAR_NORTH, 2.03, GUARDIAN],
			[&"captain", Pad.CENTER, 3.14, GUARDIAN],
			[&"snarer", Pad.REAR_CENTER, 3.37, GUARDIAN],
			[&"runner", Pad.REAR_SOUTH, 3.69, GUARDIAN],
		],
	},
	{
		"title": "Stampede",
		"brief": "Runners flood both edges, then three chargers come through on staggered beats.",
		"health": 78,
		"units": [
			[&"runner", Pad.NORTH, 0.19, GUARDIAN],
			[&"runner", Pad.SOUTH, 0.35, GUARDIAN],
			[&"runner", Pad.MID_NORTH, 0.56, SHELTER],
			[&"runner", Pad.MID_SOUTH, 0.74, GUARDIAN],
			[&"charger", Pad.CENTER, 1.82, GUARDIAN],
			[&"charger", Pad.REAR_NORTH, 2.55, GUARDIAN],
			[&"captain", Pad.REAR_CENTER, 2.91, GUARDIAN],
			[&"charger", Pad.REAR_SOUTH, 3.76, GUARDIAN],
		],
	},
	{
		"title": "Double Breach",
		"brief": "Two breakers head for the lions at different times while snare traps slow pursuit.",
		"health": 81,
		"units": [
			[&"breaker", Pad.NORTH, 0.26, SHELTER],
			[&"snarer", Pad.CENTER, 0.53, GUARDIAN],
			[&"shieldbearer", Pad.MID_NORTH, 0.80, GUARDIAN],
			[&"charger", Pad.SOUTH, 1.52, GUARDIAN],
			[&"mender", Pad.MID_SOUTH, 1.84, GUARDIAN],
			[&"breaker", Pad.REAR_NORTH, 3.21, SHELTER],
			[&"snarer", Pad.REAR_CENTER, 3.53, GUARDIAN],
			[&"burster", Pad.REAR_SOUTH, 4.02, GUARDIAN],
		],
	},
	{
		"title": "Menders' Circle",
		"brief": "Two menders support alternating rushes. The last crew comes through the middle.",
		"health": 83,
		"units": [
			[&"charger", Pad.NORTH, 0.24, GUARDIAN],
			[&"mender", Pad.MID_NORTH, 0.51, GUARDIAN],
			[&"runner", Pad.SOUTH, 1.35, GUARDIAN],
			[&"shieldbearer", Pad.MID_SOUTH, 1.72, GUARDIAN],
			[&"mender", Pad.REAR_SOUTH, 2.04, GUARDIAN],
			[&"breaker", Pad.CENTER, 2.92, SHELTER],
			[&"captain", Pad.REAR_CENTER, 3.31, GUARDIAN],
			[&"burster", Pad.REAR_NORTH, 3.75, GUARDIAN],
		],
	},
	{
		"title": "Last Call",
		"brief": "Heavy guards take the long way in. Two captains arrive together behind them.",
		"health": 84,
		"units": [
			[&"shieldbearer", Pad.MID_NORTH, 0.26, GUARDIAN],
			[&"breaker", Pad.REAR_NORTH, 0.45, SHELTER],
			[&"charger", Pad.MID_SOUTH, 1.18, GUARDIAN],
			[&"burster", Pad.SOUTH, 1.69, GUARDIAN],
			[&"snarer", Pad.NORTH, 2.23, GUARDIAN],
			[&"captain", Pad.CENTER, 3.14, GUARDIAN],
			[&"captain", Pad.REAR_CENTER, 3.38, GUARDIAN],
			[&"runner", Pad.REAR_SOUTH, 3.62, GUARDIAN],
		],
	},
	{
		"title": "The Overseer's Order",
		"brief": "The Overseer takes the center with snare support. A late breaker heads for the den.",
		"health": 86,
		"units": [
			[&"snarer", Pad.NORTH, 0.28, GUARDIAN],
			[&"shieldbearer", Pad.SOUTH, 0.51, GUARDIAN],
			[&"boss_overseer", Pad.CENTER, 0.97, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 1.72, GUARDIAN],
			[&"runner", Pad.REAR_SOUTH, 2.30, GUARDIAN],
			[&"breaker", Pad.MID_NORTH, 3.65, SHELTER],
			[&"snarer", Pad.REAR_CENTER, 4.18, GUARDIAN],
		],
	},
	{
		"title": "All Lanes Open",
		"brief": "The east pass stays busy with quick arrivals from every lane.",
		"health": 87,
		"units": [
			[&"runner", Pad.CENTER, 0.21, GUARDIAN],
			[&"burster", Pad.NORTH, 0.58, GUARDIAN],
			[&"snarer", Pad.SOUTH, 0.98, GUARDIAN],
			[&"shieldbearer", Pad.MID_NORTH, 1.32, SHELTER],
			[&"charger", Pad.MID_SOUTH, 1.67, GUARDIAN],
			[&"mender", Pad.REAR_CENTER, 2.02, GUARDIAN],
			[&"captain", Pad.REAR_SOUTH, 2.47, GUARDIAN],
			[&"breaker", Pad.REAR_NORTH, 2.92, SHELTER],
		],
	},
	{
		"title": "Hold Both Ends",
		"brief": "Gate attackers stay on the north edge. A ranged group gathers to the south.",
		"health": 89,
		"units": [
			[&"breaker", Pad.NORTH, 0.25, SHELTER],
			[&"burster", Pad.SOUTH, 0.42, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 0.84, GUARDIAN],
			[&"shieldbearer", Pad.MID_NORTH, 1.38, SHELTER],
			[&"snarer", Pad.REAR_SOUTH, 1.87, GUARDIAN],
			[&"captain", Pad.CENTER, 2.52, GUARDIAN],
			[&"mender", Pad.REAR_NORTH, 2.81, GUARDIAN],
			[&"charger", Pad.REAR_CENTER, 3.97, GUARDIAN],
		],
	},
	{
		"title": "Three Signals",
		"brief": "First the scouts. Then a rally at the gate. Finally, snare fire from behind.",
		"health": 90,
		"units": [
			[&"runner", Pad.SOUTH, 0.19, GUARDIAN],
			[&"runner", Pad.NORTH, 0.44, GUARDIAN],
			[&"captain", Pad.MID_NORTH, 1.63, GUARDIAN],
			[&"breaker", Pad.CENTER, 1.92, SHELTER],
			[&"mender", Pad.REAR_NORTH, 2.18, GUARDIAN],
			[&"snarer", Pad.MID_SOUTH, 3.50, GUARDIAN],
			[&"snarer", Pad.REAR_CENTER, 3.77, GUARDIAN],
			[&"burster", Pad.REAR_SOUTH, 4.03, GUARDIAN],
		],
	},
	{
		"title": "The Long Push",
		"brief": "Four pairs enter down the pass. The last one goes straight for the gate.",
		"health": 92,
		"units": [
			[&"shieldbearer", Pad.CENTER, 0.24, GUARDIAN],
			[&"mender", Pad.MID_NORTH, 0.65, GUARDIAN],
			[&"charger", Pad.SOUTH, 1.75, GUARDIAN],
			[&"burster", Pad.MID_SOUTH, 2.15, GUARDIAN],
			[&"captain", Pad.REAR_CENTER, 3.09, GUARDIAN],
			[&"snarer", Pad.REAR_SOUTH, 3.44, GUARDIAN],
			[&"breaker", Pad.NORTH, 4.65, SHELTER],
			[&"runner", Pad.REAR_NORTH, 5.05, SHELTER],
		],
	},
	{
		"title": "The Den Stands",
		"brief": "The final crew throws every specialty at the den in three coordinated groups.",
		"health": 94,
		"units": [
			[&"breaker", Pad.NORTH, 0.30, SHELTER],
			[&"shieldbearer", Pad.CENTER, 0.52, GUARDIAN],
			[&"snarer", Pad.SOUTH, 0.79, GUARDIAN],
			[&"captain", Pad.MID_NORTH, 1.79, GUARDIAN],
			[&"mender", Pad.REAR_NORTH, 2.06, GUARDIAN],
			[&"runner", Pad.MID_SOUTH, 2.31, SHELTER],
			[&"burster", Pad.REAR_SOUTH, 3.96, GUARDIAN],
			[&"charger", Pad.REAR_CENTER, 4.28, GUARDIAN],
		],
	},
]


static func info(round_number: int) -> Dictionary:
	if round_number > CAMPAIGN_ROUNDS:
		return _endless(round_number)
	var round: Dictionary = CAMPAIGN[maxi(1, round_number) - 1]
	var units: Array[Dictionary] = []
	var boss := &""
	for arrival: Array in round["units"]:
		var role: StringName = arrival[0]
		if BOSSES.has(role):
			boss = role
		units.append(_unit(role, arrival[1], arrival[2], arrival[3], round["health"]))
	return {"title": round["title"], "brief": round["brief"], "boss": boss, "units": units}


static func unit_count(round_number: int) -> int:
	if round_number > CAMPAIGN_ROUNDS:
		return MAX_ACTIVE
	return CAMPAIGN[maxi(1, round_number) - 1]["units"].size()


static func _endless(round_number: int) -> Dictionary:
	var advance := float(round_number - CAMPAIGN_ROUNDS)
	var health := 94 + roundi(advance * 1.15 + sqrt(advance) * 2.0)
	var formation := posmod(round_number, 4)
	var boss := &""
	if round_number % 10 == 0:
		boss = BOSSES[posmod(floori(float(round_number - 40) / 10.0), BOSSES.size())]
	var units: Array[Dictionary] = []
	for index: int in range(MAX_ACTIVE):
		var role := Profiles.for_round(round_number, index)
		var pad := posmod(index + formation * 2, MAX_ACTIVE)
		var siege := index == 1 or (formation == 3 and index == 6)
		if siege:
			role = &"breaker" if index == 1 else &"runner"
		if index == 0 and not boss.is_empty():
			role = boss
		var gap := 0.25 + 0.07 * formation
		var delay := 0.25 + float(index) * gap + floorf(float(index) / 3.0) * (0.48 + formation * 0.18)
		units.append(_unit(role, pad, delay, siege, health))
	var title := "Beyond the Den · %d" % round_number
	var brief := "An endless wave approaches in groups." if boss.is_empty() else "A boss returns with fresh reinforcements."
	return {"title": title, "brief": brief, "boss": boss, "units": units}


static func _unit(role: StringName, pad: int, delay: float, siege: bool, health: int) -> Dictionary:
	return {"role": role, "pad": pad, "delay": delay, "siege": siege, "health": health}
