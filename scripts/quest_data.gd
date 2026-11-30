extends Resource
## Recurso editable en el Inspector que define una misión.
## Crea nuevas misiones con: clic derecho en data/quests > New Resource > QuestData.
##
## quest_type = &"kill" -> se completa eliminando enemigos con ese enemy_id.
## quest_type = &"find" -> se completa recogiendo objetos con ese item_id.
## En ambos casos el identificador se guarda en `target_enemy_id` (por compatibilidad).

@export var id: StringName = &""
@export var title: String = "Nueva misión"
@export var description: String = ""
@export var quest_type: StringName = &"kill"
@export var target_enemy_id: StringName = &""
@export var goal: int = 1
@export var reward_text: String = "Recompensa: experiencia"
## Objeto del inventario que se entrega al completar (id de Partida.ITEMS).
@export var reward_item: String = ""
## Monedas que se dan al completar.
@export var reward_coins: int = 0
## Si es una mision de busqueda, los objetos se entregan al NPC al completarla.
@export var consume_items: bool = false
## Pista que aparece si el jugador se pierde (se ve tambien con H).
@export_multiline var hint: String = ""
