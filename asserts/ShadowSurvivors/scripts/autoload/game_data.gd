extends Node

const SAVE_PATH := "user://save.cfg"
const SURVIVAL_GOAL_SECONDS := 300.0 # 5:00 victory target (can continue endless)

var selected_hero: String = "warrior"
var best_time: float = 0.0
var total_gold: int = 0
var best_kills: int = 0

const HEROES := {
	"warrior": {
		"name": "Azure Knight",
		"role": "Vanguard",
		"desc": "Sturdy knight with sweeping\nsteel arcs & high armor.",
		"max_hp": 140.0,
		"speed": 215.0,
		"armor": 3.0,
		"regen": 0.4,
		"magnet": 95.0,
		"start_weapon": "cleave",
		"idle_path": "res://assets/sprites/heroes/warrior/idle.png",
		"idle_frames": 8,
		"run_path": "res://assets/sprites/heroes/warrior/run.png",
		"run_frames": 6,
		"attack_path": "res://assets/sprites/heroes/warrior/attack1.png",
		"attack_frames": 4,
		"scale": 0.72,
		"accent": Color(0.36, 0.72, 0.98),
	},
	"archer": {
		"name": "Cobalt Ranger",
		"role": "Skirmisher",
		"desc": "Swift archer who rains\nhoming piercing arrows.",
		"max_hp": 100.0,
		"speed": 255.0,
		"armor": 1.0,
		"regen": 0.2,
		"magnet": 110.0,
		"start_weapon": "arrows",
		"idle_path": "res://assets/sprites/heroes/archer/idle.png",
		"idle_frames": 6,
		"run_path": "res://assets/sprites/heroes/archer/run.png",
		"run_frames": 4,
		"attack_path": "res://assets/sprites/heroes/archer/shoot.png",
		"attack_frames": 8,
		"scale": 0.72,
		"accent": Color(0.42, 0.92, 0.62),
	},
	"monk": {
		"name": "Tide Mystic",
		"role": "Channeler",
		"desc": "Radiant healer with pulsing\nSunfire Halo & wider pull.",
		"max_hp": 115.0,
		"speed": 230.0,
		"armor": 2.0,
		"regen": 1.8,
		"magnet": 145.0,
		"start_weapon": "halo",
		"idle_path": "res://assets/sprites/heroes/monk/idle.png",
		"idle_frames": 6,
		"run_path": "res://assets/sprites/heroes/monk/run.png",
		"run_frames": 4,
		"attack_path": "res://assets/sprites/heroes/monk/heal.png",
		"attack_frames": 11,
		"scale": 0.72,
		"accent": Color(0.98, 0.82, 0.36),
	},
}

const UPGRADES := {
	# Weapons
	"cleave": {
		"name": "Knight's Cleave",
		"type": "weapon",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_05.png",
		"color": Color(0.48, 0.82, 1.0),
		"desc_new": "Sweeping steel arc strikes\nthe closest threat.",
		"desc_up": "+Damage, +Arc Size\n& faster swings.",
	},
	"arrows": {
		"name": "Volley Arrows",
		"type": "weapon",
		"max_level": 5,
		"icon": "res://assets/sprites/heroes/archer/arrow.png",
		"color": Color(0.48, 0.95, 0.65),
		"desc_new": "Auto-aimed arrows pierce\napproaching foes.",
		"desc_up": "+1 Arrow per volley,\n+Pierce & +Damage.",
	},
	"orbit": {
		"name": "Orbiting Blades",
		"type": "weapon",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_05.png",
		"color": Color(0.84, 0.72, 1.0),
		"desc_new": "Spectral swords spin around\nyou, shredding crowds.",
		"desc_up": "+1 Blade, +Orbit Speed\n& +Damage.",
	},
	"halo": {
		"name": "Sunfire Halo",
		"type": "weapon",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_06.png",
		"color": Color(1.0, 0.82, 0.34),
		"desc_new": "Golden aura pulses around\nyou with knockback.",
		"desc_up": "+Radius, +Damage &\nfaster pulse.",
	},
	"blast": {
		"name": "Abyssal Blast",
		"type": "weapon",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_01.png",
		"color": Color(1.0, 0.45, 0.28),
		"desc_new": "Erupts fiery explosions\nbeneath nearby enemies.",
		"desc_up": "+1 Blast, +Radius &\n+Explosive Damage.",
	},
	"spears": {
		"name": "Storm Spears",
		"type": "weapon",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_08.png",
		"color": Color(0.42, 0.94, 0.98),
		"desc_new": "Fires piercing bolts in\ncardinal directions.",
		"desc_up": "+Spears, +Pierce &\n+Velocity.",
	},
	# Passives
	"might": {
		"name": "War Mallet",
		"type": "passive",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_01.png",
		"color": Color(0.95, 0.56, 0.32),
		"desc_new": "+20% Damage to all\nweapons.",
		"desc_up": "+20% Damage to all\nweapons.",
	},
	"speed": {
		"name": "Swift Stride",
		"type": "passive",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_07.png",
		"color": Color(0.52, 0.98, 0.62),
		"desc_new": "+12% Move Speed &\nshorter dash cooldown.",
		"desc_up": "+12% Move Speed &\nshorter dash cooldown.",
	},
	"shield": {
		"name": "Iron Shield",
		"type": "passive",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_06.png",
		"color": Color(0.62, 0.80, 0.98),
		"desc_new": "+25 Max HP, +2 Armor\n& heals 25 HP.",
		"desc_up": "+25 Max HP, +2 Armor\n& heals 25 HP.",
	},
	"chrono": {
		"name": "Chrono Gear",
		"type": "passive",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_10.png",
		"color": Color(0.96, 0.88, 0.48),
		"desc_new": "-12% Weapon Cooldowns\nfor faster attacks.",
		"desc_up": "-12% Weapon Cooldowns\nfor faster attacks.",
	},
	"magnet": {
		"name": "Golden Magnet",
		"type": "passive",
		"max_level": 5,
		"icon": "res://assets/ui/icons/Icon_03.png",
		"color": Color(1.0, 0.86, 0.25),
		"desc_new": "+45% XP & Gold pickup\npull radius.",
		"desc_up": "+45% XP & Gold pickup\npull radius.",
	},
	"feast": {
		"name": "Roast Feast",
		"type": "consumable",
		"max_level": 99,
		"icon": "res://assets/ui/icons/Icon_04.png",
		"color": Color(0.98, 0.45, 0.45),
		"desc_new": "Restore 55% HP\nimmediately.",
		"desc_up": "Restore 55% HP\nimmediately.",
	},
}

