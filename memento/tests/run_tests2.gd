extends Node
## Headless-тесты Среза 2 (Memento-ядро). Запуск сценой res://memento/tests/run_tests2.tscn.

var _p: int = 0
var _f: int = 0
var _fails: Array[String] = []


func _chk(cond: bool, label: String) -> void:
	if cond:
		_p += 1
	else:
		_f += 1
		_fails.append(label)


func _ready() -> void:
	_test_roll()
	_test_tokens()
	_test_slots()
	_test_scaling()
	_test_rng()
	_test_offers()
	_test_carrier_tags()
	_test_pipeline()
	_test_serialization()
	var msg := "TESTS2: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_roll() -> void:
	# L=1..100: успех при r==100 или r>=L. L=1 -> всегда успех.
	_chk(MementoRoll.roll_card_level_up(1, 1) == true, "L1 r1 -> true")
	_chk(MementoRoll.roll_card_level_up(1, 50) == true, "L1 r50 -> true")
	_chk(MementoRoll.roll_card_level_up(50, 50) == true, "L50 r50 -> true")
	_chk(MementoRoll.roll_card_level_up(50, 49) == false, "L50 r49 -> false")
	_chk(MementoRoll.roll_card_level_up(100, 100) == true, "L100 r100 -> true")
	_chk(MementoRoll.roll_card_level_up(100, 99) == false, "L100 r99 -> false")
	# L>100: канон документа — только r==100.
	_chk(MementoRoll.roll_card_level_up(101, 100) == true, "L101 r100 -> true")
	_chk(MementoRoll.roll_card_level_up(101, 1) == false, "L101 r1 -> false")
	# Вероятности.
	_chk(is_equal_approx(MementoRoll.success_probability(1), 1.0), "P(1)=1")
	_chk(is_equal_approx(MementoRoll.success_probability(50), 0.51), "P(50)=0.51")
	_chk(is_equal_approx(MementoRoll.success_probability(100), 0.01), "P(100)=0.01")
	_chk(is_equal_approx(MementoRoll.success_probability(200), 0.01), "P(200)=0.01")


func _test_tokens() -> void:
	var r := MementoTokens.resolve_percent_value(0, "40%%")
	_chk(r["has"] and r["value"] == 40, "40%% L0 = 40")
	r = MementoTokens.resolve_percent_value(100, "40%%")
	_chk(r["has"] and r["value"] == 80, "40%% L100 = 80")
	r = MementoTokens.resolve_percent_value(100, "40%%50")
	_chk(r["has"] and r["value"] == 60, "40%%50 L100 = 60")
	r = MementoTokens.resolve_percent_value(100, "40%%-50")
	_chk(r["has"] and r["value"] == 30, "40%%-50 L100 = 30")
	# cap frozen at L>100
	r = MementoTokens.resolve_percent_value(200, "40%%50")
	_chk(r["has"] and r["value"] == 60, "40%%50 L200 = 60 (frozen)")
	# negative base
	r = MementoTokens.resolve_percent_value(0, "-10%%")
	_chk(r["has"] and r["value"] == -10, "-10%% L0 = -10")
	# invalid tokens
	_chk(MementoTokens.parse_percent_token("40").is_empty(), "no %% -> invalid")
	_chk(MementoTokens.parse_percent_token("40%%0").is_empty(), "cap 0 invalid")
	_chk(MementoTokens.parse_percent_token("40%%-0").is_empty(), "neg 0 invalid")
	# text substitution
	var t := MementoTokens.resolve_text(100, "Урон 40%% по цели, +40%%50 бонус")
	_chk(t == "Урон 80 по цели, +60 бонус", "resolve_text substitution: " + t)


