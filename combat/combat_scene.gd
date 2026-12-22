extends Node2D
## Сцена боя (Срез 4): кликабельная сетка, ход по инициативе, движение/атака,
## карта-носитель с уровнями и офферами модов.
## Визуал вторичен (AGENTS.md): всё рисуется в _draw(), UI — простые Control-узлы,
## созданные в _ready(). Связь с логикой — через CombatController (дочерний узел)
## и шину Events.

const CELL := 64
const COL_PLAYER := Color(0.3, 0.6, 1.0)
const COL_ENEMY := Color(1.0, 0.3, 0.3)
const COL_REACH := Color(0.2, 0.8, 0.2, 0.35)
const COL_ATTACK := Color(0.9, 0.9, 0.1, 0.5)
const COL_SELECT := Color(1, 1, 1, 0.9)

@export var expedition_chain_id: String = ""
@export var campaign_seed: int = 0
@export var start_expedition_on_ready: bool = false

@onready var controller: CombatController = $CombatController

## Срез 13: активная экспедиция и кампания для связки «бой → исход → следующий бой».
var _active_expedition: Expedition = null
var _active_campaign: CampaignState = null

var _state: CombatState
var _selected_unit_id: String = ""
var _reachable: Dictionary = {}
var _attackable: Array[String] = []

# UI-узлы (создаются программно, чтобы .tscn оставался тонким).
var _hud: CanvasLayer
var _status_label: Label
var _log_label: Label
var _selection_label: Label
var _card_panel: VBoxContainer
var _end_turn_btn: Button
var _proc_label: Label = null
var _proc_log: Array[String] = []


func _ready() -> void:
	Events.battle_started.connect(_on_battle_started)
	Events.turn_advanced.connect(_on_turn_changed)
	Events.unit_attacked.connect(_on_unit_attacked)
	Events.unit_moved.connect(_on_unit_moved)
	Events.unit_died.connect(_on_unit_died)
	Events.battle_finished.connect(_on_battle_finished)
	Events.card_leveled_up.connect(_on_card_leveled_up)
	Events.mod_leveled_up.connect(_on_mod_leveled_up)
	Events.proc_triggered.connect(_on_proc_triggered)
	_build_ui()
	_boot_battle()


## Срез 13: если задана цепочка — стартует экспедицию, иначе обычный сценарий.
func _boot_battle() -> void:
	if start_expedition_on_ready and expedition_chain_id != "":
		var chain := ExpeditionChains.get_chain(expedition_chain_id)
		if not chain.is_empty():
			_active_expedition = ExpeditionChains.create_expedition(chain, campaign_seed)
			_active_campaign = CampaignState.new()
			if controller.start_expedition_battle(_active_expedition, _active_campaign):
				return
	_start_default_battle()


# --- UI построение ---

func _build_ui() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)

	_status_label = Label.new()
	_status_label.position = Vector2(8, 8)
	_status_label.modulate = Color(1, 1, 1)
	_hud.add_child(_status_label)

	_selection_label = Label.new()
	_selection_label.position = Vector2(8, 34)
	_selection_label.modulate = Color(0.9, 0.9, 0.6)
	_hud.add_child(_selection_label)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = "Завершить ход (Space)"
	_end_turn_btn.position = Vector2(CELL * 8 + 20, 8)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	_hud.add_child(_end_turn_btn)

	_card_panel = VBoxContainer.new()
	_card_panel.position = Vector2(CELL * 8 + 20, 44)
	_hud.add_child(_card_panel)

	_log_label = Label.new()
	_log_label.position = Vector2(8, CELL * 8 + 8)
	_log_label.modulate = Color(0.8, 0.8, 0.8)
	_hud.add_child(_log_label)

	_proc_label = Label.new()
	_proc_label.position = Vector2(8, CELL * 8 + 30)
	_proc_label.modulate = Color(0.9, 0.7, 1.0)
	_proc_label.text = ""
	_hud.add_child(_proc_label)


# --- Обработчики событий ---

func _on_battle_started(state: CombatState) -> void:
	_state = state
	_selected_unit_id = ""
	_reachable = {}
	_attackable = []
	_refresh_all()


func _on_turn_changed(_actor_id: String, _round_number: int) -> void:
	_selected_unit_id = ""
	_reachable = {}
	_attackable = []
	_refresh_all()


func _on_unit_attacked(_attacker_id: String, _target_id: String, _damage: int) -> void:
	_refresh_all()


