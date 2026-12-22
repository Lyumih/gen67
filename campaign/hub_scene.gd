extends Control
## Сцена хаба (Срез 10): отряд, таверна, экипировка/пассивки, магазин.
## Визуал вторичен (AGENTS.md): UI строится программно, .tscn тонкий.
## Связь с логикой — сервисы (Tavern/Shop/Equipment/PassiveEquip) +
## Events для межсистемных уведомлений. Никакого get_parent(); узлы — по @onready/@export.

@export var initial_gold: int = 200
@export var seed_value: int = 12345

var campaign: CampaignState = null
var rng: Rng = null

var _gold_label: Label
var _roster_box: VBoxContainer
var _tavern_box: VBoxContainer
var _shop_box: VBoxContainer
var _item_box: VBoxContainer
var _passive_box: VBoxContainer
var _mode_box: VBoxContainer
var _log_label: Label


func _ready() -> void:
	rng = Rng.new(seed_value)
	campaign = CampaignState.new()
	campaign.gold = initial_gold
	campaign.squad = Squad.new()
	_build_ui()
	_refresh_all()


func _build_ui() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(PRESET_FULL_RECT)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	_gold_label = Label.new()
	_gold_label.text = "Золото: 0"
	header.add_child(_gold_label)
	var refresh_btn := Button.new()
	refresh_btn.text = "Обновить таверну (15з)"
	refresh_btn.pressed.connect(_on_tavern_refresh_pressed)
	header.add_child(refresh_btn)
	var shop_btn := Button.new()
	shop_btn.text = "Обновить магазин (100з)"
	shop_btn.pressed.connect(_on_shop_refresh_pressed)
	header.add_child(shop_btn)
	var pack_btn := Button.new()
	pack_btn.text = "Автоотряд (4)"
	pack_btn.pressed.connect(_on_auto_squad_pressed)
	header.add_child(pack_btn)
	var reset_btn := Button.new()
	reset_btn.text = "Новая кампания"
	reset_btn.pressed.connect(_on_new_campaign_pressed)
	header.add_child(reset_btn)
	var save_btn := Button.new()
	save_btn.text = "Сохранить"
	save_btn.pressed.connect(_on_save_pressed)
	header.add_child(save_btn)
	var load_btn := Button.new()
	load_btn.text = "Загрузить"
	load_btn.pressed.connect(_on_load_pressed)
	header.add_child(load_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var cols := HBoxContainer.new()
	scroll.add_child(cols)

	_roster_box = _make_column(cols, "Отряд")
	_tavern_box = _make_column(cols, "Таверна")
	_shop_box = _make_column(cols, "Магазин")
	_item_box = _make_column(cols, "Предметы")
	_passive_box = _make_column(cols, "Пассивки")
	_mode_box = _make_column(cols, "Башня / Экспедиция")

	_log_label = Label.new()
	_log_label.modulate = Color(0.8, 0.8, 0.6)
	root.add_child(_log_label)


func _make_column(parent: Control, title: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(260, 0)
	parent.add_child(col)
	var lbl := Label.new()
	lbl.text = title
	col.add_child(lbl)
	var box := VBoxContainer.new()
	col.add_child(box)
	return box


func _refresh_all() -> void:
	_refresh_header()
	_refresh_roster()
	_refresh_tavern()
	_refresh_shop()
	_refresh_items()
	_refresh_passives()
	_refresh_modes()


func _refresh_header() -> void:
	_gold_label.text = "Золото: %d | Отряд: %d/%d" % [
		campaign.gold,
		(campaign.squad.member_ids().size() if campaign.squad != null else 0),
		(campaign.squad.capacity if campaign.squad != null else 0),
	]


func _refresh_roster() -> void:
	_clear(_roster_box)
	var box := _roster_box
	if campaign.characters.is_empty():
		box.add_child(_label("Нет героев — наймите в таверне."))
		return
	for ch in campaign.characters:
		var row := HBoxContainer.new()
		box.add_child(row)
		var hero := UnitsCatalog.get_hero(ch.template_id)
		var name_lbl := Label.new()
		name_lbl.text = "%s (ур.%d) [%s]" % [
			String(hero.get("label", ch.template_id)), ch.unit_level, ch.id
		]
		row.add_child(name_lbl)
		var in_squad := campaign.squad != null and campaign.squad.member_ids().has(ch.id)
		var btn := Button.new()
		btn.text = ("Убрать" if in_squad else "В отряд")
		var captured_id := ch.id
		btn.pressed.connect(func() -> void:
			if in_squad:
				campaign.squad.remove_character(captured_id)
			else:
				campaign.squad.add_character(captured_id)
			_log("Отряд обновлён.")
			_refresh_all()
		)
		row.add_child(btn)


func _refresh_tavern() -> void:
	_clear(_tavern_box)
	var box := _tavern_box
	if campaign.tavern_candidates.is_empty():
		box.add_child(_label("Нажмите «Обновить таверну»."))
		return
	for cand in campaign.tavern_candidates:
		var row := HBoxContainer.new()
		box.add_child(row)
		var lbl := Label.new()
		lbl.text = "%s — %dз" % [String(cand.get("label", "?")), int(cand.get("price", 0))]
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Нанять"
		var captured := cand
		btn.pressed.connect(func() -> void:
			var hired := Tavern.hire(campaign, captured)
			if hired != null:
				_log("Нанят: %s" % String(captured.get("label", "?")))
			else:
				_log("Недостаточно золота или отряд полон.")
			_refresh_all()
		)
		row.add_child(btn)


func _refresh_shop() -> void:
	_clear(_shop_box)
	var box := _shop_box
	if campaign.shop_offers.is_empty():
		box.add_child(_label("Нажмите «Обновить магазин»."))
		return
	for offer in campaign.shop_offers:
		var row := HBoxContainer.new()
		box.add_child(row)
		var kind := String(offer.get("kind", ""))
		var tid := String(offer.get("template_id", ""))
		var label_text := tid
		if kind == "item":
			label_text = String(ItemsCatalog.get_item(tid).get("label", tid))
		elif kind == "passive":
			label_text = String(PassivesCatalog.get_passive(tid).get("label", tid))
		var lbl := Label.new()
		lbl.text = "[%s] %s — %dз" % [kind, label_text, Shop.offer_price(offer)]
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Купить"
		var captured := offer
		btn.pressed.connect(func() -> void:
			var target := _target_character()
			var obj := Shop.buy(campaign, captured, target)
			_log("Куплено: %s" % (label_text if obj != null else "— (нет золота/цели)"))
			_refresh_all()
		)
		row.add_child(btn)


func _refresh_items() -> void:
	_clear(_item_box)
	var box := _item_box
	var target := _target_character()
	if target == null:
		box.add_child(_label("Нет героев."))
		return
	box.add_child(_label("Для: %s" % target.id))
	for slot in ItemsCatalog.EQUIPMENT_SLOTS:
		var equipped := String(target.equipment.get(slot, ""))
		var eq_lbl := Label.new()
		eq_lbl.text = "%s: %s" % [slot, (equipped if equipped != "" else "—")]
		box.add_child(eq_lbl)
	for item in target.items:
		var row := HBoxContainer.new()
		box.add_child(row)
		var lbl := Label.new()
		var tmpl := item.template()
		lbl.text = "%s (%s)" % [String(tmpl.get("label", item.template_id)), item.id]
		row.add_child(lbl)
		var btn := Button.new()
		var is_equipped := String(target.equipment.get(item.slot(), "")) == item.id
		btn.text = ("Снять" if is_equipped else "Надеть")
		var captured := item
		btn.pressed.connect(func() -> void:
			if is_equipped:
				Equipment.unequip_slot(target, captured.slot())
			else:
				Equipment.equip_item(target, captured.id)
			_refresh_all()
		)
		row.add_child(btn)
		var sell_btn := Button.new()
		sell_btn.text = "Продать (%dз)" % Shop.sell_price_for_item(item)
		sell_btn.pressed.connect(func() -> void:
			var got := Shop.sell_item(campaign, target, captured)
			_log("Продано: +%dз" % got if got > 0 else "Не удалось продать.")
			_refresh_all()
		)
		row.add_child(sell_btn)


func _refresh_passives() -> void:
	_clear(_passive_box)
	var box := _passive_box
	var target := _target_character()
	if target == null:
		box.add_child(_label("Нет героев."))
		return
	box.add_child(_label("Для: %s" % target.id))
	for p in target.passives:
		var row := HBoxContainer.new()
		box.add_child(row)
		var tmpl := p.template()
		var lbl := Label.new()
		lbl.text = "%s (ур.%d)" % [String(tmpl.get("label", p.template_id)), p.global_level]
		row.add_child(lbl)
		var equipped := target.passive_equip.has(p.id)
		var btn := Button.new()
		btn.text = ("Снять" if equipped else "Надеть")
		var captured := p
		btn.pressed.connect(func() -> void:
			if equipped:
				PassiveEquip.unequip_passive(target, captured.id)
			else:
				PassiveEquip.equip_passive(target, captured.id)
			_refresh_all()
		)
		row.add_child(btn)


func _refresh_modes() -> void:
	_clear(_mode_box)
	var box := _mode_box
	# --- Башня ---
	if campaign.tower == null:
		campaign.tower = Tower.new()
		campaign.tower.run_seed = seed_value
	box.add_child(_label("Башня: этаж %d / рекорд %d" % [campaign.tower.current_floor, campaign.tower.best_floor]))
	var tower_row := HBoxContainer.new()
	box.add_child(tower_row)
	var tower_btn := Button.new()
	tower_btn.text = "Войти в башню (этаж %d)" % campaign.tower.current_floor
	tower_btn.pressed.connect(func() -> void:
		_log("Башня: бой на этаже %d (seed %d)." % [campaign.tower.current_floor, campaign.tower.run_seed])
	)
	tower_row.add_child(tower_btn)
	var tower_reset := Button.new()
	tower_reset.text = "Сброс башни (новый seed)"
	tower_reset.pressed.connect(func() -> void:
		campaign.tower.reset(campaign.tower.run_seed + 1)
		_log("Башня сброшена: этаж 1, seed %d." % campaign.tower.run_seed)
		_refresh_all()
	)
	tower_row.add_child(tower_reset)
	var tower_clear := Button.new()
	tower_clear.text = "Этаж пройден"
	tower_clear.pressed.connect(func() -> void:
		campaign.tower.mark_floor_cleared()
		_log("Этаж пройден: теперь %d." % campaign.tower.current_floor)
		_refresh_all()
	)
	box.add_child(tower_clear)

	# --- Экспедиция ---
	box.add_child(_label("Экспедиции:"))
	for chain in ExpeditionChains.all_chains():
		var row := HBoxContainer.new()
		box.add_child(row)
		var lbl := Label.new()
		lbl.text = String(chain.get("label", chain.get("id", "?")))
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Начать"
		var captured := chain
		btn.pressed.connect(func() -> void:
			campaign.expedition = ExpeditionChains.create_expedition(captured, seed_value + campaign.gold)
			_log("Экспедиция «%s»: боёв %d, отряд %d." % [
				String(captured.get("label", "?")),
				campaign.expedition.battle_count, campaign.expedition.party_size
			])
			_refresh_all()
		)
		row.add_child(btn)
	var exp_info := Label.new()
	if campaign.expedition == null:
		exp_info.text = "Активной экспедиции нет."
	else:
		var e := campaign.expedition
		exp_info.text = "Активна: %s | бой %d/%d" % [e.scenario_chain_id, e.battle_index + 1, e.battle_count]
	box.add_child(exp_info)
	if campaign.expedition != null and not campaign.expedition.is_finished():
		var exp_btn := Button.new()
		exp_btn.text = "Бой экспедиции пройден"
		exp_btn.pressed.connect(func() -> void:
			var done := campaign.expedition.advance()
			if done:
				var got := ExpeditionResults.apply_completion_reward(campaign)
				_log("Экспедиция завершена! Награда: +%dз" % got)
			else:
				_log("Экспедиция: следующий бой.")
			_refresh_all()
		)
		box.add_child(exp_btn)
	# Срез 12: экран итогов экспедиции (сводка строк).
	if campaign.expedition != null:
		var sum := ExpeditionResults.summary(campaign)
		for line in sum.get("lines", []):
			var l := Label.new()
			l.text = String(line)
			l.modulate = Color(0.85, 0.95, 0.7)
			box.add_child(l)


func _target_character() -> CharacterInstance:
	if campaign == null or campaign.characters.is_empty():
		return null
	return campaign.characters[0]


func _clear(box: Node) -> void:
	for c in box.get_children():
		c.queue_free()


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _log(text: String) -> void:
	if _log_label != null:
		_log_label.text = text


# --- Кнопки ---

func _on_tavern_refresh_pressed() -> void:
	var cands := Tavern.refresh(campaign, rng)
	_log("Таверна обновлена: %d кандидатов" % cands.size() if not cands.is_empty() else "Недостаточно золота.")
	_refresh_all()


func _on_shop_refresh_pressed() -> void:
	var offers := Shop.refresh(campaign, rng)
	_log("Магазин обновлён: %d офферов" % offers.size() if not offers.is_empty() else "Недостаточно золота.")
	_refresh_all()


func _on_auto_squad_pressed() -> void:
	if campaign.squad == null:
		return
	# Автозаполнение отряда: дозаполнить свободные слоты из characters.
	for ch in campaign.characters:
		if not campaign.squad.is_full():
			if not campaign.squad.member_ids().has(ch.id):
				campaign.squad.add_character(ch.id)
	_log("Отряд: %d" % campaign.squad.member_ids().size())
	_refresh_all()


func _on_new_campaign_pressed() -> void:
	campaign = CampaignState.new()
	campaign.gold = initial_gold
	campaign.squad = Squad.new()
	rng = Rng.new(seed_value)
	_log("Новая кампания.")
	_refresh_all()


func _on_save_pressed() -> void:
	var mgr := SaveManager.new()
	mgr.file_name = "gen67_hub_save.json"
	add_child(mgr)
	var ok := mgr.save_campaign(campaign)
	_log("Сохранено: %s" % str(ok))
	mgr.queue_free()


func _on_load_pressed() -> void:
	var mgr := SaveManager.new()
	mgr.file_name = "gen67_hub_save.json"
	add_child(mgr)
	var res := mgr.load_campaign()
	mgr.queue_free()
	if bool(res.get("ok", false)):
		campaign = res.get("campaign")
		if campaign.squad == null:
			campaign.squad = Squad.new()
		_log("Загружено: золото %d, героев %d." % [campaign.gold, campaign.characters.size()])
	else:
		_log("Загрузка не удалась: %s" % String(res.get("error", "")))
	_refresh_all()
