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

## Source audit status
- The original ZIP archive has been unpacked into tracked Godot source files; backup branches were kept before source and gameplay changes.
- The main scene, autoloads, input map, player controller, test-ground scene and project settings have been inspected.
- Godot 4.3 headless editor import, main-menu startup and combat-scene startup are automated in GitHub Actions.
- A mechanics smoke script now checks weapon slots, ammo, loadout, health/armor, practice targets, vehicle enter/exit and parachute deployment.
- Initial procedural audio playback is now wired through named Master, Music, SFX, UI and Ambient buses. Runtime-generated original PCM placeholders cover footsteps, gunfire, reload, impacts, pickups, zone warnings and outdoor ambience. Recorded production sounds/music and real-device listening QA remain outstanding.

## Current implementation progress (2026-12-06)
### Implemented in the offline prototype
- Third-person movement, camera, settings, pause and mobile touch controls.
- Exactly two main weapon slots (carbine + shotgun) and one separate pistol sidearm.
- Hitscan fire, ammo/reserve, reload, spread, recoil, hit feedback and loadout panel.
- Stationary practice targets; they are not bots or online players.
- Player HP/armor, Med Kit and Armor Plate pickups, plus carbine/shotgun/pistol ammo pickups.
- Shrinking offline safe zone with outside-zone damage.
- One drivable vehicle prototype with hold-to-accelerate, brake/reverse, steering and enter/exit.
- Optional 58 m freefall and manually deployed parachute glide test (not a plane-based match drop).
- Bihta-inspired placeholder map with station, village, market, canal bridge, industrial yard and tech base landmarks.

### Still not implemented
- Full backpack/inventory and final loot tables.
- Expanded multi-bot match population, online plane route/drop polish, authoritative match-end flow and server-backed winner validation (initial two-bot offline flow is now implemented).
- Multiple vehicle types, vehicle damage and final vehicle physics.
- Final production Bihar battleground, interiors, cover balancing and final character/weapon art.
- Production-quality recorded sound effects/music and device listening QA (initial procedural audio buses, cues and self-test now implemented).
- Ranked matchmaking, seasons, leaderboards and real multiplayer/backend.
- Real Android device visual/touch/performance QA.

## Next execution gates
1. Test Phase 2 controls on a real Android phone in landscape; tune touch positions, vehicle steering, parachute landing and pickup overlap.
2. Complete the audio audit and add original/licensed placeholder sound assets with verified bus routing.
3. Expand the Bihta map with cover, interiors, fair traversal and quality/performance budgets.
4. Expand offline AI bot population and tune aircraft/drop/winner flow; keep every result clearly labelled offline until server-authoritative multiplayer exists.
5. Design ranked-only data and scoring, but do not award online ranks before a server-authoritative backend exists.
6. Evaluate genuinely free backend options and quotas before enabling any online matchmaking.

## Current execution update (2026-12-10 — offline match lifecycle)
- Added a local match controller with WAITING, COUNTDOWN, AIRDROP, ACTIVE, WON and LOST phases.
- Added a procedural transport plane crossing the Bihta test area, a 5-second pre-drop countdown, player freefall and existing parachute deployment.
- Player landing now emits a signal; match combat becomes active only after touchdown.
- The controller tracks the two existing offline enemy bots and declares a local champion only after all are eliminated; player elimination produces a loss state.
- Added START MATCH, live phase/status text and CHAMPION/ELIMINATED result UI with retry.
- This is not an online lobby, full 100-player match, server-authoritative game or ranked award. More bots, balanced spawn/flight design, real-device QA and multiplayer backend remain separate work.
- Godot 4.3 GitHub Actions runs 231 and 232 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 smoke tests, including the new match lifecycle and winner checks.