func _on_unit_moved(_unit_id: String, _x: int, _y: int) -> void:
	_refresh_all()


func _on_unit_died(unit_id: String) -> void:
	if unit_id == _selected_unit_id:
		_selected_unit_id = ""
		_reachable = {}
		_attackable = []
	_refresh_all()


func _on_battle_finished(phase: int) -> void:
	_refresh_all()
	if phase == CombatTypes.BattlePhase.VICTORY:
		_status_label.text = "ПОБЕДА!"
		_show_victory_reward()
		_show_outcome_buttons(true)
	elif phase == CombatTypes.BattlePhase.DEFEAT:
		_status_label.text = "ПОРАЖЕНИЕ"
		_show_outcome_buttons(false)


## Срез 13: кнопки исхода боя — «следующий бой» (экспедиция) / «заново» (рестарт сценария).
## Связка: бой → исход → следующий бой цепочки экспедиции (если активна).
func _show_outcome_buttons(victory: bool) -> void:
	var box := HBoxContainer.new()
	box.position = Vector2(CELL * 8 + 20, 240)
	_hud.add_child(box)
	if victory and _active_expedition != null:
		var next_btn := Button.new()
		next_btn.text = "Следующий бой цепочки"
		next_btn.pressed.connect(func() -> void:
			var done := controller.finish_expedition_battle(_active_expedition)
			if done:
				var got := ExpeditionResults.apply_completion_reward(_active_campaign)
				_status_label.text = "ЭКСПЕДИЦИЯ ЗАВЕРШЕНА! +%dз" % got
				_log_label.text = "Все бои цепочки пройдены."
			else:
				_log_label.text = "Бой %d/%d пройден." % [
					_active_expedition.battle_index, _active_expedition.battle_count
				]
				controller.start_expedition_battle(_active_expedition, _active_campaign)
			box.queue_free()
		)
		box.add_child(next_btn)
	var retry_btn := Button.new()
	retry_btn.text = ("Заново (новый бой)" if victory else "Повторить бой")
	retry_btn.pressed.connect(func() -> void:
		_start_default_battle()
		box.queue_free()
	)
	box.add_child(retry_btn)
	var hub_btn := Button.new()
	hub_btn.text = "В хаб"
	hub_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://campaign/hub_scene.tscn")
	)
	box.add_child(hub_btn)


## Срез 13: старт боя по умолчанию (сценарий) — для рестарта/теста.
func _start_default_battle() -> void:
	_active_expedition = null
	controller.start_scenario("scenario_first_blood")


## Срез 5: экран награды за победу (золото + worldPower) и кнопка сохранения.
func _show_victory_reward() -> void:
	if _state == null:
		return
	var campaign := CampaignState.new()
	campaign.characters.append(CharacterInstance.new())
	var report := CampaignRewards.apply_victory(campaign, _state.world_power, 0)
	_log_label.text = "Награда: +%d золота, worldPower=%d. Нажмите «Сохранить»." % [
		int(report.get("gold_gained", 0)), int(report.get("world_power_after", 0))
	]
	var save_btn := Button.new()
	save_btn.text = "Сохранить прогресс"
	save_btn.pressed.connect(func() -> void:
		var mgr := SaveManager.new()
		add_child(mgr)
		mgr.file_name = "gen67_test_save.json"
		var ok := mgr.save_campaign(campaign)
		var loaded := mgr.load_campaign()
		_log_label.text = "Сохранено: %s | загружено: %s (gold=%d, wp=%d)" % [
			str(ok), str(loaded.get("ok", false)),
			(loaded.get("campaign").gold if loaded.get("campaign") != null else 0),
			(loaded.get("campaign").world_power if loaded.get("campaign") != null else 0)
		]
		mgr.queue_free()
	)
	_hud.add_child(save_btn)


func _on_proc_triggered(unit_id: String, source: String, detail: String) -> void:
	# Срез 12: лог proc-событий (доп. удары mods, триггерные пассивки).
	_proc_log.append("%s [%s] %s" % [unit_id, source, detail])
	while _proc_log.size() > 5:
		_proc_log.pop_front()
	if _proc_label != null:
		_proc_label.text = "PROC: " + " | ".join(_proc_log)


func _on_card_leveled_up(card_id: String, new_level: int) -> void:
	_log_label.text = "Карта %s достигла уровня %d" % [card_id, new_level]
	_refresh_all()


func _on_mod_leveled_up(unit_id: String, slot_index: int) -> void:
	_log_label.text = "Мод юнита %s (слот %d) вырос" % [unit_id, slot_index]
	_refresh_all()


