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

# --- Combat (Срез 1, чистое ядро) ---
signal battle_started(state: CombatState)
signal turn_advanced(actor_id: String, round_number: int)
signal unit_attacked(attacker_id: String, target_id: String, damage: int)
signal unit_moved(unit_id: String, x: int, y: int)
signal unit_died(unit_id: String)
signal battle_finished(phase: int)

# --- Memento (Срез 3: связь с боем) ---
signal card_leveled_up(card_id: String, new_level: int)
signal mod_leveled_up(unit_id: String, slot_index: int)

# --- Combat (Срез 12: proc-события в UI) ---
signal proc_triggered(unit_id: String, source: String, detail: String)
