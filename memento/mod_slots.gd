class_name ModSlots
extends RefCounted
## Слоты модов на носителе: пороги-вехи L, синхронизация.
## Портировано с gen-sp/memento/modSlots.ts + config/modSlotMilestones.ts.
## PROD-канон (docs/03_memento_mori.md §3): firstThreshold=75, step=100
##   порог слота k (с 0): L >= 75 + 100*k  (75, 175, 275, ...)
## (В DEV-сборке gen-sp было {5,5} — не используем.)

const FIRST_THRESHOLD: int = 75
const STEP: int = 100


## Порог уровня L для слота k (k с 0): 75 + 100*k.
static func milestone_threshold(slot_index: int) -> int:
	return FIRST_THRESHOLD + STEP * slot_index


## Сколько слотов модов открыто при уровне L.
static func unlocked_slot_count(carrier_level: int) -> int:
	if carrier_level < FIRST_THRESHOLD:
		return 0
	var count := 0
	while carrier_level >= milestone_threshold(count):
		count += 1
	return count


## Уровень, на котором открывается слот slot_index (для отката).
static func rollback_carrier_level(slot_index: int) -> int:
	if slot_index <= 0:
		return 0
	return milestone_threshold(slot_index - 1)


## Сделать выбор мода в слоте: переводит слот из empty(offer) в filled.
## Проверяет, что mod_id есть в оффере слота (или если оффер отключён — принимает любой
## шаблон из пула). Возвращает true при успехе. Мутирует слот.
static func apply_mod_choice(slot: ModSlotState, mod_id: String) -> bool:
	if slot == null or slot.is_filled:
		return false
	if slot.offer != null and not (mod_id in slot.offer.mod_ids):
		return false
	if ModCatalogLookup.get_template(mod_id).is_empty():
		return false
	slot.is_filled = true
	slot.template_id = mod_id
	slot.lm = 0
	slot.offer = null
	return true


## Синхронизация слотов под новый уровень носителя.
## make_offer(slot_index) -> ModOffer — вызывается для новых пустых слотов.
## slots — текущий массив ModSlotState (может быть короче/длиннее target).
## Возвращает новый массив длины target: существующие заполненные/пустые сохраняются,
## новые — empty с оффером.
static func sync_mod_slots_for_level(
	slots: Array[ModSlotState],
	carrier_level: int,
	make_offer: Callable
) -> Array[ModSlotState]:
	var target := unlocked_slot_count(carrier_level)
	var result: Array[ModSlotState] = []
	for i in range(target):
		if i < slots.size() and slots[i] != null:
			result.append(slots[i])
		else:
			var offer_obj: ModOffer = make_offer.call(i) if make_offer.is_valid() else null
			result.append(ModSlotState.empty(offer_obj))
	return result
