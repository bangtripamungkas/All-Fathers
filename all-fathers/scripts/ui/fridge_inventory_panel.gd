extends PanelContainer
## Placeholder food inventory, filled from the fridge's food_items list.

## Text colour for the item list (the panel background is light).
@export var item_color: Color = Color(0.15, 0.17, 0.2)

@onready var _items: VBoxContainer = $VBox/Items


## Called by InteractionUI with the interactable that opened this panel.
func setup(source: Node) -> void:
	var foods: PackedStringArray = PackedStringArray()
	if "food_items" in source:
		foods = source.get("food_items")
	for food in foods:
		var label := Label.new()
		label.text = "•  " + food
		label.add_theme_color_override("font_color", item_color)
		_items.add_child(label)
	if foods.is_empty():
		var empty := Label.new()
		empty.text = "(The fridge is empty.)"
		empty.add_theme_color_override("font_color", item_color)
		_items.add_child(empty)


func get_item_count() -> int:
	return _items.get_child_count()
