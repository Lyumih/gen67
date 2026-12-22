extends Node
## Тестовый слушатель шины сигналов (только для test_memento.tscn).
## Подтверждает, что сигнал gem_inserted доходит до подписчиков.

func _ready() -> void:
	Events.gem_inserted.connect(_on_gem_inserted)

func _on_gem_inserted(gem_data: Resource, socket_index: int) -> void:
	push_warning("TEST: gem_inserted socket=%d gem=%s" % [socket_index, str(gem_data)])