const ENEMIES := {
	"hallokin": {
		"name": "Hallokin",
		"hp": 22.0,
		"speed": 98.0,
		"damage": 8.0,
		"xp": 1.0,
		"gold_chance": 0.14,
		"meat_chance": 0.03,
		"radius": 18.0,
		"run_path": "res://assets/sprites/enemies/hallokin/run.png",
		"run_frames": 4,
		"scale": 2.4,
		"offset": Vector2(39.5, -3.5),
		"is_boss": false,
		"tint": Color(1, 1, 1),
	},
	"shadeflit": {
		"name": "Shadeflit",
		"hp": 36.0,
		"speed": 134.0,
		"damage": 11.0,
		"xp": 2.0,
		"gold_chance": 0.2,
		"meat_chance": 0.04,
		"radius": 20.0,
		"run_path": "res://assets/sprites/enemies/shadeflit/run.png",
		"run_frames": 6,
		"scale": 1.55,
		"offset": Vector2(76.0, -7.0),
		"is_boss": false,
		"tint": Color(1, 1, 1),
	},
	"black_pawn": {
		"name": "Hollow Raider",
		"hp": 60.0,
		"speed": 88.0,
		"damage": 14.0,
		"xp": 3.0,
		"gold_chance": 0.28,
		"meat_chance": 0.05,
		"radius": 22.0,
		"run_path": "res://assets/sprites/enemies/black_pawn/run.png",
		"run_frames": 6,
		"scale": 0.68,
		"offset": Vector2(0.0, -4.0),
		"is_boss": false,
		"tint": Color(1, 1, 1),
	},
	"huntress": {
		"name": "Blind Huntress",
		"hp": 95.0,
		"speed": 148.0,
		"damage": 17.0,
		"xp": 5.0,
		"gold_chance": 0.4,
		"meat_chance": 0.08,
		"radius": 20.0,
		"run_path": "res://assets/sprites/enemies/huntress/run.png",
		"run_frames": 8,
		"scale": 1.75,
		"offset": Vector2(0.0, 0.0),
		"is_boss": false,
		"tint": Color(1, 0.92, 0.98),
	},
	"red_warrior": {
		"name": "Crimson Brute",
		"hp": 145.0,
		"speed": 102.0,
		"damage": 20.0,
		"xp": 6.0,
		"gold_chance": 0.45,
		"meat_chance": 0.1,
		"radius": 25.0,
		"run_path": "res://assets/sprites/enemies/red_warrior/run.png",
		"run_frames": 6,
		"scale": 0.8,
		"offset": Vector2(0.0, -4.0),
		"is_boss": false,
		"tint": Color(1, 1, 1),
	},
	"boss": {
		"name": "Shadowed Wetlands Boss",
		"hp": 1150.0,
		"speed": 94.0,
		"damage": 26.0,
		"xp": 40.0,
		"gold_chance": 1.0,
		"meat_chance": 1.0,
		"radius": 44.0,
		"run_path": "res://assets/sprites/enemies/boss/walk.png",
		"run_frames": 14,
		"scale": 2.15,
		"offset": Vector2(40.5, -14.5),
		"is_boss": true,
		"tint": Color(1, 1, 1),
	},
}

func _ready() -> void:
	load_save()

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_time = float(cfg.get_value("stats", "best_time", 0.0))
		total_gold = int(cfg.get_value("stats", "total_gold", 0))
		best_kills = int(cfg.get_value("stats", "best_kills", 0))

func save_run(run_time: float, run_gold: int, run_kills: int) -> void:
	if run_time > best_time:
		best_time = run_time
	if run_kills > best_kills:
		best_kills = run_kills
	total_gold += run_gold
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_time", best_time)
	cfg.set_value("stats", "total_gold", total_gold)
	cfg.set_value("stats", "best_kills", best_kills)
	cfg.save(SAVE_PATH)

static func format_time(seconds: float) -> String:
	var s := maxi(0, int(seconds))
	var mins := s / 60
	var secs := s % 60
	return "%02d:%02d" % [mins, secs]
