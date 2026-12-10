extends StaticBody3D
## Clearly labelled stationary practice target. It is not an AI bot or online opponent.

signal health_changed(current: float, maximum: float)
signal destroyed

@export var max_health: float = 100.0
var health: float = 100.0
var label_3d: Label3D


func _ready() -> void:
    health = max_health
    collision_layer = 1
    collision_mask = 0
    add_to_group("damageable")


func apply_hit(amount: float, world_hit_position: Vector3) -> bool:
    var local_hit := to_local(world_hit_position)
    var is_headshot := local_hit.y >= 1.58
    apply_damage(amount * (2.0 if is_headshot else 1.0))
    return is_headshot


func apply_damage(amount: float) -> void:
    if health <= 0.0:
        return
    health = maxf(0.0, health - maxf(0.0, amount))
    health_changed.emit(health, max_health)
    if label_3d != null:
        label_3d.text = "TARGET  %d%%" % int(round(health / max_health * 100.0))
    if health <= 0.0:
        destroyed.emit()
        queue_free()
