extends Node
## Local offline backpack. Consumables are stored on pickup and used deliberately by the player.

signal inventory_changed

const MAX_SLOTS := 12
const MAX_STACK := 5
const ITEM_LABELS := {
    "med_kit": "MED KIT",
    "armor_plate": "ARMOR PLATE"
}

var stacks: Array[Dictionary] = []
var owner_player: Node


func setup(player_node: Node) -> void:
    owner_player = player_node


func add_item(item_id: String, potency: float) -> bool:
    if not ITEM_LABELS.has(item_id) or potency <= 0.0:
        return false
    for index in range(stacks.size()):
        var stack: Dictionary = stacks[index]
        if str(stack.get("id", "")) == item_id and is_equal_approx(float(stack.get("potency", 0.0)), potency):
            if int(stack.get("count", 0)) >= MAX_STACK:
                continue
            stack["count"] = int(stack["count"]) + 1
            stacks[index] = stack
            inventory_changed.emit()
            return true
    if stacks.size() >= MAX_SLOTS:
        return false
    stacks.append({"id": item_id, "count": 1, "potency": potency})
    inventory_changed.emit()
    return true


## Removes one stored item and returns its potency, or -1 when unavailable.
func take_item(item_id: String) -> float:
    for index in range(stacks.size()):
        var stack: Dictionary = stacks[index]
        if str(stack.get("id", "")) != item_id:
            continue
        var potency := float(stack.get("potency", 0.0))
        var remaining := int(stack.get("count", 0)) - 1
        if remaining <= 0:
            stacks.remove_at(index)
        else:
            stack["count"] = remaining
            stacks[index] = stack
        inventory_changed.emit()
        return potency
    return -1.0


func get_item_count(item_id: String) -> int:
    var total := 0
    for stack in stacks:
        if str(stack.get("id", "")) == item_id:
            total += int(stack.get("count", 0))
    return total


func use_item(item_id: String) -> bool:
    if owner_player == null or not ITEM_LABELS.has(item_id):
        return false
    var stats = owner_player.get("combat_stats")
    if stats == null:
        return false
    for index in range(stacks.size()):
        var stack: Dictionary = stacks[index]
        if str(stack.get("id", "")) != item_id:
            continue
        var potency := float(stack.get("potency", 0.0))
        var applied := false
        if item_id == "med_kit":
            applied = bool(stats.call("heal", potency))
        elif item_id == "armor_plate":
            applied = bool(stats.call("add_armor", potency))
        if not applied:
            return false
        var remaining := int(stack.get("count", 0)) - 1
        if remaining <= 0:
            stacks.remove_at(index)
        else:
            stack["count"] = remaining
            stacks[index] = stack
        inventory_changed.emit()
        return true
    return false


func get_summary() -> String:
    if stacks.is_empty():
        return "BACKPACK EMPTY\nCollect Med Kits and Armor Plates to store them here."
    var lines: Array[String] = []
    for stack in stacks:
        var item_id := str(stack.get("id", ""))
        var label := str(ITEM_LABELS.get(item_id, item_id.to_upper()))
        lines.append("%s  × %d  ·  +%d" % [label, int(stack.get("count", 0)), int(stack.get("potency", 0.0))])
    return "BACKPACK  ·  %d / %d SLOTS\n" % [stacks.size(), MAX_SLOTS] + "\n".join(lines)
