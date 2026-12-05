extends Node
## Local player health and armor state for offline combat tests.

signal stats_changed(health: float, armor: float)
signal eliminated

const MAX_HEALTH := 100.0
const MAX_ARMOR := 100.0
const ARMOR_ABSORPTION := 0.65

var health: float = MAX_HEALTH
var armor: float = 0.0


func apply_damage(amount: float) -> void:
    var incoming := maxf(0.0, amount)
    if incoming <= 0.0 or health <= 0.0:
        return
    var absorbed := minf(armor, incoming * ARMOR_ABSORPTION)
    armor = maxf(0.0, armor - absorbed)
    health = maxf(0.0, health - (incoming - absorbed))
    stats_changed.emit(health, armor)
    if health <= 0.0:
        eliminated.emit()


func heal(amount: float) -> bool:
    if amount <= 0.0 or health >= MAX_HEALTH:
        return false
    var before := health
    health = minf(MAX_HEALTH, health + amount)
    stats_changed.emit(health, armor)
    return health > before


func add_armor(amount: float) -> bool:
    if amount <= 0.0 or armor >= MAX_ARMOR:
        return false
    var before := armor
    armor = minf(MAX_ARMOR, armor + amount)
    stats_changed.emit(health, armor)
    return armor > before


func reset() -> void:
    health = MAX_HEALTH
    armor = 0.0
    stats_changed.emit(health, armor)
