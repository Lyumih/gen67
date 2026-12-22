class_name ModSlotState
extends RefCounted
## Состояние слота модов. См. gen-sp/types.ts ModSlotState:
##   { status: 'empty'; offer: ModOffer | null }
##   { status: 'filled'; templateId: string; lm: number }
## Здесь: флаг is_filled + (offer) либо (template_id, lm).

var is_filled: bool = false
## Оффер (когда слот пуст, но ещё предлагает выбор); может отсутствовать.
var offer: ModOffer = null
## Заполненный мод.
var template_id: String = ""
## Уровень мода Lm (растёт отдельно от L, от побед).
var lm: int = 0


static func empty(offer_obj: ModOffer = null) -> ModSlotState:
	var s := ModSlotState.new()
	s.is_filled = false
	s.offer = offer_obj
	return s


static func filled(template_id_value: String, lm_value: int = 0) -> ModSlotState:
	var s := ModSlotState.new()
	s.is_filled = true
	s.template_id = template_id_value
	s.lm = lm_value
	s.offer = null
	return s


func to_dict() -> Dictionary:
	if is_filled:
		return {"status": "filled", "template_id": template_id, "lm": lm}
	return {"status": "empty", "offer": (offer.to_dict() if offer != null else null)}


static func from_dict(d: Dictionary) -> ModSlotState:
	if String(d.get("status", "empty")) == "filled":
		return filled(String(d.get("template_id", "")), int(d.get("lm", 0)))
	var offer_data = d.get("offer", null)
	var offer_obj: ModOffer = null
	if offer_data is Dictionary and not offer_data.is_empty():
		offer_obj = ModOffer.from_dict(offer_data)
	return empty(offer_obj)
