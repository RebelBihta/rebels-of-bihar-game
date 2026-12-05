extends SceneTree
## Lightweight automated checks for the offline Phase 2 systems.

func _initialize() -> void:
    call_deferred("_run_tests")


func _check(condition: bool, message: String) -> void:
    if not condition:
        push_error("PHASE2_SMOKE_FAIL: " + message)
        quit(1)


func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/gameplay/test_ground.tscn")
    _check(packed != null, "practice scene resource loads")
    var scene = packed.instantiate()
    root.add_child(scene)
    await process_frame

    var player = scene.get("player")
    var vehicle = scene.get("vehicle")
    var safe_zone = scene.get("safe_zone")
    _check(player != null, "player is spawned")
    _check(vehicle != null, "practice vehicle is spawned")
    _check(safe_zone != null, "safe zone is spawned")
    _check(player.is_in_group("player"), "player group is registered")

    var weapons = player.get("weapon_system")
    _check(weapons != null, "weapon controller is attached")
    _check(weapons.main_slots.size() == 2, "exactly two main slots exist")
    _check(weapons.current_weapon_id() == "carbine", "default carbine is equipped")
    weapons.select_slot(1)
    _check(weapons.current_weapon_id() == "shotgun", "second main slot switches")
    weapons.select_slot(2)
    _check(weapons.current_weapon_id() == "pistol", "pistol sidearm switches")
    _check(weapons.add_reserve_ammo("shotgun", 8), "shotgun ammo pickup adds reserve")
    _check(weapons.get_loadout_text().contains("PISTOL SIDEARM"), "loadout text includes pistol")

    var stats = player.get("combat_stats")
    _check(stats != null, "health and armor stats are attached")
    _check(stats.add_armor(50.0), "armor can be collected")
    stats.apply_damage(20.0)
    _check(float(stats.get("health")) < 100.0, "damage reduces health after armor")
    _check(float(stats.get("armor")) < 50.0, "damage consumes armor")
    _check(stats.heal(10.0), "med kit heals player")

    var targets: Array = get_nodes_in_group("damageable")
    _check(targets.size() >= 3, "stationary practice targets are spawned")
    targets[0].apply_damage(25.0)
    _check(float(targets[0].get("health")) < 100.0, "practice target receives hits")

    vehicle.enter(player)
    _check(vehicle.get("driver") == player, "player enters vehicle")
    _check(not player.visible, "player model hides while driving")
    vehicle.exit()
    _check(vehicle.get("driver") == null, "player exits vehicle")
    _check(player.visible, "player model returns after vehicle exit")

    player.start_drop()
    _check(bool(player.get("drop_active")), "drop test starts")
    _check(bool(player.deploy_parachute()), "parachute can be deployed")
    _check(bool(player.get("parachute_deployed")), "parachute state becomes active")

    print("PHASE2_SMOKE_PASS")
    quit(0)