func _test_slots() -> void:
	_chk(ModSlots.milestone_threshold(0) == 75, "threshold 0 = 75")
	_chk(ModSlots.milestone_threshold(1) == 175, "threshold 1 = 175")
	_chk(ModSlots.milestone_threshold(2) == 275, "threshold 2 = 275")
	_chk(ModSlots.unlocked_slot_count(74) == 0, "level 74 -> 0")
	_chk(ModSlots.unlocked_slot_count(75) == 1, "level 75 -> 1")
	_chk(ModSlots.unlocked_slot_count(174) == 1, "level 174 -> 1")
	_chk(ModSlots.unlocked_slot_count(175) == 2, "level 175 -> 2")
	_chk(ModSlots.unlocked_slot_count(275) == 3, "level 275 -> 3")
	_chk(ModSlots.rollback_carrier_level(0) == 0, "rollback 0 = 0")
	_chk(ModSlots.rollback_carrier_level(1) == 75, "rollback 1 = 75")
	_chk(ModSlots.rollback_carrier_level(2) == 175, "rollback 2 = 175")
	# sync: existing filled slot preserved, new empty gets offer
	var slots: Array[ModSlotState] = [ModSlotState.filled("mod-damage-up", 10)]
	var offer_maker := func(idx: int) -> ModOffer:
		var o := ModOffer.new()
		o.mod_ids = ["mod-crit-chance", "mod-lifesteal"]
		o.roll_seed = 1000 + idx
		return o
	var synced := ModSlots.sync_mod_slots_for_level(slots, 80, offer_maker)
	_chk(synced.size() == 1, "sync level 80 -> 1 slot")
	_chk(synced[0].is_filled and synced[0].template_id == "mod-damage-up", "sync keeps filled")
	var synced2 := ModSlots.sync_mod_slots_for_level(slots, 180, offer_maker)
	_chk(synced2.size() == 2, "sync level 180 -> 2 slots")
	_chk(synced2[1].is_filled == false and synced2[1].offer != null, "sync new empty has offer")
	_chk(synced2[1].offer.mod_ids.size() == 2 and synced2[1].offer.roll_seed == 1001, "sync new offer content")


func _test_scaling() -> void:
	_chk(is_equal_approx(MementoScaling.scale_mod_value(1.0, 0), 1.0), "scale lm0")
	_chk(is_equal_approx(MementoScaling.scale_mod_value(1.0, 100), 2.0), "scale lm100 x2")
	_chk(is_equal_approx(MementoScaling.scale_mod_value(0.5, 50), 0.75), "scale 0.5 lm50 = 0.75")


func _test_rng() -> void:
	var rng := Rng.new(12345)
	var a := rng.next_float()
	var rng2 := Rng.new(12345)
	var b := rng2.next_float()
	_chk(is_equal_approx(a, b), "rng deterministic same seed")
	# next_1_to_100 in [1,100]
	var rng3 := Rng.new(999)
	var ok := true
	for i in range(1000):
		var v := rng3.next_1_to_100()
		if v < 1 or v > 100:
			ok = false
			break
	_chk(ok, "next_1_to_100 in [1,100]")


func _test_offers() -> void:
	var pool := ModsCatalog.offer_pool()
	_chk(pool.size() > 0, "offer pool non-empty")
	# pool excludes disabled
	var has_disabled := false
	for m in pool:
		if m.get("enabled", true) == false:
			has_disabled = true
	_chk(not has_disabled, "offer pool excludes disabled")
	# filter: attack carrier can't get armor-only mod
	var attack_tags: Array[String] = CarrierTags.resolve_for_card_kind("melee")
	_chk("skill" in attack_tags and "attack" in attack_tags and "melee" in attack_tags, "melee carrier tags")
	var filtered := ModOffers.filter_mods_for_carrier(ModsCatalog.offer_pool(), attack_tags, [])
	var ok_req := true
	for m in filtered:
		for req in m.get("requires", []):
			if not (String(req) in attack_tags):
				ok_req = false
	_chk(ok_req, "filtered mods satisfy requires")
	# occupied excluded
	var occ: Array[String] = ["mod-damage-up"]
	var filtered2 := ModOffers.filter_mods_for_carrier(ModsCatalog.offer_pool(), attack_tags, occ)
	var has_occ := false
	for m in filtered2:
		if String(m.get("id", "")) == "mod-damage-up":
			has_occ = true
	_chk(not has_occ, "filtered excludes occupied")
	# generate offer deterministic
	var o1 := ModOffers.generate_offer(ModsCatalog.offer_pool(), attack_tags, [], 0, 777, 3)
	var o2 := ModOffers.generate_offer(ModsCatalog.offer_pool(), attack_tags, [], 0, 777, 3)
	_chk(o1.mod_ids == o2.mod_ids, "offer deterministic same seed")
	_chk(o1.mod_ids.size() == 3, "offer size 3")
	_chk(o1.roll_seed == 777, "offer roll_seed")
	var o4 := ModOffers.generate_offer(ModsCatalog.offer_pool(), attack_tags, [], 0, 777, 4)
	_chk(o4.mod_ids.size() == 4, "offer size 4")


