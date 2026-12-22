class_name MementoTokens
extends RefCounted
## Токены `%%` в текстах умений. Портировано с gen-sp/memento/resolvePercentToken.ts.
## Норматив — docs/03_memento_mori.md §2.
## Форма: BASE%%  |  BASE%%CAP  |  BASE%%-P   (BASE может быть отрицательным).
##   plain: round(base * (1 + 0.01 * L))                  — бесконечный рост
##   cap:   t = min(L,100); round(base * (1 + (cap/100)*(t/100)))  — заморозка на 100
##   neg:   t = min(L,100); round(base * (1 - (t/100)*(p/200)))   — заморозка на 100

const TOKEN_REGEX := "^(-?\\d+)%%(?:-(\\d+)|(\\d+))?$"


## Разбор строки токена. Возвращает Dictionary {kind, base[, cap|p]} либо {} при ошибке.
static func parse_percent_token(s: String) -> Dictionary:
	var re := RegEx.new()
	re.compile(TOKEN_REGEX)
	var m := re.search(s.strip_edges())
	if m == null:
		return {}
	var base_v := int(m.get_string(1))
	# Группа 2 — отриц. форма `BASE%%-P`; группа 3 — cap `BASE%%CAP`.
	if m.get_string(2) != "":
		var p := int(m.get_string(2))
		if p <= 0:
			return {}
		return {"kind": "neg", "base": base_v, "p": p}
	if m.get_string(3) != "":
		var cap := int(m.get_string(3))
		if cap <= 0:
			return {}
		return {"kind": "cap", "base": base_v, "cap": cap}
	return {"kind": "plain", "base": base_v}


## Подставить число для уровня L и строки токена целиком (напр. `40%%50`).
## Возвращает значение либо null-equivalent через `has_value`:
##   {has: bool, value: int}
static func resolve_percent_value(level: int, token: String) -> Dictionary:
	if level < 0:
		return {"has": false, "value": 0}
	var parsed := parse_percent_token(token)
	if parsed.is_empty():
		return {"has": false, "value": 0}
	var L := level
	var base_v := int(parsed.get("base", 0))
	match String(parsed.get("kind", "")):
		"plain":
			return {"has": true, "value": _round_half_up(float(base_v) * (1.0 + 0.01 * float(L)))}
		"cap":
			var t := minf(float(L), 100.0)
			var cap := float(parsed.get("cap", 0))
			return {"has": true, "value": _round_half_up(float(base_v) * (1.0 + (cap / 100.0) * (t / 100.0)))}
		"neg":
			var t2 := minf(float(L), 100.0)
			var p := float(parsed.get("p", 0))
			return {"has": true, "value": _round_half_up(float(base_v) * (1.0 - (t2 / 100.0) * (p / 200.0)))}
	return {"has": false, "value": 0}


## Math.round с округлением полувверх (как JS Math.round для неотрицательных, и для
## отрицательных округляет к +∞ при .5). Для наших значений достаточно floor(x+0.5).
static func _round_half_up(x: float) -> int:
	return int(floor(x + 0.5))


## Подставить все токены `%%` в строке текста для уровня L. Возвращает новую строку.
## Токены ищутся по всей строке; замена по позициям совпадений (не по подстроке),
## чтобы `40%%50` и `40%%` не путались.
static func resolve_text(level: int, text: String) -> String:
	var re := RegEx.new()
	re.compile("-?\\d+%%(?:-\\d+|\\d+)?")
	var found := re.search_all(text)
	if found.is_empty():
		return text
	var out := ""
	var last := 0
	for m in found:
		var start := m.get_start()
		var end := m.get_end()
		out += text.substr(last, start - last)
		var token := m.get_string()
		var r := resolve_percent_value(level, token)
		if bool(r.get("has", false)):
			out += str(int(r["value"]))
		else:
			out += token
		last = end
	out += text.substr(last)
	return out
