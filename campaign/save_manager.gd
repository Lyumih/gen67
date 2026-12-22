class_name SaveManager
extends Node
## Менеджер сохранения: пишет/читает JSON-конверт CampaignState в user://.
## Не AutoLoad (правила: только Events/GameState). Используется сценой/хабом.
## Формат — SaveCodec (версия схемы + миграции).

## Имя файла в user:// (можно переопределить для тестов).
@export var file_name: String = SaveCodec.SAVE_FILE_DEFAULT

var _path: String:
	get:
		return "user://" + file_name


func save_campaign(campaign: CampaignState) -> bool:
	var json_text := SaveCodec.to_json(campaign)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: не удалось открыть на запись: %s" % _path)
		return false
	f.store_string(json_text)
	f.close()
	return true


## Возвращает { ok, campaign, error } — как SaveCodec.from_envelope.
func load_campaign() -> Dictionary:
	if not FileAccess.file_exists(_path):
		return {"ok": false, "campaign": null, "error": "no_file"}
	var f := FileAccess.open(_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "campaign": null, "error": "open_failed"}
	var text := f.get_as_text()
	f.close()
	var env := SaveCodec.parse_json(text)
	if env.is_empty():
		return {"ok": false, "campaign": null, "error": "bad_json"}
	return SaveCodec.from_envelope(env)


func delete_save() -> bool:
	if not FileAccess.file_exists(_path):
		return false
	var abs_path := ProjectSettings.globalize_path(_path)
	var err := DirAccess.remove_absolute(abs_path)
	return err == OK


func has_save() -> bool:
	return FileAccess.file_exists(_path)