## Current execution update (2026-12-10 — procedural audio foundation)
- Added a Godot audio bus layout with Master, Music, SFX, UI and Ambient buses.
- Added an AudioManager autoload that synthesizes short original PCM WAV placeholder sounds at runtime; no copyrighted audio downloads or paid assets.
- Wired footstep cadence to player movement; weapon firing, reload, impact confirmation, pickup feedback, safe-zone warning and looping Bihta ambience.
- Settings now persist independent Master, SFX/UI and Ambient levels and expose an audio self-test.
- Phase 2 smoke test now checks all five buses, procedural clip creation and ambience playback.
- Godot 4.3 GitHub Actions run 227 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including the audio checks.
- The Music bus is reserved but intentionally has no soundtrack yet. These are functional placeholders, not final recorded audio; Android speaker/Bluetooth and Windows listening QA remain required.

## Current execution update (2026-12-10 — mobile controls hardening)
- Virtual joystick and action buttons now scale to viewport size with safe bounds for compact landscape screens.
- Multi-touch button ownership is explicit; extra fingers cannot steal an active fire/jump/reload press.
- Look-drag input avoids the top HUD/map and lower action cluster to reduce accidental camera movement.
- Focus-loss cleanup releases all held virtual actions.
- Added automated smoke assertions for touch jump, held-fire multi-touch, sticky crouch cleanup, compact layout and joystick movement.
- Godot 4.3 GitHub Actions run 217 passed editor import/script parsing, main-menu startup, combat-scene startup and Phase 2 mechanics smoke tests, including the new touch-control assertions. This is code-level regression coverage, not a substitute for real Android device testing.

## Current execution update (2026-12-10)
### Realistic character asset integration
- Main player visual now attempts to instantiate the repository's `soldier_human.glb` asset.
- Procedural soldier remains available as a fallback if the imported GLB cannot be loaded.
- AnimationPlayer discovery and best-effort clip selection are wired for idle, walk, run and jump/fall states when matching clips exist in the asset.
- Gameplay capsule, movement controller, camera and combat logic remain separate from the render asset.
- Automated validation is pending; asset orientation, scale, skeleton clips, weapon grip and Android frame-time still require visual/device QA.

## Current verified baseline
The repository now contains the unpacked Godot 4.3 source and a passing headless Phase 2 mechanics test run. The latest successful automated run checked editor parsing, main-menu startup, combat-scene startup and the mechanics smoke script. These checks do not replace real-device testing or prove visual quality/performance. Keep the original backup branches and never describe offline prototypes as online battle royale features.

### Current execution update (2026-12-10 — tactical map and weapon visuals)
- Added a live tactical minimap to the gameplay HUD, with tap-to-expand full-screen view, player marker/facing, landmark markers and live safe-zone ring.
- Expanded map uses square world proportions and does not pause the match. Mobile touch movement is released/disabled while the map is open.
- Added procedural firearm detail geometry while preserving existing combat tuning and weapon slot limits.
- Godot 4.3 automated validation passed in GitHub Actions run 134. Real Android screen-layout, tap-target, frame-rate and soldier/weapon grip checks remain outstanding.


### Current execution update (2026-12-10 — Bihar place labels)
- Expanded map now displays the previously specified Bihar locations: Patna, Bodh Gaya, Rajgir, Nalanda, Vaishali, Sasaram, Madhubani and Valmiki Nagar.
- Added Gandhi Maidan, Ganga Riverfront and Rohtas Fortress, plus Bihta / IIT Patna (Amhara) / NIT Patna - Bihta / NSIT (Amhara).
- Statewide map is explicitly schematic; the current playable world remains the smaller Bihta prototype. A larger geographically grounded Bihar battleground is a separate world-building milestone.