func _test_carrier_tags() -> void:
	var melee := CarrierTags.resolve_for_card_kind("melee")
	_chk("melee" in melee and "attack" in melee and "skill" in melee and not ("ranged" in melee), "melee tags")
	var ranged := CarrierTags.resolve_for_card_kind("ranged")
	_chk("ranged" in ranged and "attack" in ranged, "ranged tags")
	var aoe := CarrierTags.resolve_for_card_kind("aoe")
	_chk("aoe" in aoe and "ranged" in aoe, "aoe tags")
	var heal := CarrierTags.resolve_for_card_kind("heal")
	_chk(heal == ["skill", "heal"], "heal tags = " + str(heal))
	var strike := CarrierTags.resolve_for_card_kind("strike")
	_chk(strike.is_empty(), "strike has no tags")


func _test_pipeline() -> void:
	# damage_mult: one mod at lm=0 base 0.5 -> damage * 1.5
	var slots: Array[ModSlotState] = [ModSlotState.filled("mod-damage-up", 0)]
	_chk(ModPipeline.apply_damage_mods(10.0, slots) == 15, "dmg mod 10 -> 15")
	# at lm=100: 0.5 * 2 = 1.0 -> 10 * 2 = 20
	slots[0].lm = 100
	_chk(ModPipeline.apply_damage_mods(10.0, slots) == 20, "dmg mod lm100 10 -> 20")
	# lifesteal: 20% of 10 = 2
	slots[0] = ModSlotState.filled("mod-lifesteal", 0)
	_chk(ModPipeline.compute_lifesteal_heal(10, slots) == 2, "lifesteal 20% of 10 = 2")
	# range_add: +1
	slots[0] = ModSlotState.filled("mod-range-up", 0)
	_chk(ModPipeline.apply_range_mods(6, slots) == 7, "range 6+1=7")
	# cooldown_add: base -1 -> 3-1=2
	slots[0] = ModSlotState.filled("mod-cooldown-down", 0)
	_chk(ModPipeline.apply_cooldown_mods(3, slots) == 2, "cd 3-1=2")
	# aggregate passive: hp +3, initiative +2
	var s_hp: Array[ModSlotState] = [ModSlotState.filled("mod-hp-bonus-armor", 0)]
	var agg := ModPipeline.aggregate_passive_mod_bonuses(s_hp)
	_chk(agg["health"] == 3, "agg health +3")
	var s_init: Array[ModSlotState] = [ModSlotState.filled("mod-initiative", 0)]
	var agg2 := ModPipeline.aggregate_passive_mod_bonuses(s_init)
	_chk(agg2["initiative"] == 2, "agg initiative +2")
	# proc extra hits with deterministic rng
	var s_proc: Array[ModSlotState] = [ModSlotState.filled("mod-double-strike", 0)]
	var rng := Rng.new(1)
	# Единственный бросок; посмотрим, что результат массив (0 или 1 запись) — детерминирован.
	var res1 := ModPipeline.roll_proc_extra_hits(s_proc, Rng.new(1))
	var res2 := ModPipeline.roll_proc_extra_hits(s_proc, Rng.new(1))
	_chk(res1.size() == res2.size(), "proc deterministic")
	for entry in res1:
		_chk(int(entry["extra_hits"]) == 1, "double-strike extra_hits=1")


func _test_serialization() -> void:
	var card := CardInstance.new()
	card.id = "card-1"
	card.template_id = "fireball"
	card.global_level = 80
	card.uses_count = 12
	card.mod_slots = [ModSlotState.filled("mod-damage-up", 25),
		ModSlotState.empty(ModOffer.from_dict({"mod_ids": ["mod-lifesteal", "mod-crit-chance"], "roll_seed": 42}))]
	var d := card.to_dict()
	var card2 := CardInstance.from_dict(d)
	_chk(card2.id == "card-1" and card2.global_level == 80 and card2.uses_count == 12, "card round-trip scalar")
	_chk(card2.mod_slots.size() == 2, "card round-trip slots count")
	_chk(card2.mod_slots[0].is_filled and card2.mod_slots[0].template_id == "mod-damage-up" and card2.mod_slots[0].lm == 25, "card round-trip filled slot")
	_chk(card2.mod_slots[1].is_filled == false and card2.mod_slots[1].offer != null, "card round-trip empty slot offer")
	_chk(card2.mod_slots[1].offer.mod_ids.size() == 2 and card2.mod_slots[1].offer.roll_seed == 42, "card round-trip offer content")
