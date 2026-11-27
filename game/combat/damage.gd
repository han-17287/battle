extends RefCounted

const Rules = preload("res://combat/fight_rules.gd")

static func weapon_damage(rules: Rules, base: float, charge: float, jump: bool, tier: int) -> float:
	var motion_scale := rules.jump_damage_multiplier if jump else 1.0
	return base * rules.tier_damage_gain[tier] * charge * motion_scale

# Guard/parry/dodge are resolved before this function. Only authority calls it.
static func resolve(rules: Rules, base: float, charge: float, jump: bool, tier: int,
		enchant: StringName, own_hp: float, target_hp: float, roll: float) -> Vector3:
	var damage := weapon_damage(rules, base, charge, jump, tier)
	var proc := 1.0
	var healing := 0.0
	if tier >= rules.enchant_tier:
		if enchant == &"dark" and own_hp <= rules.max_hp * rules.dark_hp_threshold:
			damage *= rules.dark_multiplier
		# Disjoint buckets retain an exact 1% jackpot and 10% double.
		if enchant == &"dark" or enchant == &"light":
			if roll < rules.jackpot_chance:
				proc = rules.jackpot_multiplier
			elif roll < rules.jackpot_chance + rules.double_chance:
				proc = rules.double_multiplier
		damage *= proc
		if enchant == &"light":
			healing = minf(target_hp, damage) * rules.life_steal_fraction
	return Vector3(minf(target_hp, damage), healing, proc)