## Current execution update (2026-12-10 — local queue, scoring and loot foundation)
- Added reusable Solo/Duo/Squad queue definitions with team sizes 1/2/4 and a gameplay selector. This is configuration for the offline prototype, not a party system or online queue.
- Added local match scoring: placement points, elimination points, assist points and capped survival-time points. Match results display an offline test score only; they never award rank rating or online progression.
- Added three seeded supply-cache locations, each distributing four deterministic collectible items from the current health/armor/ammo pool.
- Added smoke assertions for queue sizing, score math, deterministic cache contents, cache pickup population and Squad result metadata.
- Next requirements before genuine Duo/Squad play: spawn allied teammates, team ownership/target filtering, revive and shared-team rules, team placement logic, then network-authoritative matchmaking and scoring. No fake players or matchmaking are permitted.
- Final validation: Godot 4.3 GitHub Actions run 239 passed editor import/script parsing, main-menu startup, combat-scene startup and the Phase 2 mechanics smoke suite, including queue, score and loot-cache assertions. This remains headless code validation; Android/Windows device QA is pending.

## Current execution update (2026-12-10 — squad companions and revive)
- Duo and Squad now spawn one and three local AI companions respectively. Companions follow in a basic formation and provide lightweight close-range support fire after the drop phase.
- Companions can be damaged, enter a 30-second downed state and be revived by the player through a four-second close-range channel. Leaving the interaction radius cancels the revive; successful revival restores 45 HP and adds one local assist to the practice score.
- HUD includes a revive control, and queue selection is locked once a match begins.
- Remaining work for a production team system: navigation/pathfinding, teammate weapon/inventory/loadout, robust team target filtering and cover behavior, teammate revive of a downed player, team wipe/placement rules, and network-authoritative parties/matchmaking. These local AI systems are not online multiplayer.
- Validation: Godot 4.3 GitHub Actions run 245 passed editor import/script parsing, main scene, combat scene and the Phase 2 smoke suite, including squad spawn, downed-state, four-second revive and assist-score checks. Android/Windows device QA is still pending.


## Offline squad tactical command milestone
- [x] Add FOLLOW, HOLD and AGGRESSIVE orders to local squad AI.
- [x] Expose orders through the Duo/Squad HUD and propagate them through match flow.
- [x] Add smoke coverage for order validation and propagation.
- [ ] Tune navigation, cover selection, line-of-sight, revive prioritization and weapon behavior against real play sessions.
- [ ] Design secure server-authoritative teammate commands before any online ranked implementation.


## Squad supplies and emergency recovery milestone
- [x] Transfer a med kit from player backpack to a nearby local AI teammate without duplicating inventory.
- [x] Let AI teammates store limited support med kits and use them when critically injured.
- [x] Add a timed player DOWNED state and med-kit self-revive channel with movement cancellation.
- [x] Expose supply sharing and self-revive in the HUD and cover the flows with headless smoke tests.
- [ ] Add revive animations, teammate inventory UI, downed crawling/bleed-out presentation, and revive audio/visual feedback.
- [ ] Rebuild all recovery and inventory actions as server-authoritative transactions before online ranked play.


## Current execution update (2026-12-10 — downed crawl, teammate rescue and cover)
- Downed players can crawl slowly under player input; normal jump/sprint movement is bypassed and the character visual pitches into a low posture.
- Local squad AI attempts a four-second rescue of a downed player when a companion is close and no enemy bot is within the immediate threat radius. Successful rescue restores 45 HP and adds local support credit.
- Squad companions use nearby authored combat-cover props as simple movement destinations while enemies are present; AGGRESSIVE command retains its advance behavior.
- Automated smoke coverage checks the new crawl/rescue entry points and player recovery state. This is still offline AI; no navigation mesh, tactical line-of-sight cover solver, prone animation, networking, or online ranked behavior is included.


## Offline squad survival and combat feedback milestone
- [x] Keep the offline match active when the player is eliminated but at least one squadmate remains active.
- [x] Declare a local team wipe only after the player is out and all squadmates are eliminated.
- [x] Differentiate SUPPORT positioning and FLANKER movement for enemy bots.
- [x] Add lightweight hit and revive visual feedback and headless regression checks.
- [ ] Replace procedural feedback with authored character animation clips and tune team survival against full matches.
- [ ] Implement server-authoritative team state, placement and rank transactions before online ranked play.


