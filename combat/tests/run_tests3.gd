extends Node
## Headless-тесты Среза 3 (Memento <-> бой). Запуск: res://combat/tests/run_tests3.tscn.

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
	_test_apply_card_use()
	_test_after_level_change()
	_test_mod_choice()
	_test_mod_level()
	_test_seed()
	_test_controller_damage_with_mods()
	_test_controller_roll_card_use()
	_test_controller_kill_flow()
	_test_unit_serialization()
	var msg := "TESTS3: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_apply_card_use() -> void:
	var c := CardInstance.new()
	c.id = "c1"
	c.template_id = "hero_warrior"
	c.global_level = 1
	c.uses_count = 0
	# L=1 -> всегда успех (r>=1). Успех: uses_count=1, L=2.
	var lvl := CardProgress.apply_card_use_with_roll(c, 50)
	_chk(lvl == true, "use roll 50 @L1 -> leveled")
	_chk(c.uses_count == 1 and c.global_level == 2, "after use: uses=1 L=2")
	# L=50, r=49 -> fail
	c.global_level = 50
	c.uses_count = 0
	var lvl2 := CardProgress.apply_card_use_with_roll(c, 49)
	_chk(lvl2 == false, "use roll 49 @L50 -> fail")
	_chk(c.uses_count == 1 and c.global_level == 50, "after fail: uses=1 L=50")
	# L=50, r=60 -> success
	var lvl3 := CardProgress.apply_card_use_with_roll(c, 60)
	_chk(lvl3 == true and c.global_level == 51, "use roll 60 @L50 -> L51")
	# rng-driven
	c.global_level = 1
	c.uses_count = 0
	var rng := Rng.new(42)
	var lvl4 := CardProgress.apply_card_use(c, rng)
	_chk(lvl4 == true, "use via rng @L1 leveled")
	_chk(c.uses_count == 1 and c.global_level == 2, "use via rng L=2")


func _test_after_level_change() -> void:
	# level 74 -> 0 slots; level 75 -> 1 slot with offer (melee carrier)
	var tags: Array[String] = CarrierTags.resolve_for_card_kind("melee")
	var slots: Array[ModSlotState] = []
	var s74 := CarrierLevelChange.after_carrier_level_change("c1", "hero_warrior", 74, 100, tags, slots, 3)
	_chk(s74.size() == 0, "level 74 -> 0 slots")
	var s75 := CarrierLevelChange.after_carrier_level_change("c1", "hero_warrior", 75, 100, tags, slots, 3)
	_chk(s75.size() == 1, "level 75 -> 1 slot")
	_chk(s75[0].is_filled == false and s75[0].offer != null, "level 75 slot has offer")
	_chk(s75[0].offer.mod_ids.size() == 3, "level 75 offer size 3")
	# детерминизм: повторный вызов с теми же параметрами -> тот же оффер
	var s75b := CarrierLevelChange.after_carrier_level_change("c1", "hero_warrior", 75, 100, tags, slots, 3)
	_chk(s75b[0].offer.mod_ids == s75[0].offer.mod_ids, "offer deterministic same seed")
	# occupied excludes: заполненный слот -> в новом слоте не будет того же мода
	var filled_slots: Array[ModSlotState] = [ModSlotState.filled("mod-damage-up", 0)]
	var s175 := CarrierLevelChange.after_carrier_level_change("c1", "hero_warrior", 175, 100, tags, filled_slots, 3)
	_chk(s175.size() == 2, "level 175 -> 2 slots")
	_chk(s175[0].is_filled and s175[0].template_id == "mod-damage-up", "existing filled slot kept")
	_chk(s175[1].is_filled == false and s175[1].offer != null, "new slot has offer")
	var occ_ok := true
	for mid in s175[1].offer.mod_ids:
		if mid == "mod-damage-up":
			occ_ok = false
	_chk(occ_ok, "new offer excludes occupied mod")


func _test_mod_choice() -> void:
	var offer := ModOffer.new()
	offer.mod_ids = ["mod-damage-up", "mod-crit-chance", "mod-lifesteal"]
	var slot := ModSlotState.empty(offer)
	_chk(ModSlots.apply_mod_choice(slot, "mod-crit-chance") == true, "choose valid from offer")
	_chk(slot.is_filled and slot.template_id == "mod-crit-chance", "slot filled")
	_chk(slot.offer == null, "offer cleared on choose")
	# чужой мод (не из оффера) -> отказ
	var offer2 := ModOffer.new()
	offer2.mod_ids = ["mod-damage-up"]
	var slot2 := ModSlotState.empty(offer2)
	_chk(ModSlots.apply_mod_choice(slot2, "mod-thorns") == false, "choose not-in-offer rejected")
	# повторный выбор в заполненный слот -> отказ
	_chk(ModSlots.apply_mod_choice(slot, "mod-damage-up") == false, "choose into filled rejected")


func _test_mod_level() -> void:
	var slot := ModSlotState.filled("mod-damage-up", 0)
	# lm=0: r>=1 success always (roll L rule: L==0? MementoRoll: L<=100 -> r==100 or r>=0 -> true)
	_chk(ModLevel.roll_lm_level_up(slot, 1) == true, "lm0 roll1 -> level")
	_chk(slot.lm == 1, "lm -> 1")
	# lm=50: r=49 fail, r=50 success
	slot.lm = 50
	_chk(ModLevel.roll_lm_level_up(slot, 49) == false and slot.lm == 50, "lm50 roll49 fail")
	_chk(ModLevel.roll_lm_level_up(slot, 50) == true and slot.lm == 51, "lm50 roll50 -> 51")
	# empty slot ignored
	var empty := ModSlotState.empty(null)
	_chk(ModLevel.roll_lm_level_up(empty, 100) == false, "empty slot not leveled")
	# roll_all on victory
	var slots: Array[ModSlotState] = [ModSlotState.filled("mod-damage-up", 0), ModSlotState.empty(null), ModSlotState.filled("mod-lifesteal", 0)]
	var res := ModLevel.roll_all_lm_on_victory(slots, Rng.new(7))
	# при lm=0 всегда рост; пустой слот не входит
	_chk(res.has(0) and res.has(2) and not res.has(1), "roll_all only filled slots")
	_chk(slots[0].lm == 1 and slots[2].lm == 1, "roll_all leveled filled slots")