func _on_end_turn_pressed() -> void:
	if _state == null:
		return
	_log_label.text = ""
	controller.end_turn()


# --- Клики по сетке ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_on_end_turn_pressed()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := _screen_to_cell(event.position)
		if cell.x >= 0:
			_on_cell_clicked(cell.x, cell.y)


func _screen_to_cell(screen_pos: Vector2) -> Vector2i:
	var cx := int(floor(screen_pos.x / float(CELL)))
	var cy := int(floor(screen_pos.y / float(CELL)))
	if _state != null and CombatGrid.in_bounds(cx, cy, _state.width, _state.height):
		return Vector2i(cx, cy)
	return Vector2i(-1, -1)


func _on_cell_clicked(cx: int, cy: int) -> void:
	if _state == null or _state.phase != CombatTypes.BattlePhase.ONGOING:
		return
	var actor_id := controller.current_actor_id()
	var actor := _state.get_unit(actor_id)
	if actor == null:
		return
	var clicked := _unit_at(cx, cy)

	# 1) Клик по врагу в зоне атаки выделенного героя -> атака.
	if clicked != null and _selected_unit_id == actor_id and clicked.side != actor.side:
		if clicked.id in _attackable:
			var dmg := controller.attack(actor_id, clicked.id)
			if dmg > 0:
				_log_label.text = "%s ударил %s на %d" % [actor.display_name, clicked.display_name, dmg]
			_refresh_all()
			return

	# 2) Клик по достижимой клетке выделенного героя -> движение.
	if _selected_unit_id == actor_id and _reachable.has(CombatGrid.cell_key(cx, cy)):
		if controller.move_unit(actor_id, cx, cy):
			_reachable = controller.get_reachable_for(actor_id)
			_attackable = controller.attackable_enemies(actor_id)
			_refresh_all()
			return

	# 3) Клик по герою -> выбрать (если это текущий актор).
	if clicked != null and clicked.side == CombatTypes.Side.PLAYER:
		if clicked.id == actor_id:
			_selected_unit_id = clicked.id
			_reachable = controller.get_reachable_for(clicked.id)
			_attackable = controller.attackable_enemies(clicked.id)
		else:
			_selection_label.text = "Ходит: %s" % actor.display_name
		_refresh_all()
		return

	# 4) Клик в пустоту -> снять выделение.
	_selected_unit_id = ""
	_reachable = {}
	_attackable = []
	_refresh_all()


func _unit_at(cx: int, cy: int) -> CombatUnit:
	if _state == null:
		return null
	for u in _state.units:
		if u.is_alive() and u.x == cx and u.y == cy:
			return u
	return null


# --- Обновление отрисовки и UI ---

func _refresh_all() -> void:
	_refresh_ui()
	queue_redraw()


func _refresh_ui() -> void:
	if _state == null:
		return
	var actor_id := controller.current_actor_id()
	var actor := _state.get_unit(actor_id)
	var phase_text := ""
	if _state.phase == CombatTypes.BattlePhase.VICTORY:
		phase_text = "  [ПОБЕДА]"
	elif _state.phase == CombatTypes.BattlePhase.DEFEAT:
		phase_text = "  [ПОРАЖЕНИЕ]"
	_status_label.text = "Раунд %d | Ходит: %s%s" % [
		_state.round_number, (actor.display_name if actor != null else "—"), phase_text
	]
	if _selected_unit_id != "" and actor != null and _selected_unit_id == actor_id:
		_selection_label.text = "Выбран %s: зелёные — идти, жёлтые — атаковать." % actor.display_name
	elif actor != null and actor.side == CombatTypes.Side.PLAYER:
		_selection_label.text = "Нажмите на своего героя, чтобы выбрать."
	elif actor != null:
		_selection_label.text = "Ход врага: %s" % actor.display_name
	else:
		_selection_label.text = ""
	_rebuild_card_panel(actor)


