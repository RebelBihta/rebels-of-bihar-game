# REBELS OF BIHAR — MASTER IMPLEMENTATION PLAN

This is the implementation contract. It is a plan, not a claim that these systems are already implemented.

## Locked product rules
- Engine: Godot 4 / GDScript; Blender for original 3D assets where practical.
- Budget: ₹0. No paid services, assets, plugins, hosting, or APIs.
- Targets: Android first-class; Windows supported. Browser export is optional.
- Ranked only. Never add Casual or Unranked.
- Team queues: Solo (1), Duo (2), Squad (4).
- Target lobby: up to 40 players, only if measured server/network performance supports it.
- Exactly two main weapon slots.
- Bihar-inspired battleground including Bihta — The Rebel Zone.
- Never present bots, simulated opponents, fake matchmaking, or local dummy sessions as real online players.
- First deliver a complete offline playable prototype. Online ranked multiplayer is a later, separately tested milestone.

## Phase gates

### Gate 0 — Source integrity
1. Preserve original Phase 1 source and record its commit SHA.
2. Verify the complete Godot project opens with its declared Godot version.
3. Run headless editor import and capture parse/import errors.
4. Launch the main scene; test Android touch controls and Windows keyboard/mouse.
5. Keep a known-good backup before broad changes.

### Gate 1 — Core offline gameplay
1. Player controller: movement, camera, sprint, crouch, jump, mobile touch layout.
2. Health, armor, damage, knockdown/death, test-only respawn.
3. Weapon framework: two slots, reload, ammo, recoil, fire modes and hit validation.
4. Loot pickups and inventory UI; enforce the two-main-weapon limit in logic.
5. Match loop: staging, spawn/drop, playable area, shrinking safe zone and final winner.
6. Practice bots only if clearly labeled offline; never count them as online ranked opponents.
7. Pause/settings, sensitivity, graphics and audio settings.
8. Save settings and local non-competitive preferences.

### Gate 2 — Audio and feedback
1. Named buses: Master, Music, SFX, UI and Ambient.
2. Original or appropriately licensed placeholder sounds for UI, footsteps, weapons, impacts, zone warnings and ambience.
3. Verify every AudioStreamPlayer has a valid stream, bus and playback trigger.
4. Verify bus routing and saved volume settings; avoid mute/zero-volume defaults.
5. Test Android speaker, wired/Bluetooth output and Windows.
6. Add an audio self-test; missing assets should produce a clear development warning.

### Gate 3 — Map and content
1. Expand Bihar-inspired map with readable landmarks, cover, interiors and fair traversal.
2. Make Bihta — The Rebel Zone a signature named area.
3. Use original low-poly/procedural assets first for budget and performance.
4. Add LOD/visibility ranges, simplified collision and mobile texture budgets.
5. Keep map boundaries, spawn fairness and safe-zone paths testable.

### Gate 4 — Ranked rules (local simulation first)
1. Ranked-only queue UI and rules; no Casual/Unranked buttons.
2. Solo/Duo/Squad team sizes: 1/2/4.
3. Define rank tiers, rating points, placement, eliminations and assists scoring.
4. Define season identity, reset policy, rewards and rank protection.
5. Local test results must be labeled local/test data, never global online rank.

### Gate 5 — Real online multiplayer
1. Verify a genuinely free hosting/backend option, quotas, sleep limits, bandwidth, region and terms before selection.
2. Server-authoritative match state. Clients must not decide damage, inventory, final position, rank points or results.
3. Authenticate sessions; validate RPC payloads, rate-limit requests and handle disconnect/reconnect.
4. Implement real Ranked Solo/Duo/Squad matchmaking and server-side team composition.
5. Test latency, packet loss, reconnects, crashes, match completion and cheating surfaces.
6. Start with small real player counts; scale toward 40 only after load tests prove capacity.
7. If free infrastructure cannot reliably support the target, keep online matchmaking disabled and explain why. Never fake it.

## Quality gates
- No GDScript parse errors or missing resource references.
- Main menu, settings, pause and return-to-menu paths work.
- No broken scene transitions or missing input actions.
- Touch controls do not cover essential HUD elements on common phone aspect ratios.
- Audio test passes on Android and Windows.
- Two-weapon limit is enforced in UI and game logic.
- Ranked-only rule is enforced in navigation and matchmaking logic.
- Offline mode is labeled and does not award online rank.
- Android and Windows exports are installed/tested, not merely generated.
- Performance is profiled on a real mid-range Android device before claiming optimization.
- Every milestone has a changelog, test notes and rollback point.

## Immediate source audit
When the complete Phase 1 tree is available:
- Inspect all GDScript, scenes, resources, project settings, export presets and workflows.
- Trace main scene, autoloads, input map, audio buses and every sound playback path.
- Reproduce the reported no-sound issue before changing audio code.
- Check resource paths, node paths, signal connections and mobile input routing.
- Implement remaining offline systems as one integrated milestone, then test and report exact pass/fail results.
- Never overwrite the original project backup.

## Current verified baseline
The repository README describes Phase 1 as a main menu/settings/pause, primitive third-person character, basic movement, a test map including Bihta station, and touch plus keyboard/mouse controls. It explicitly lists weapons, inventory, health/armor, loot, bots, zone, parachute, ranked, vehicles, audio, Blender animations and multiplayer/backend as not yet built. The project configuration declares Godot 4.3 and GL Compatibility. Recheck these statements against the complete source tree before implementation.