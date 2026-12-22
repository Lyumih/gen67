class_name SaveCodec
extends RefCounted
## Кодек сохранения (версия схемы + миграции). См. docs/08_architecture.md.
## Аналог gen-sp/persistence/schema.ts: SaveEnvelopeV1 { version, campaign }.
## В Godot формат — JSON-словарь; версия схемы в конверте.

## Текущая версия схемы сохранения (растёт при изменении структуры).
const SAVE_VERSION: int = 1
## Ключ/имя файла по умолчанию в user://.
const SAVE_FILE_DEFAULT: String = "gen67_save.json"


## Обернуть кампанию в конверт с версией.
static func to_envelope(campaign: CampaignState) -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"campaign": campaign.to_dict(),
	}


## Развернуть конверт в CampaignState. Поддерживает старые версии через миграцию.
## Возвращает { "ok": bool, "campaign": CampaignState|null, "error": String }.
static func from_envelope(env: Dictionary) -> Dictionary:
	env = _migrate(env)
	var version := int(env.get("version", 0))
	if version != SAVE_VERSION:
		return {"ok": false, "campaign": null, "error": "unsupported_version"}
	var cdata = env.get("campaign", {})
	if not (cdata is Dictionary):
		return {"ok": false, "campaign": null, "error": "bad_campaign"}
	return {"ok": true, "campaign": CampaignState.from_dict(cdata), "error": ""}


## Миграция старых версий к актуальной. Пока — только v0 → v1 (без изменений).
static func _migrate(env: Dictionary) -> Dictionary:
	var version := int(env.get("version", 0))
	if version < 1:
		# v0 (до введения версии): кампании без поля version -> считаем v1-совместимой.
		env = env.duplicate(true)
		if not env.has("campaign") and env.has("gold"):
			# старое «голое» состояние -> в конверт кампании.
			env = {"version": 1, "campaign": env}
		else:
			env["version"] = 1
	return env


## Сериализовать конверт в JSON-строку.
static func to_json(campaign: CampaignState) -> String:
	return JSON.stringify(to_envelope(campaign), "\t")


## Разобрать JSON-строку в конверт. Возвращает Dictionary (пустой при ошибке).
static func parse_json(text: String) -> Dictionary:
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}