## Weapon handling and combat HUD milestone
- [x] Add desktop hold-to-aim and mobile AIM toggle with smooth FOV transition.
- [x] Tighten reticle and reduce recoil while aiming.
- [x] Add cumulative firing bloom with time-based recovery.
- [x] Tune enemy aim variance by EASY / NORMAL / HARD difficulty.
- [ ] Add authored weapon animation clips, hand IK, ADS sights per weapon and mobile-device tuning.
- [ ] Move damage, recoil validation and ranked combat outcomes to server authority before online release.


## Current execution update (2026-12-10 — modular weapon attachments)
- Added per-weapon optic, muzzle and underbarrel attachment slots with red-dot, compensator and angled-grip options.
- Attachments affect ADS FOV, recoil and spread; install/remove and invalid-part handling are covered by Phase 2 smoke assertions.
- These are local prototype stats and APIs, not online ranked inventory or multiplayer-synchronized equipment.
- Godot 4.3 CI validation is required before this batch is considered verified; real-device visual and touch QA remain outstanding.


## Current execution update (2026-12-10 — optic reticles and weapon switching)
- Added red-dot and 2x optic reticle modes when aiming; 2x optic narrows camera FOV to 42 degrees.
- Added a short procedural dip/tilt when switching weapons without changing the two-main-slot plus sidearm rule.
- Phase 2 smoke assertions cover optic selection, scoped reticle activation and switch feedback. Automated CI and real-device visual QA remain required.


## Current execution update (2026-12-10 — attachment loot and weapon balancing)
- Added an attachment bag, loot pickup type, pickup-to-bag flow and equip-from-bag flow with one-item consumption.
- Added red-dot, compensator and angled-grip loot pickups to the Bihta practice range. The loadout summary displays collected attachment inventory.
- Tuned prototype damage/recoil slightly across carbine, shotgun and pistol; final balance needs real playtesting.
- Phase 2 smoke tests cover attachment loot pickup, storage and equip consumption. Godot CI must pass before marking verified; online inventory persistence and multiplayer authority are not implemented.


## 2026-12-10 — loot rarity and attachment equip interface
- Supply crates can roll attachments with weighted rarity: rare red-dot/compensator, epic angled grip, legendary 2x scope. Four deterministic item rolls per cache are retained for reproducible tests.
- Attachment pickups display rarity labels and distinct rarity colors. The weapon loadout UI exposes equip buttons for every attachment and consumes bag inventory on equip.
- Tests verify rarity labels and fixed cache roll count. No online economy, persistence, or ranked server loot authority exists yet.


## Current execution update (2026-12-10 — ground weapons and slot swapping)
- Added V-9 Compact SMG and S-14 Marksman as additional weapon archetypes in the offline prototype.
- Physical weapon loot replaces a chosen main slot. The displaced weapon reappears as a ground pickup with its magazine/reserve ammo and rarity preserved; duplicates, invalid slots and pistol-as-main replacements are rejected.
- Exactly two main slots remain enforced, with the pistol retained as a separate sidearm.
- Common/Rare/Epic/Legendary weapon tiers apply small damage adjustments of 0% / 1% / 2.5% / 4%; no other stat is inflated by rarity.
- Added regression assertions for weapon pickup/swap/drop, ammo and slot preservation, invalid input rejection and rarity modifiers.
- This remains local/offline prototype logic; no server-side inventory, persistent loot, online ranked authority or device playtest is claimed.


## Current execution update (2026-12-10 — weapon-specific models and firing effects)
- Added distinct procedural weapon detail groups for all five weapon types: Carbine, Shotgun, SMG, DMR and pistol. Weapon switching now reveals the corresponding geometry set.
- Added short-lived casing ejection and cleanup, capped at seven visible casings; shotgun uses a larger red shell visual while other weapons use brass-colored casings.
- Muzzle flash now includes a brief local light pulse. Existing impact sparks remain active for hitscan contacts.
- Added smoke assertions for all weapon variants, muzzle light and casing-effect availability.
- These are lightweight original procedural meshes/effects, not external photorealistic assets or production animation. Device QA is still needed.


