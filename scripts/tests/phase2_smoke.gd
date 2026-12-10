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
    _check(player.get("camera") != null, "third-person camera is attached for stance and sprint FOV")
    _check(ResourceLoader.exists("res://assets/characters/infantry_soldier.glb"), "licensed Infantry Soldier GLB is present")
    _check(bool(player.get("use_rigged_character")), "player loads the rigged Infantry Soldier instead of the procedural fallback")
    var character_player = player.get("character_animation_player")
    _check(character_player != null, "rigged soldier AnimationPlayer is discovered")
    _check(character_player.has_animation("Idle"), "rigged soldier Idle animation is imported")
    _check(character_player.has_animation("Walk"), "rigged soldier Walk animation is imported")
    _check(character_player.has_animation("Run"), "rigged soldier Run animation is imported")
    player.call("_play_character_animation", "Walk")
    _check(player.get("active_character_animation") == "Walk", "rigged soldier switches to Walk animation")
    player.call("_play_character_animation", "Idle")

    var weapons = player.get("weapon_system")
    _check(weapons != null, "weapon controller is attached")
    _check(weapons.get("weapon_visual") != null, "detailed weapon visual is attached")
    _check(weapons.get("muzzle_flash") != null, "muzzle flash visual is attached")
    _check(weapons.get("magazine_visual") != null, "animated magazine visual is attached")
    _check(weapons.has_method("_update_weapon_motion"), "weapon recoil and sway animation is available")
    _check(weapons.has_method("get_reticle_gap"), "dynamic reticle spread calculation is available")
    _check(weapons.get_reticle_gap() > 0.0, "reticle spread returns a positive screen gap")
    _check(scene.find_child("CombatReticle", true, false) != null, "responsive combat reticle is attached to the HUD")
    _check(weapons.has_method("_spawn_hit_spark"), "weapon impact spark effect is available")
    _check(not bool(weapons.get("muzzle_flash").visible), "muzzle flash starts hidden")
    if not bool(player.get("use_rigged_character")):
        _check(player.get("torso_visual") != null, "procedural fallback torso visual is attached")
        _check(player.get("helmet_visual") != null, "procedural fallback helmet visual is attached")
    _check(vehicle.get("wheels").size() == 8, "vehicle tyres and hubs are included in wheel animation")
    _check(vehicle.get("front_wheel_mounts").size() == 2, "front wheels have independent steering mounts")
    _check(vehicle.get("vehicle_visual") != null, "vehicle body visual supports responsive suspension motion")
    _check(load("res://shaders/bihta_ground.gdshader") != null, "procedural terrain shader loads")
    _check(load("res://shaders/nh83_asphalt.gdshader") != null, "procedural asphalt shader loads")
    _check(weapons.main_slots.size() == 2, "exactly two main slots exist")
    _check(weapons.WEAPONS.has("smg") and weapons.WEAPONS.has("sniper") and weapons.WEAPONS.has("dmr") and weapons.WEAPONS.has("lmg"), "expanded weapon catalogue is available")
    _check(weapons.has_method("equip_weapon_in_selected_slot"), "weapon pickups replace only a selected main slot")
    _check(player.appearance_system != null, "player appearance system is attached")
    var outfit_before: String = str(player.appearance_system.get_outfit_name())
    var outfit_after: String = str(player.appearance_system.cycle_outfit())
    _check(outfit_after != outfit_before, "player can switch saved outfit presets")
    _check(scene.has_method("_build_world_expansion") and scene.has_method("_build_logistics_depot"), "expanded Bihta battleground landmarks are available")
    _check(weapons.current_weapon_id() == "carbine", "default carbine is equipped")
    weapons.select_slot(1)
    _check(weapons.current_weapon_id() == "shotgun", "second main slot switches")
    weapons.select_slot(2)
    _check(weapons.current_weapon_id() == "pistol", "pistol sidearm switches")
    _check(weapons.add_reserve_ammo("shotgun", 8), "shotgun ammo pickup adds reserve")
    weapons.select_slot(0)
    _check(weapons.equip_weapon_in_selected_slot("smg"), "SMG can replace the selected main slot")
    _check(weapons.main_slots.size() == 2 and weapons.main_slots[0] == "smg", "weapon pickup preserves exactly two main slots")
    weapons.select_slot(1)
    _check(weapons.get_loadout_text().contains("PISTOL SIDEARM"), "loadout text includes pistol")

    var stats = player.get("combat_stats")
    var inventory = player.get("inventory")
    _check(stats != null, "health and armor stats are attached")
    _check(inventory != null, "player backpack is attached")
    _check(stats.add_armor(50.0), "armor can be collected")
    stats.apply_damage(20.0)
    _check(float(stats.get("health")) < 100.0, "damage reduces health after armor")
    _check(float(stats.get("armor")) < 50.0, "damage consumes armor")
    _check(stats.heal(10.0), "med kit heals player")

    var targets: Array = get_nodes_in_group("damageable")
    _check(targets.size() >= 3, "stationary practice targets are spawned")
    var target_health_before: float = float(targets[0].get("health"))
    var headshot := bool(targets[0].call("apply_hit", 10.0, targets[0].to_global(Vector3(0, 1.75, 0))))
    _check(headshot, "upper-body hit zone registers a headshot")
    _check(float(targets[0].get("health")) <= target_health_before - 19.9, "headshots apply double damage")
    targets[0].apply_damage(25.0)
    _check(float(targets[0].get("health")) < 100.0, "practice target receives hits")

    vehicle.enter(player)
    _check(vehicle.get("driver") == player, "player enters vehicle")
    _check(not player.visible, "player model hides while driving")
    vehicle.exit()
    _check(vehicle.get("driver") == null, "player exits vehicle")
    _check(player.visible, "player model returns after vehicle exit")

    var pickup_script = load("res://scripts/inventory/loot_pickup.gd")
    var armor_pickup = pickup_script.new()
    armor_pickup.pickup_type = 1
    armor_pickup.amount = 20
    armor_pickup.label_text = "TEST ARMOR"
    root.add_child(armor_pickup)
    await process_frame
    var armor_before := float(stats.get("armor"))
    var armor_items_before := int(inventory.get_item_count("armor_plate"))
    armor_pickup.call("_on_body_entered", player)
    _check(int(inventory.get_item_count("armor_plate")) == armor_items_before + 1, "armor pickup is stored in backpack")
    _check(float(stats.get("armor")) == armor_before, "armor is not auto-applied on pickup")
    _check(inventory.use_item("armor_plate"), "stored armor plate can be used")
    _check(float(stats.get("armor")) > armor_before, "using armor plate increases armor")

    var weapon_pickup = pickup_script.new()
    weapon_pickup.pickup_type = 3
    weapon_pickup.weapon_pickup_id = "sniper"
    weapon_pickup.label_text = "TEST SNIPER"
    root.add_child(weapon_pickup)
    await process_frame
    weapon_pickup.call("_on_body_entered", player)
    _check(weapons.main_slots[1] == "sniper", "sniper loot replaces the selected second main slot")
    weapons.select_slot(0)
    _check(weapons.add_attachment("red_dot"), "red-dot optic can be fitted")
    _check(not weapons.add_attachment("4x_scope"), "only one optic can occupy the weapon rail")
    _check(weapons.add_attachment("vertical_grip"), "vertical grip can be fitted")
    _check(weapons.weapon_attachments["smg"].has("red_dot"), "weapon attachments are stored on the equipped weapon")

    var med_pickup = pickup_script.new()
    med_pickup.pickup_type = 0
    med_pickup.amount = 35
    med_pickup.label_text = "TEST MED KIT"
    root.add_child(med_pickup)
    await process_frame
    stats.apply_damage(30.0)
    var med_items_before := int(inventory.get_item_count("med_kit"))
    med_pickup.call("_on_body_entered", player)
    _check(int(inventory.get_item_count("med_kit")) == med_items_before + 1, "med kit pickup is stored in backpack")
    var health_before_use := float(stats.get("health"))
    _check(inventory.use_item("med_kit"), "stored med kit can be used")
    _check(float(stats.get("health")) > health_before_use, "using med kit restores health")

    var ammo_pickup = pickup_script.new()
    ammo_pickup.pickup_type = 2
    ammo_pickup.ammo_weapon_id = "pistol"
    ammo_pickup.amount = 10
    ammo_pickup.label_text = "TEST PISTOL AMMO"
    root.add_child(ammo_pickup)
    await process_frame
    var pistol_reserve_before := int(weapons.reserve_ammo["pistol"])
    ammo_pickup.call("_on_body_entered", player)
    _check(int(weapons.reserve_ammo["pistol"]) > pistol_reserve_before, "pistol ammo pickup applies")

    player.start_drop()
    _check(bool(player.get("drop_active")), "drop test starts")
    _check(bool(player.deploy_parachute()), "parachute can be deployed")
    _check(bool(player.get("parachute_deployed")), "parachute state becomes active")

    var game_over_layer = scene.get("game_over_layer")
    stats.apply_damage(500.0)
    _check(game_over_layer.visible, "elimination screen appears at zero health")
    _check(paused, "elimination pauses the offline practice run")
    paused = false

    print("PHASE2_SMOKE_PASS")
    quit(0)
