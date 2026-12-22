class_name CardBase
extends Control
## Базовая карта Memento Mori.
## Хранит гнёзда и сообщает о событиях через Events. Не знает, как камни влияют на бой.

@onready var sockets: Array[Node] = [$Socket1, $Socket2, $Socket3]

## Вставить камень в гнездо по индексу. Сообщает о событии через шину.
func insert_gem(slot_index: int, gem_data: Resource) -> void:
	Events.gem_inserted.emit(gem_data, slot_index)

## Тестовый обработчик кнопки: вставляет пустой камень в первое гнездо.
func _on_test_button_pressed() -> void:
	insert_gem(0, null)