func _test_seed() -> void:
	var s1 := CarrierLevelChange.mod_offer_seed("c1", 0, 100)
	var s2 := CarrierLevelChange.mod_offer_seed("c1", 0, 100)
	_chk(s1 == s2, "seed deterministic")
	var s3 := CarrierLevelChange.mod_offer_seed("c1", 1, 100)
	_chk(s1 != s3, "seed differs by slot")
	var s4 := CarrierLevelChange.mod_offer_seed("c2", 0, 100)
	_chk(s1 != s4, "seed differs by carrier")
	_chk(s1 >= 1, "seed >= 1")


func _test_controller_damage_with_mods() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	var enemy: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER and hero == null:
			hero = u
		if u.side == CombatTypes.Side.ENEMY and enemy == null:
			enemy = u
	_chk(hero != null and hero.card != null, "hero has card in scenario")
	# без модов: базовый урон 5
	hero.x = enemy.x - 1
	hero.y = enemy.y
	# Дадим врагу много HP, чтобы не умирал (иначе срабатывает kill-flow и L растёт,
	# слоты пересчитываются под новый L — сбрасывая тестовые моды).
	enemy.max_hp = 1000
	enemy.hp = 1000
	var d0 := ctrl.attack_melee(hero.id, enemy.id)
	_chk(d0 == CombatTypes.HERO_BASIC_MELEE_DAMAGE, "base melee 5 without mods")
	# добавим мод damage_mult +50% @lm=0 -> 5 * 1.5 = 8 (round 7.5 -> 8)
	hero.card.mod_slots = [ModSlotState.filled("mod-damage-up", 0)]
	enemy.hp = 1000
	var d1 := ctrl.attack_melee(hero.id, enemy.id)
	_chk(d1 == 8, "melee with +50% mod -> 8, got " + str(d1))
	# lm=100 -> +100% -> 10
	hero.card.mod_slots[0].lm = 100
	enemy.hp = 1000
	var d2 := ctrl.attack_melee(hero.id, enemy.id)
	_chk(d2 == 10, "melee with +100% (@lm100) -> 10, got " + str(d2))
	ctrl.free()


func _test_controller_roll_card_use() -> void:
	var ctrl := CombatController.new()
	ctrl.set_rng(Rng.new(1))
	var card := CardInstance.new()
	card.id = "card_x"
	card.template_id = "hero_warrior"
	card.global_level = 74
	card.uses_count = 0
	# L=74, RNG(1) первое число — неизвестно; принудительно проверим успех при r=100
	# Вместо зависит от RNG — используем выражение напрямую: вызовем с уровнем 1 (всегда).
	card.global_level = 1
	var leveled := ctrl.roll_card_use(card, [])
	_chk(leveled == true, "roll_card_use @L1 leveled")
	_chk(card.global_level == 2, "roll_card_use L -> 2")
	_chk(card.uses_count == 1, "roll_card_use uses=1")
	ctrl.free()


func _test_controller_kill_flow() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	var enemy: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER and hero == null:
			hero = u
		if u.side == CombatTypes.Side.ENEMY and enemy == null:
			enemy = u
	hero.x = enemy.x - 1
	hero.y = enemy.y
	# Оставим врагу 1 hp, чтобы он умер с первого удара (базовый урон 5).
	enemy.hp = 1
	hero.card.global_level = 1
	hero.card.uses_count = 0
	hero.card.mod_slots = [ModSlotState.filled("mod-damage-up", 0)]
	var rng := Rng.new(123)
	ctrl.set_rng(rng)
	var dealt := ctrl.attack_melee(hero.id, enemy.id)
	_chk(dealt >= 1, "kill blow dealt > 0")
	_chk(not enemy.is_alive(), "enemy died")
	# После убийства должен был произойти бросок L карты убийцы (L вырос с 1 и т.к. L=1 -> always)
	_chk(hero.card.global_level >= 2, "killer card L grew after kill, got " + str(hero.card.global_level))
	ctrl.free()


func _test_unit_serialization() -> void:
	var u := CombatUnit.new()
	u.id = "u1"
	u.side = CombatTypes.Side.PLAYER
	u.hp = 3
	u.max_hp = 5
	var card := CardInstance.new()
	card.id = "card_u1"
	card.template_id = "hero_warrior"
	card.global_level = 60
	card.uses_count = 4
	card.mod_slots = [ModSlotState.filled("mod-damage-up", 7)]
	u.card = card
	var d := u.to_dict()
	var u2 := CombatUnit.from_dict(d)
	_chk(u2.card != null, "unit card survives serialization")
	_chk(u2.card.id == "card_u1" and u2.card.global_level == 60 and u2.card.uses_count == 4, "unit card scalar")
	_chk(u2.card.mod_slots.size() == 1 and u2.card.mod_slots[0].is_filled and u2.card.mod_slots[0].lm == 7, "unit card mods survive")
	# юнит без карты
	var e := CombatUnit.new()
	e.id = "e1"
	e.side = CombatTypes.Side.ENEMY
	var e2 := CombatUnit.from_dict(e.to_dict())
	_chk(e2.card == null, "unit without card -> card null")
