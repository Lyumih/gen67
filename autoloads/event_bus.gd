extends Node
## Глобальная шина сигналов (Event Bus).
## Единственный разрешённый способ связи между несвязанными системами.
## См. AGENTS.md, раздел "Архитектура".
##
## Правила:
## - Сигналы — в прошедшем времени (что уже произошло).
## - Не добавляй здесь логику, только объявления сигналов.

# --- Memento Mori ---
signal card_played(card_data: Resource)
signal gem_inserted(gem_data: Resource, socket_index: int)
signal gem_removed(gem_data: Resource, socket_index: int)

# --- Combat ---
signal enemy_died(enemy: Node, position: Vector2)
signal player_damaged(amount: int, remaining_health: int)