func _rebuild_card_panel(actor: CombatUnit) -> void:
	for c in _card_panel.get_children():
		c.queue_free()
	if actor == null or actor.card == null or actor.side != CombatTypes.Side.PLAYER:
		return
	var card := actor.card
	var title := Label.new()
	title.text = "Карта: %s | L=%d | исп.=%d" % [card.template_id, card.global_level, card.uses_count]
	_card_panel.add_child(title)
	for i in range(card.mod_slots.size()):
		var slot := card.mod_slots[i]
		if slot.is_filled:
			var tmpl := ModCatalogLookup.get_template(slot.template_id)
			var lbl := Label.new()
			lbl.text = "Мод[%d]: %s (Lm=%d)" % [i, String(tmpl.get("label", slot.template_id)), slot.lm]
			_card_panel.add_child(lbl)
		elif slot.offer != null:
			var hdr := Label.new()
			hdr.text = "Слот %d — выберите мод:" % i
			_card_panel.add_child(hdr)
			for mod_id in slot.offer.mod_ids:
				var tmpl2 := ModCatalogLookup.get_template(mod_id)
				var btn := Button.new()
				btn.text = String(tmpl2.get("label", mod_id))
				var captured_slot := i
				var captured_mod := mod_id
				var captured_label := String(tmpl2.get("label", mod_id))
				btn.pressed.connect(func() -> void:
					if controller.choose_mod(card, captured_slot, captured_mod):
						_log_label.text = "Выбран мод: %s" % captured_label
						_refresh_all()
				)
				_card_panel.add_child(btn)
	var info_btn := Button.new()
	info_btn.text = "Детали карты"
	info_btn.pressed.connect(func() -> void:
		_log_label.text = _card_details_text(card)
	)
	_card_panel.add_child(info_btn)


func _card_details_text(card: CardInstance) -> String:
	var tags := CarrierTags.resolve_for_card_kind("melee")
	var lines: Array[String] = []
	lines.append("id=%s L=%d uses=%d" % [card.id, card.global_level, card.uses_count])
	lines.append("теги: %s" % ", ".join(tags))
	for i in range(card.mod_slots.size()):
		var s := card.mod_slots[i]
		if s.is_filled:
			lines.append("слот %d: %s Lm=%d" % [i, s.template_id, s.lm])
		elif s.offer != null:
			lines.append("слот %d: оффер %s" % [i, ", ".join(s.offer.mod_ids)])
		else:
			lines.append("слот %d: пусто" % i)
	return " | ".join(lines)


# --- Отрисовка ---

func _draw() -> void:
	if _state == null:
		return
	var w := _state.width
	var h := _state.height
	for x in range(w + 1):
		draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, h * CELL), Color(0.3, 0.3, 0.3, 0.5), 1.0)
	for y in range(h + 1):
		draw_line(Vector2(0, y * CELL), Vector2(w * CELL, y * CELL), Color(0.3, 0.3, 0.3, 0.5), 1.0)
	for k in _state.walls.keys():
		var parts := String(k).split(",")
		if parts.size() != 2:
			continue
		var cx := int(parts[0])
		var cy := int(parts[1])
		draw_rect(Rect2(cx * CELL, cy * CELL, CELL, CELL), Color(0.2, 0.2, 0.2, 1.0))
	# Достижимые клетки.
	for k2 in _reachable.keys():
		var parts2 := String(k2).split(",")
		if parts2.size() != 2:
			continue
		draw_rect(Rect2(int(parts2[0]) * CELL, int(parts2[1]) * CELL, CELL, CELL), COL_REACH)
	# Юниты.
	for u in _state.units:
		if not u.is_alive():
			continue
		var center := Vector2(u.x * CELL + CELL * 0.5, u.y * CELL + CELL * 0.5)
		var col := COL_PLAYER if u.side == CombatTypes.Side.PLAYER else COL_ENEMY
		if _selected_unit_id != "" and u.id in _attackable:
			draw_rect(Rect2(u.x * CELL, u.y * CELL, CELL, CELL), COL_ATTACK)
		draw_circle(center, CELL * 0.35, col)
		var bar_w := CELL * 0.7
		var ratio := 0.0 if u.max_hp <= 0 else float(u.hp) / float(u.max_hp)
		draw_rect(Rect2(u.x * CELL + CELL * 0.15, u.y * CELL + CELL * 0.82, bar_w, 6), Color(0.1, 0.1, 0.1, 1.0))
		draw_rect(Rect2(u.x * CELL + CELL * 0.15, u.y * CELL + CELL * 0.82, bar_w * ratio, 6), Color(0.1, 0.9, 0.1, 1.0))
		if u.id == _selected_unit_id:
			draw_rect(Rect2(u.x * CELL + 2, u.y * CELL + 2, CELL - 4, CELL - 4), COL_SELECT, false, 3.0)
		if u.id == controller.current_actor_id():
			draw_arc(center, CELL * 0.44, 0, TAU, 24, Color(1, 1, 0, 0.9), 2.0)