## Current execution update (2026-12-10 — third-person weapon grip and combat pose)
- Added a stable model-space weapon grip socket and parented the procedural weapon visual to it.
- Added blended upper-arm poses for aiming, firing and reload on the procedural fallback soldier.
- Reload presentation now stages magazine removal and reseating, with a bolt-pull visual near the end of the cycle; ammo transfer timing is unchanged.
- Smoke tests assert socket availability, weapon attachment, player combat-pose hooks and reload bolt availability.
- The imported GLB's bone names are not assumed. Its existing best-effort locomotion clips remain in place; hand-bone retargeting, authored reload/fire animations and full skeletal combat blending remain future work.
- Godot 4.3 automated validation is required for this batch. Android/Windows device grip alignment, animation appearance and performance QA remain outstanding.


## Current execution update (2026-12-10 — rig-aware weapon attachment)
- Added runtime Skeleton3D discovery and normalized right-hand bone-name matching for the imported soldier asset.
- When a matching right-hand bone exists, the weapon is attached through BoneAttachment3D; otherwise the tested model-space socket remains the fallback.
- Imported animation selection now prioritizes available reload / aim / firing clips before locomotion, without assuming those clips exist.
- Added smoke assertions and public accessors for selected socket mode, discovered hand bone and imported animation names.
- The GLB's actual bone and animation inventory is resolved by the running Godot import, not inferred from its filename. If clips are absent, procedural pose handling remains the fallback. Hand alignment and device performance QA are still outstanding.


## Tactical movement — prone stance batch (2026-12-10)
- [x] Add a keyboard Z toggle and dedicated mobile PRONE action.
- [x] Add a low prone collision capsule, reduced movement speed, lower camera and tighter FOV.
- [x] Prevent jump/sprint while prone and keep crouch/prone mutually exclusive.
- [x] Check headroom before transitioning to a taller capsule; discover optional prone/lying/crawling imported clips by name.
- [ ] Author and retarget proper prone locomotion, prone ADS/reload/fire clips and weapon-ground clearance.
- [ ] Validate the stance on Android and Windows, including slopes, ceilings, stairs, camera clipping and touch-button placement.


## Current execution update (2026-12-11 — prone combat presentation)
- Imported soldier animation lookup now prefers dedicated prone-idle clips while stationary and prone-crawl clips while moving, with safe generic prone/lying/crawling fallbacks when the asset lacks dedicated names.
- Weapon presentation now applies stance-aware offsets: a small crouch adjustment and a forward, slightly elevated prone offset intended to reduce ground intersection; prone movement bob is damped and the weapon pitch is adjusted subtly.
- Phase 2 smoke coverage checks the stance offset API and verifies prone, crouch and standing offset relationships.
- This is procedural presentation groundwork, not authored/retargeted animation or verified muzzle-ground clearance. Actual GLB clip availability, sight alignment, firing/reload animation and Android/Windows visual QA remain required.


## Current execution update (2026-12-11 — tactical camera controls)
- Added Q/E keyboard lean input with smoothed camera roll and lateral pivot movement; releasing lean returns toward neutral.
- Added V shoulder switching with right-shoulder default and mirrored camera pivot.
- Added Android touch actions for LEAN L, LEAN R and SHOULDER through the existing multi-touch button system.
- Added Phase 2 smoke assertions for shoulder toggling and lean input state.
- This is a camera presentation prototype only: player collision and server hitboxes do not lean, so it is not yet competitive cover-peeking. ADS reticle alignment, obstruction/cover tests, UI spacing and real Android/Windows QA remain required.
