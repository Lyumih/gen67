class_name CarrierLevelChange
extends RefCounted
## Реакция носителя на изменение уровня L: синхронизация слотов модов + офферы.
## Портировано с gen-sp/memento/carrierLevelChange.ts (упрощённо, без owner-специализаций).
## Детерминизм: seed оффера = mod_offer_seed(carrier_id, slot_index, seed_base).


## Id заполненных модов (занятые шаблоны) — исключаются из новых офферов.
static func occupied_mod_template_ids(slots: Array[ModSlotState]) -> Array[String]:
	var out: Array[String] = []
	for s in slots:
		if s != null and s.is_filled:
			out.append(s.template_id)
	return out


## Детерминированный seed оффера: хэш строки "carrierId:slotIndex:salt" (как в gen-sp).
## h = (imul(31, h) + charCode) | 0; return |h| + 1.
static func mod_offer_seed(carrier_id: String, slot_index: int, salt: int) -> int:
	var key := "%s:%d:%d" % [carrier_id, slot_index, salt]
	var h: int = 0
	for i in range(key.length()):
		var code := key.unicode_at(i)
		# imul 31-битное; в GDScript int 64-битный — имитируем 32-бит через маску
		h = (31 * h + code) & 0xFFFFFFFF
		if h & 0x80000000:
			h = h - 0x100000000  # приведение к signed 32-bit (как |0 в JS)
	return absi(h) + 1


## Синхронизация слотов после изменения уровня носителя (после броска L).
## carrier_id — id носителя (для seed); template_id — шаблон (для тегов).
## kind — 'card'/'item'/'passive'; по умолчанию 'card'.
## carrier_tags — теги носителя (если не передать, вычисляется для card по kind не будет —
##   передавайте явно или через resolve).
## Возвращает новый массив слотов.
static func after_carrier_level_change(
	carrier_id: String,
	template_id: String,
	new_level: int,
	seed_base: int,
	carrier_tags: Array[String],
	current_slots: Array[ModSlotState],
	offer_count: int = 3,
	pool: Array[Dictionary] = []
) -> Array[ModSlotState]:
	if carrier_tags.is_empty():
		return current_slots.duplicate()
	var use_pool: Array[Dictionary] = pool if not pool.is_empty() else ModsCatalog.offer_pool()
	var occupied := occupied_mod_template_ids(current_slots)
	var make_offer := func(slot_index: int) -> ModOffer:
		var seed_value := mod_offer_seed(carrier_id, slot_index, seed_base) + slot_index
		return ModOffers.generate_offer(use_pool, carrier_tags, occupied, slot_index, seed_value, offer_count)
	return ModSlots.sync_mod_slots_for_level(current_slots, new_level, make_offer)


## Полный шаг: использование карты (бросок L) → при уровне вверх синк слотов.
## Возвращает {card, leveled_up, slots}.
static func apply_card_use_and_sync(
	card: CardInstance,
	carrier_tags: Array[String],
	rng: Rng,
	seed_base: int = 0,
	offer_count: int = 3
) -> Dictionary:
	var leveled_up := CardProgress.apply_card_use(card, rng)
	if leveled_up and not carrier_tags.is_empty():
		card.mod_slots = after_carrier_level_change(
			card.id, card.template_id, card.global_level, seed_base, carrier_tags,
			card.mod_slots, offer_count
		)
	return {
		"card": card,
		"leveled_up": leveled_up,
		"slots": card.mod_slots,
	}
