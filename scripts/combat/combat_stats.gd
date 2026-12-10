extends Node
## Local player health and armor state for offline combat tests.

signal stats_changed(health: float, armor: float)
signal eliminated
signal downed

const MAX_HEALTH := 100.0
const MAX_ARMOR := 100.0
const ARMOR_ABSORPTION := 0.65

var health: float = MAX_HEALTH
var armor: float = 0.0
var is_downed := false
var downed_remaining := 25.0
const DOWNED_DURATION := 25.0


func _process(delta: float) -> void:
    if not is_downed:
        return
    downed_remaining = maxf(0.0, downed_remaining - delta)
    if downed_remaining <= 0.0:
        is_downed = false
        eliminated.emit()


func apply_damage(amount: float) -> void:
    if is_downed:
        return
    var incoming := maxf(0.0, amount)
    if incoming <= 0.0 or health <= 0.0:
        return
    var absorbed := minf(armor, incoming * ARMOR_ABSORPTION)
    armor = maxf(0.0, armor - absorbed)
    health = maxf(0.0, health - (incoming - absorbed))
    stats_changed.emit(health, armor)
    if health <= 0.0:
        is_downed = true
        downed_remaining = DOWNED_DURATION
        downed.emit()


func heal(amount: float) -> bool:
    if is_downed or amount <= 0.0 or health >= MAX_HEALTH:
        return false
    var before := health
    health = minf(MAX_HEALTH, health + amount)
    stats_changed.emit(health, armor)
    return health > before


func self_revive(heal_amount: float = 40.0) -> bool:
    if not is_downed or heal_amount <= 0.0:
        return false
    is_downed = false
    downed_remaining = DOWNED_DURATION
    health = clampf(heal_amount, 1.0, MAX_HEALTH)
    stats_changed.emit(health, armor)
    return true


func revive_from_teammate(heal_amount: float = 45.0) -> bool:
    if not is_downed or heal_amount <= 0.0:
        return false
    is_downed = false
    downed_remaining = DOWNED_DURATION
    health = clampf(heal_amount, 1.0, MAX_HEALTH)
    stats_changed.emit(health, armor)
    return true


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
    is_downed = false
    downed_remaining = DOWNED_DURATION
    stats_changed.emit(health, armor)
