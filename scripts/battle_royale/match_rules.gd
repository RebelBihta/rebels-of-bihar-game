extends RefCounted
## Shared local rules foundation. Scores are test-only and never change online rank.

const QUEUE_SOLO := "SOLO"
const QUEUE_DUO := "DUO"
const QUEUE_SQUAD := "SQUAD"

static func normalize_queue(mode: String) -> String:
    var value := mode.strip_edges().to_upper()
    return value if value in [QUEUE_SOLO, QUEUE_DUO, QUEUE_SQUAD] else QUEUE_SOLO


static func team_size(mode: String) -> int:
    match normalize_queue(mode):
        QUEUE_DUO:
            return 2
        QUEUE_SQUAD:
            return 4
        _:
            return 1


static func placement_points(placement: int) -> int:
    if placement <= 0:
        return 0
    if placement == 1:
        return 100
    if placement == 2:
        return 75
    if placement == 3:
        return 60
    if placement <= 5:
        return 40
    if placement <= 10:
        return 20
    return 5


static func calculate_local_score(placement: int, eliminations: int, assists: int, survival_seconds: float) -> int:
    var placement_score := placement_points(placement)
    var elimination_score := maxi(0, eliminations) * 10
    var assist_score := maxi(0, assists) * 5
    var survival_score := mini(30, maxi(0, int(floor(survival_seconds / 60.0)) * 2))
    return placement_score + elimination_score + assist_score + survival_score


## Deterministic offline supply-cache roll for repeatable QA. No paid or network loot.
static func roll_supply_cache(seed_value: int) -> Array[Dictionary]:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var pool: Array[Dictionary] = [
        {"type": 0, "amount": 35, "label": "MED KIT", "weight": 22},
        {"type": 1, "amount": 50, "label": "ARMOR PLATE", "weight": 18},
        {"type": 2, "weapon": "carbine", "amount": 40, "label": "CARBINE AMMO", "weight": 25},
        {"type": 2, "weapon": "shotgun", "amount": 16, "label": "SHOTGUN AMMO", "weight": 15},
        {"type": 2, "weapon": "pistol", "amount": 30, "label": "PISTOL AMMO", "weight": 18},
        {"type": 3, "attachment": "red_dot", "amount": 1, "label": "RED DOT OPTIC", "rarity": 1, "weight": 8},
        {"type": 3, "attachment": "compensator", "amount": 1, "label": "COMPENSATOR", "rarity": 1, "weight": 7},
        {"type": 3, "attachment": "angled_grip", "amount": 1, "label": "ANGLED GRIP", "rarity": 2, "weight": 5},
        {"type": 3, "attachment": "scope_2x", "amount": 1, "label": "2X SCOPE", "rarity": 3, "weight": 2}
    ]
    var results: Array[Dictionary] = []
    for roll_index in range(4):
        var total_weight := 0
        for entry in pool:
            total_weight += int(entry["weight"])
        var ticket := rng.randi_range(1, total_weight)
        for entry in pool:
            ticket -= int(entry["weight"])
            if ticket <= 0:
                var item: Dictionary = entry.duplicate(true)
                item.erase("weight")
                item["cache_roll"] = roll_index
                results.append(item)
                break
    return results
