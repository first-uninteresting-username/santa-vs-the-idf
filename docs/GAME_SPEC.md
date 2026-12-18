# Santa vs the IDF — Game Specification

| Field | Value |
| --- | --- |
| Document status | Draft v0.4 |
| Date | 2026-12-18 |
| Scope | Gameplay, content, UX, audio, technical baseline, delivery |
| Authority | Source of truth for intended game behavior |
| Companion documents | [`AGENTS.md`](../AGENTS.md), [`docs/ASSET_LICENSES.md`](ASSET_LICENSES.md) |

This specification uses **MUST**, **SHOULD**, and **MAY** in their conventional requirements sense. Numeric values are initial tuning targets unless marked as fixed constraints; they may be changed through data tuning and a spec update. Requirement identifiers (`REQ-*`) are stable references for implementation and tests.

## 1. Vision

### 1.1 High concept

**Santa vs the IDF** is a satirical, single-player, fast-paced retro first-person shooter in the spirit of DOOM (1993) and Ultrakill. Santa Claus fights through a fictional, militarized occupation of the North Pole using holiday-themed weapons, relentless movement, and a style meter that rewards aggression and variety.

The campaign is compact and replayable: short levels, readable arenas, aggressive enemies, and instant restarts that make mastery the primary progression.

### 1.2 Player fantasy

Be a one-man blizzard: dash through a kill zone, parry a rocket back into its sender, swap weapons mid-combo, and finish an arena with the style rank maxed out.

### 1.3 Tone and content boundaries

- The game is **fiction and satire directed at institutions and military power**, not at protected groups or real individuals.
- All characters, factions, locations, events, emblems, and equipment are fictionalized. The game MUST NOT claim to depict real operations, real units, or real people.
- Faction iconography MUST be clearly fictional. Real unit insignia, hate symbols, extremist propaganda, and doxxing are prohibited.
- Violence is stylized, over-the-top, and gory. `D-004` is accepted at **M-rated heavy gore** (ESRB M / PEGI 18 equivalents): dismemberment and graphic effects are permitted, but gore MUST remain fictionalized combat violence and MUST NOT target protected groups or real individuals.
- The soundtrack is the 8-track *Santa VS The IDF* playlist from [TheRavenVector on YouTube](https://www.youtube.com/@TheRavenVector/videos). All 8 public video descriptions state `Free to use under MIT License`; exact titles, evidence quotes, exclusions, and credit requirements are recorded in [`docs/ASSET_LICENSES.md`](ASSET_LICENSES.md). Only those 8 tracks are in scope; the separate QYLTYR series and the unlicensed upload `building bullshit` are excluded.
- The upload whose original title is `Santa VS the IDF official ost - Jewist Space Laser Bossfight` invokes an antisemitic conspiracy trope. Its original title is preserved only in the license record, manifest, and required credits. The in-game level and boss use the neutral name **The Orbital Lance**. See Section 12 and `D-011` (MIT notice policy resolved; audio review remains a pre-release gate).

### 1.4 Experience targets

| Attribute | Target |
| --- | --- |
| Game mode | Single-player campaign, offline |
| Platform | Web build delivered in a container image (`D-002`); must run on phone browsers at 30 fps on lowest quality and on ~15-year-old PC hardware (`D-009`) |
| Input | Keyboard + mouse primary; gamepad supported; touch controls required for phone targets (layout TBD) |
| Perspective | First person, 3D |
| Campaign length | 7 levels across 3 acts; roughly 45–70 minutes for a first Normal completion |
| Level length | 5–8 minutes for a first completion; shorter on replay |
| Session length | 5–15 minutes |
| Death-to-retry | Under 0.5 seconds from the death input to regained control |
| Rendering target | 30 fps minimum at lowest quality on phone and minimum-spec PC targets; 60 fps at 1080p on mid-range hardware as a headroom target; uncapped frame rate option where supported |

## 2. Goals and Non-Goals

### 2.1 Goals

1. Deliver a movement and combat loop that feels complete with one weapon and one enemy type.
2. Make aggression and weapon variety the most effective way to survive.
3. Make every arena readable in under two seconds at full chaos.
4. Build a complete vertical slice before expanding content volume.
5. Keep content data-driven so weapons, enemies, and style values can be tuned without rewriting systems.
6. Ship a finished campaign with no softlocks, no unwinnable arena states, and no required online connection.

### 2.2 Non-goals for v1.0

- Multiplayer, co-op, or online services.
- Open-world structure, extraction, crafting, inventories, or loot rarity.
- Realistic military simulation, cover-based shooting, or reload-heavy gunplay.
- Procedurally generated campaign levels.
- A live-service battle pass or paid gameplay advantages.
- Perfect parity with DOOM or Ultrakill mechanics; this game has its own rules and content.
- Full voice acting for all dialogue.
- Mod support at launch. Data-driven content SHOULD keep future modding feasible.

## 3. Design Pillars

1. **Move fast, stay close.** Momentum and positioning are the primary defensive tools.
2. **Style is survival.** Aggressive, varied play feeds the style meter and the resource loop.
3. **Readable chaos.** Every threat and opportunity has a clear visual and audio tell.
4. **Holiday contrast.** Warm Christmas iconography against cold steel, snow, and hostile machinery.
5. **Short, sharp, replayable.** Compact levels, fast restarts, and score chasing.

## 4. Core Loop

1. Enter an arena and read spawn points, exits, pickups, and enemy types.
2. Close distance using speed, jumps, and dash while choosing a weapon for each target.
3. Parry, dodge, or interrupt telegraphed attacks; use alternate fire and explosives to break formations.
4. Build and maintain the style meter through kills, parries, air kills, and weapon variety.
5. Collect drops and clear the arena; high style increases resource drops and score.
6. Find optional secrets, view results, and replay for a higher rank and faster time.

## 5. Player and Movement

### 5.1 Player state

| Property | Initial target | Notes |
| --- | --- | --- |
| Health cap | 100 | No regeneration and no overheal at launch. Health pickups restore 10 or 25. |
| Armor | 0–100 | Absorbs 60% of each hit, capped by remaining armor, until depleted. |
| Dash charges | 2 | One air dash per airtime. |
| Ammo | Per weapon | No reloads; see Section 6. |
| Lives | Unlimited | Death restarts the current arena encounter. |

### 5.2 Movement requirements

- `REQ-MOVE-001`: The player MUST move at 8.0 m/s by default with no walk toggle on keyboard. Controller movement MAY use analog speed for small adjustments.
- `REQ-MOVE-002`: Ground acceleration MUST be 70 m/s²; air acceleration MUST be 22 m/s², allowing meaningful air control without turning the player into a helicopter.
- `REQ-MOVE-003`: Jump velocity MUST be 7.5 m/s, gravity 22 m/s², and terminal fall speed 35 m/s.
- `REQ-MOVE-004`: Coyote time MUST be 0.10 seconds and jump input buffering MUST be 0.10 seconds.
- `REQ-MOVE-005`: Dash MUST move the player at 20 m/s for 0.15 seconds, have 2 charges, recharge one charge every 1.0 seconds, and grant 0.10 seconds of damage immunity at dash start.
- `REQ-MOVE-006`: A successful parry MUST refund one dash charge. Dash recharge MUST be 15% faster while the style rank is Sleigh or higher.
- `REQ-MOVE-007`: The player MUST NOT take fall damage. Rocket jumping MUST be possible and preserve horizontal momentum.
- `REQ-MOVE-008`: Camera FOV MUST be configurable from 70° to 120° horizontal; default is 100°. Head bob, dash camera kick, and landing dip MUST each be independently adjustable, including an off setting.
- `REQ-MOVE-009`: Movement MUST feel responsive at 30, 60, and 144 rendered frames per second. Simulation behavior MUST NOT depend on render frame rate.
- `REQ-MOVE-010`: Crouch, slide, wall-run, and grapple are out of scope for v1.0.

### 5.3 Yule Parry

- `REQ-PARRY-001`: The melee/parry input activates a 0.18-second parry window with a 0.55-second cooldown. A normal melee swing outside the window deals 30 damage and has no defensive effect.
- `REQ-PARRY-002`: A projectile parried during the active window MUST be reflected toward the player's aim direction, negate its damage to the player, and be able to damage enemies.
- `REQ-PARRY-003`: A melee or contact attack parried during the active window MUST be negated, stagger the attacker, and push it back.
- `REQ-PARRY-004`: A successful parry MUST restore 10 health up to the 100 health cap, refund one dash charge, and award style points as defined in Section 7.
- `REQ-PARRY-005`: Parry timing MUST NOT change with difficulty. Enemy attack telegraphs MUST remain at least 0.35 seconds on all difficulties.
- `REQ-PARRY-006`: The parry MUST have distinct start, active, success, and failure feedback in animation, audio, and HUD.

Implementation clarification (v0.4): a parry input while the parry is on cooldown and its active window is closed performs the 30-damage normal melee swing with no defensive parry window, limited by a separate 0.5-second melee-swing cooldown; a successful parry consumes the active window and refunds one dash charge while healing 10 health.

### 5.4 Damage, death, and recovery

- `REQ-HEALTH-001`: Incoming damage MUST be applied to armor first. Armor absorbs `min(0.6 × incoming damage, current armor)` and the remainder reduces health. When armor is depleted, all further damage reduces health.
- `REQ-HEALTH-002`: Health and armor pickups MUST have a clear pickup radius, visual distinction, and audio cue.
- `REQ-HEALTH-003`: At zero health the player dies. The death screen MUST allow instant arena restart with one input and MUST NOT require a loading screen.
- `REQ-HEALTH-004`: Each arena encounter is a checkpoint. At arena entry the director MUST snapshot the player's armor. On restart, the player respawns at the arena entry with 100 health, the snapshotted armor, and the minimum ammo reserves specified in Section 6.
- `REQ-HEALTH-005`: Arena clears MUST restore a small amount of health or armor through guaranteed drops so that a completed encounter never leaves the player unable to continue. Exact values are data-driven.

## 6. Weapons

### 6.1 Shared weapon rules

- `REQ-WEAPON-001`: Weapons MUST NOT use magazines or reloads. Ammo is consumed from a reserve pool and replenished by pickups, arena refills, and enemy drops.
- `REQ-WEAPON-002`: Weapon switching MUST complete within 0.10 seconds and MUST support direct slot keys (`1`–`4`), mouse wheel, and gamepad cycling.
- `REQ-WEAPON-003`: Primary fire, alternate fire, and parry inputs MUST be independently rebindable. Inputs pressed within 0.12 seconds of an action becoming available SHOULD be buffered.
- `REQ-WEAPON-004`: Every weapon MUST have distinct firing audio, muzzle/impact feedback, crosshair behavior, and a clear role against at least two enemy archetypes.
- `REQ-WEAPON-005`: Enemy attacks MUST NOT damage other enemies at launch, keeping encounter balance predictable. Player explosives MAY damage the player.
- `REQ-WEAPON-006`: If all ammunition is exhausted, the Candy-Cane Carbine MUST regenerate one round per second up to 10 rounds, so the player can never be permanently softlocked.
- `REQ-WEAPON-007`: Entering an arena encounter MUST top up each owned weapon to its minimum reserve if it is below that value: Carbine 60, Coalburst 8, Reindeer Launcher 3, Sleigh-Bell Rail 1.
- `REQ-WEAPON-008`: Aim-down-sights is out of scope. All weapons fire from the hip using crosshair, visible projectile/beam, and charge feedback for precision.

### 6.2 Launch roster

| ID | Weapon | Role | Primary fire | Alternate fire | Max reserve |
| --- | --- | --- | --- | --- | --- |
| `WPN-CARBINE` | Candy-Cane Carbine | Starter automatic; reliable mid-range damage | Hitscan automatic, 9 shots/s, 12 damage per shot, 1.5° spread | Peppermint Spread: 5 pellets × 8 damage, 0.55 s cooldown, costs 2 ammo | 240 |
| `WPN-SHOTGUN` | Coalburst | Close-range burst and shield breaker | 10 pellets × 8 damage, 0.8 s pump, 2.5° spread, 0.5× damage beyond 20 m | Dense Slug: one 55-damage slug, 0.8 s cooldown, costs 2 shells, strong knockback, breaks shields | 32 |
| `WPN-LAUNCHER` | Reindeer Launcher | Crowd clear, vertical movement, splash damage | Rocket: 80 direct + 50 splash in a 3 m radius, 1.05 s fire interval, 35% self-damage | Cluster Cracker: splits on impact into 3 mini-bombs, 25 splash each in a 2 m radius, 1.5 s cooldown, costs 1 rocket | 16 |
| `WPN-RAIL` | Sleigh-Bell Rail | Precision burst and priority-target removal | Hold 0.45 s to charge; release for 150-damage piercing hitscan through up to 3 enemies, 1.0 s cooldown | Quick Shot: instant 60-damage hitscan, 0.35 s cooldown | 12 |

Weapon tuning notes:

- Splash damage MUST fall off linearly from full damage at the inner radius to 10% at the outer radius. Direct hits apply direct and splash damage according to a documented, testable formula.
  - Implementation (v0.4): splash is full for distance ≤ inner radius, linearly interpolates from 100% to 10% between inner and outer radius, equals 10% at exactly the outer radius, and is 0 beyond it. A direct-hit rocket applies direct damage plus full splash damage to the directly hit enemy.
- The Reindeer Launcher MUST apply enough self-knockback to enable rocket jumping without requiring a specific jump technique.
- The Sleigh-Bell Rail charge MUST be visible in both the weapon and crosshair. Charge progress MUST NOT be lost when switching weapons; it cancels instead.
- Weapon acquisition order across the campaign: Carbine (start), Coalburst (Act 1), Reindeer Launcher (Act 1 late), Sleigh-Bell Rail (Act 2).

## 7. Style Meter

### 7.1 Purpose

The style meter ("The List") is the scoring and resource engine. It rewards varied, risky, and mobile play. It MUST NEVER gate level exits, doors, or mandatory progression.

### 7.2 Ranks and multipliers

| Rank | Points | Score multiplier | Resource effect |
| --- | --- | --- | --- |
| Coal | 0–99 | ×1.00 | None |
| Tinsel | 100–299 | ×1.25 | None |
| Holly | 300–599 | ×1.50 | None |
| Sleigh | 600–999 | ×1.75 | +15% dash recharge rate |
| Aurora | 1,000–1,499 | ×2.00 | Enemy ammo drop chance +10 percentage points |
| Legend | 1,500+ | ×2.50 | Enemy health drop chance +10 percentage points |

### 7.3 Style events

| Event | Style points |
| --- | --- |
| Enemy kill | 20 × weapon factor: Carbine 1.0, Coalburst 1.25, Reindeer Launcher 1.5, Sleigh-Bell Rail 1.75 |
| Parry | 100 |
| Reflected projectile kill | Kill award + 50 bonus |
| Airborne kill | Kill award × 1.25 |
| Weapon variety | The first kill with a different weapon than the previous kill gains × 1.2 on its base award |
| Repeated weapon penalty | Each consecutive kill with the same weapon after the second reduces the base kill award by 25%, to a floor of 50% |
| Multi-kill | Each kill after the first within 1.5 s adds 15 × the current rank multiplier |
| Damage taken | Remove 20% of current style points; decay pauses for 1.0 s |

- `REQ-STYLE-001`: Style decay MUST start after 2.5 seconds without a style event and remove 15 points per second, stopping at 0.
- `REQ-STYLE-002`: Style scoring and decay MUST be deterministic and driven by the fixed simulation tick.
- `REQ-STYLE-003`: A style event MUST display a clear HUD popup with the event name and points awarded. Popups MUST be optional.
- `REQ-STYLE-004`: Taking damage MUST NOT reset the whole meter. It removes 20% of current points as stated above.
- `REQ-STYLE-005`: The HUD MUST show current rank, current points, multiplier, and a progress bar to the next rank.
- `REQ-STYLE-006`: The end-of-level results MUST show peak rank, final score, time, kills, parries, secrets found, and style grade. Grade thresholds are data-driven and tuned after the vertical slice.

## 8. Combat Feedback and Resource Loop

- `REQ-COMBAT-001`: Every enemy attack MUST have a readable telegraph of at least 0.35 seconds, with a distinct audio cue and visual pose or effect before damage is applied.
- `REQ-COMBAT-002`: Off-screen attacks MUST NOT deal direct damage unless they are area-of-effect attacks with a visible ground indicator and a directional damage indicator.
- `REQ-COMBAT-003`: Hit confirmation MUST include a hit marker (toggleable), enemy hit flash, impact effect, and an audio response appropriate to the surface or enemy armor.
- `REQ-COMBAT-004`: The player's crosshair MUST change for valid targets and charge states without relying on color alone.
- `REQ-COMBAT-005`: Screen shake, hit stop, motion blur, chromatic aberration, and damage vignette MUST each be configurable and MUST have an accessible reduced/off preset.
- `REQ-COMBAT-006`: Enemy drops MUST be data-driven by enemy type and style rank. Baseline targets: 25% ammo drop chance, 15% health drop chance, 5% armor drop chance. Pity rule: after 6 consecutive kills with no health or ammo drop, the next kill MUST drop ammo, or health instead if the player is at or below 30 health.
- `REQ-COMBAT-007`: Explosions MUST apply self-knockback and self-damage to the player using the same area-of-effect calculation as enemies, with rocket-jump-friendly falloff and the 35% self-damage scalar.
- `REQ-COMBAT-008`: Projectiles and short-lived effects MUST be pooled or otherwise bounded. Active projectile count SHOULD remain under 64 in normal gameplay.

## 9. Enemies and Bosses

### 9.1 Enemy design rules

- `REQ-ENEMY-001`: Each enemy MUST have one unmistakable silhouette, one primary role, and one clear counterplay option.
- `REQ-ENEMY-002`: Enemy AI MUST run a documented state machine: `Spawn → Engage → Telegraph → Attack → Recover → Stagger → Dead`. Recovery windows MUST give the player a meaningful counterattack opportunity.
- `REQ-ENEMY-003`: Telegraphs, hit reactions, death effects, and off-screen attack warnings MUST be readable without relying on color alone.
- `REQ-ENEMY-004`: Enemies MUST NOT spawn within 3 meters of the player or directly inside the camera view. Late reinforcements MUST enter through a telegraphed breach or spawn effect.
- `REQ-ENEMY-005`: The encounter director MUST enforce an attack budget so the player is not hit by every enemy at once. Baseline on Normal: at most 2 ranged attack commitments and 2 melee attack commitments active simultaneously. The budget scales per Section 11.
- `REQ-ENEMY-006`: Generic headshots MUST NOT multiply damage. Only enemies and bosses with clearly marked, designed weak points receive weak-point damage bonuses.
- `REQ-ENEMY-007`: Regular damage MUST NOT permanently stunlock an enemy. Staggers have a per-enemy cooldown, except parry-triggered stagger, which MUST always apply.
- `REQ-ENEMY-008`: Targets SHOULD remain at or below 12 active enemies on Normal and MUST NOT exceed 16 active enemies on any difficulty.

### 9.2 Launch roster

| ID | Enemy | Role | Core behavior | Counterplay | Base health |
| --- | --- | --- | --- | --- | --- |
| `EN-TROOPER` | Nutcracker Trooper | Baseline ranged pressure | Strafes at mid-range and fires a telegraphed 3-round burst for 8 damage per hit | Carbine tracking, parry, rush with Coalburst | 80 |
| `EN-SHIELD` | Riot Shield | Space denial and close-range pressure | Advances behind a frontal shield and shield-bashes for 15 damage; a melee swing outside that range deals 20 damage | Dense Slug or explosives to break the shield, parry the bash, flank | 140 + 90 shield |
| `EN-DRONE` | Snowdrone | Flying harassment | Circles at 4–8 m altitude and fires a slow 10-damage orb every 1.8 s | Parry the orb, Rail, airborne dash, Carbine | 45 |
| `EN-MORTAR` | Mortar Elf | Area denial | Stays at long range and lobs a 30-damage shell into a marked 2.5 m ring after a 1.0 s warning | Leave the ring, close distance, Rail, Reindeer Launcher | 90 |
| `EN-HOUND` | Frost Hound | Fast flanker | Pounces from the side for 18 damage and circles after recovery | Dash through the pounce, parry, Coalburst at close range | 60 |
| `EN-OFFICER` | Signal Officer | Force multiplier and priority target | Projects an 8 m aura that reduces damage taken by allies inside it by 25%; carries no direct weapon | Eliminate first with Rail or focused fire; aura link must be visible | 110 |

Riot Shield specifics: the frontal shield absorbs 80% of non-explosive damage and has its own 90-point health. Dense Slug deals double damage to the shield; explosions deal 1.5× damage to it. Once broken, it does not regenerate during the encounter.

Signal Officer specifics: the aura MUST be shown with a ground ring and a visible beam or link to affected allies. Killing the officer immediately ends the aura. Enemies entering an aura do not heal damage already taken.

### 9.3 Bosses

| ID | Boss | Act | Fight shape | Initial target |
| --- | --- | --- | --- | --- |
| `BOSS-NEGA-SANTA` | NEGA-Santa (ATNAS) | Act 1 | Mirror-image anti-Santa built from stolen workshop technology; two phases. Parryable arm shots, jumpable shockwave, adds in phase two, weak point revealed after a parry or heavy stagger. | 1,400 health; 90–150 s first clear on Normal |
| `BOSS-IRON-DOME` | The Iron Dome | Act 2 | Fictionalized dome defense engine, not a depiction of any real system; three phases. Rotating shield sectors, marked artillery rings, exposed heat vents, and summoned Riot Shield support. | 2,200 health; 120–180 s first clear on Normal |
| `BOSS-ORBITAL-LANCE` | The Orbital Lance | Act 3 | Space-based laser platform controlled from an orbital array; three phases. Marked beam sweeps, floating turrets, breakable armor plates that expose the core, and a final reflectable projectile sequence. Uses the cleared track identified in Section 12.3; in-game naming stays neutral. | 3,000 health; 150–210 s first clear on Normal |

- `REQ-BOSS-001`: Each boss MUST have a dedicated health bar and distinct phase transitions with invulnerable transition time no longer than 3 seconds.
- `REQ-BOSS-002`: Bosses MUST NOT rely on bullet-sponge health alone. Each phase MUST introduce or combine at least one attack pattern and one counterplay opportunity.
- `REQ-BOSS-003`: Boss weak points MUST be visually and audibly distinct, and damage numbers or hit feedback MUST confirm a weak-point hit without relying on color alone.
- `REQ-BOSS-004`: Boss attacks MUST respect the same telegraph minimums as regular enemies unless an attack is part of a continuous, clearly visible beam or hazard.
- `REQ-BOSS-005`: Boss names, portraits, and dialogue are fictional archetypes, not depictions of real people.

Implementation clarification (v0.4): boss phase transitions clamp health at the next phase threshold, release any attack commitment, and apply invulnerability for `transition_time` (≤ 3 seconds) while queuing adds/turrets. Orbital Lance armor plates absorb damage before health and must all be broken to expose the weak-point core; Iron Dome's vent is exposed during its recovery window after an attack.

## 10. Campaign and Level Design

### 10.1 Structure

The campaign has 7 levels across 3 acts. Each act ends with a boss level, and every level maps one-to-one to one of the 8 in-scope soundtrack tracks; the eighth track covers the menu and results.

The working story frame ties the level titles together:

- **Act 1 — Silent Night.** The IDF occupies the North Pole and activates its defense grid. Santa breaks out of his workshop (`CLAUS`), disrupts a third-party arms depot (`Third Party`), and destroys NEGA-Santa (`NEGA-Santa (ATNAS)`), a mirror-image weapon built from stolen workshop technology.
- **Act 2 — Frozen Front.** A Syndicate defector opens the glacier route (`The Great Ally`). Santa breaks through the defense grid and destroys its control core (`THE IRON DOME`).
- **Act 3 — Naughty by Nature.** Santa storms the final stronghold (`IDF Theme`) and ascends to the orbital array to destroy the superweapon (`The Orbital Lance`).

| Level | Act | Working title | Focus | Level music | Unlocks / introduces |
| --- | --- | --- | --- | --- | --- |
| `LVL-1-1` | Silent Night | CLAUS | Santa's workshop breach; movement tutorial and perimeter arenas | `CLAUS` | Carbine; Nutcracker Trooper; Frost Hound |
| `LVL-1-2` | Silent Night | Third Party | Syndicate arms depot caught between the IDF and Santa | `Third Party` | Coalburst; Snowdrone; Riot Shield |
| `LVL-1-3` | Silent Night | NEGA-Santa (ATNAS) | Workshop hangar approach and boss arena | `NEGA-Santa (ATNAS)` | Reindeer Launcher; boss NEGA-Santa (ATNAS) |
| `LVL-2-1` | Frozen Front | The Great Ally | Glacier route opened by a Syndicate defector; vertical traversal | `The Great Ally` | Sleigh-Bell Rail; Mortar Elf |
| `LVL-2-2` | Frozen Front | THE IRON DOME | Dome defense grid, shield relays, and boss arena | `THE IRON DOME` | Signal Officer; boss The Iron Dome |
| `LVL-3-1` | Naughty by Nature | IDF Theme | Final IDF stronghold; mixed elite encounters | `IDF Theme` | Full enemy roster combinations |
| `LVL-3-2` | Naughty by Nature | The Orbital Lance | Orbital array ascent and final boss arena | `Space Laser Bossfight` (in-game label; original title in Section 12.3) | Boss The Orbital Lance |

Working titles may change without affecting requirement IDs. Level music assignments are the one-to-one mapping defined in Section 12.3.

### 10.2 Level requirements

- `REQ-LEVEL-001`: Each level MUST take 5–8 minutes on a first Normal completion and contain 3–5 combat encounters plus any boss encounter.
- `REQ-LEVEL-002`: Each non-boss arena MUST offer at least two traversal lanes and one vertical movement option (height change, ledge, jump pad, or rocket-jump route). No arena may rely on a single narrow choke point for survival.
- `REQ-LEVEL-003`: Each normal arena MUST lock and unlock exits clearly through the encounter director. The exit MUST be visually and audibly indicated when combat ends.
- `REQ-LEVEL-004`: Each level MUST contain 2–3 optional secrets. Secrets MUST NOT contain required weapons, keys, or progression items. At least one secret SHOULD reward mastery of movement or parry.
- `REQ-LEVEL-005`: Levels MUST NOT contain unavoidable damage, blind drops, or one-way transitions that can strand the player without an exit or restart option.
- `REQ-LEVEL-006`: Every arena MUST pass an automated softlock validation: reachable bounds, valid spawn points, valid exit, reachable pickups, and no player-trap volumes.
- `REQ-LEVEL-007`: Level geometry and hazards MUST be built from reusable, data-defined encounter pieces where practical, so arenas can be tuned independently.
- `REQ-LEVEL-008`: A brief in-world or HUD objective cue SHOULD orient the player at level start and after major arena clears. No long unskippable cutscenes are permitted.

### 10.3 Vertical slice

The vertical slice is `LVL-1-3` ("NEGA-Santa (ATNAS)") at production quality:

- playable from main menu through results screen and return to menu;
- all three launch-slice weapons: Carbine, Coalburst, Reindeer Launcher;
- three enemy types: Nutcracker Trooper, Riot Shield, Snowdrone;
- the NEGA-Santa (ATNAS) boss with two phases;
- complete style meter, parry, health/armor, drops, death/restart, and secrets;
- no unlabelled placeholders: every included asset is production-ready, or a temporary asset is explicitly documented as temporary and scheduled for replacement before M4;
- the licensed track `NEGA-Santa (ATNAS)`, looping correctly and fully credited;
- the main-menu track `Main Menu`, looping correctly and fully credited;
- meets Section 15.4 performance budgets, including 30 fps at lowest quality on the minimum phone/PC target.

## 11. Difficulty, Modes, Progression, and Save Data

### 11.1 Difficulty

Difficulty changes enemy pressure only. It MUST NOT change parry timing, enemy telegraph minimums, or style thresholds.

| Difficulty | Incoming damage | Enemy fire rate | Enemy health | Attack budget vs. Normal | Drop chance |
| --- | --- | --- | --- | --- | --- |
| Easy ("Milk & Cookies") | ×0.6 | ×0.8 | ×0.85 | −1 ranged, −1 melee (minimum 1 each) | +25% |
| Normal ("Coal") | ×1.0 | ×1.0 | ×1.0 | Baseline: 2 ranged, 2 melee | Baseline |
| Hard ("Krampus") | ×1.5 | ×1.2 | ×1.15 | +1 melee | Baseline |
| Nightmare ("Total War") | ×2.0 | ×1.35 | ×1.3 | +1 ranged, +1 melee | Baseline |

- `REQ-DIFF-001`: Difficulty MUST be selectable at campaign start and before any level replay. Mid-level difficulty changes are not allowed; the selected difficulty MUST be stored with results.
- `REQ-DIFF-002`: All difficulties MUST remain completable without taking damage in principle; no difficulty may introduce unavoidable hits.
- `REQ-DIFF-003`: Difficulty labels are flavor text; numeric modifiers are the authoritative definition of each mode.

Implementation clarification (v0.4): the enemy health multiplier scales both enemy health and Riot Shield health; the fire-rate multiplier scales attack cooldowns and burst cadence but never shortens telegraph times.

### 11.2 Modes

- **Campaign**: sequential play through unlocked levels.
- **Level Select**: replay any completed level with selected difficulty; shows best time, grade, and secrets.
- **Results**: time, score, peak rank, kills, parries, secrets, deaths, and letter grade. Grade thresholds and formulas must be data-driven.
- **Workshop Rush**: endless arena mode; in v1.0 scope (`D-008`).
- **Boss Rush**: boss-rush mode; in v1.0 scope (`D-008`).

### 11.3 Progression

- `REQ-PROG-001`: Progression MUST be skill- and unlock-based, not stat-based. Weapons unlock during the campaign in the order defined in Section 10. No permanent health, damage, or speed upgrades are allowed.
- `REQ-PROG-002`: Each completed level unlocks the next level and records its best result per difficulty.
- `REQ-PROG-003`: Optional cosmetic HUD themes and non-scoring cheats MAY be unlocked by grades or secrets. Cheats that alter combat MUST mark the run as modified and disable best-score submission.

### 11.4 Save data

- `REQ-SAVE-001`: Campaign profile and settings MUST be stored locally in separate versioned files. No online account is required.
- `REQ-SAVE-002`: Saves MUST include a schema version, survive forward migration for at least the previous released version, and write atomically with one rolling backup.
- `REQ-SAVE-003`: A corrupt save MUST fall back to the backup or a clean profile with a clear message; the game MUST NOT fail to launch because of save data.
- `REQ-SAVE-004`: Settings MUST apply immediately or via an explicit Apply action and persist across restarts.
- `REQ-SAVE-005`: Mid-level progress is not persisted across application exit at launch. Restarting the game resumes at the last unlocked level-select checkpoint.

## 12. Audio

### 12.1 Direction

The soundtrack is the 8-track *Santa VS The IDF* OST series by Raven Vector on [TheRavenVector](https://www.youtube.com/@TheRavenVector/videos). The track titles anchor the campaign names and boss roster: `Main Menu`, `CLAUS`, `Third Party`, `NEGA-Santa (ATNAS)`, `The Great Ally`, `THE IRON DOME`, `IDF Theme`, and the Space Laser bossfight track. Only this series is in scope; the separate QYLTYR series and all other uploads are excluded.

Each of the 8 public video descriptions states `Free to use under MIT License`. Exact titles, evidence quotes, lengths, and credit requirements are recorded in [`docs/ASSET_LICENSES.md`](ASSET_LICENSES.md). Actual mood, tempo, loop behavior, and edit needs MUST be checked against the audio itself before M3; titles alone are not a genre description.

### 12.2 Licensing requirements

- `REQ-AUDIO-001`: Only the 8 tracks listed in `docs/ASSET_LICENSES.md` are cleared for use. The QYLTYR series, the upload `building bullshit`, and any future upload MUST NOT be added unless its license evidence is checked, recorded in that file, and reflected in this spec.
- `REQ-AUDIO-002`: Every shipped track MUST have a manifest entry containing the exact original title, in-game label if different, video ID, source URL, artist credit (`Raven Vector / TheRavenVector`), SPDX identifier `MIT`, license evidence quote and review date, allowed uses, attribution text, audio master source and checksum, loop start/end, gain, and any edits or stems.
- `REQ-AUDIO-003`: The MIT grant covers use, copying, looping/cutting/editing, distribution, and monetization under its terms. Credit **Raven Vector / TheRavenVector** and the song title wherever the music is used. No stems have been supplied; edits or layers may be authored from the audio master and MUST be recorded in the manifest.
- `REQ-AUDIO-004`: Credits and the launch page MUST name Raven Vector (`TheRavenVector`), link the channel, list all 8 exact original titles, and state that the music is used under the MIT License. The exact original title of the track identified in Section 12.3 MUST appear in the license record and credits for attribution, but MUST NOT be used as an in-game level, boss, faction, filename, asset ID, dialogue, or marketing label. In-game naming is **The Orbital Lance** with the asset ID prefix `orbital_lance`.
- `REQ-AUDIO-005`: The video descriptions do not contain the full MIT license text or a separate copyright line. Release builds MUST include the standard MIT notice using the copyright line `Raven Vector / TheRavenVector`, and MUST verify that the sensitive-title track's audio contains no hateful lyrics, samples, or spoken content (`D-011`).

### 12.3 Music plan

All 8 in-scope tracks are used once each: one menu/results track plus one track for each of the 7 levels (three of which are also boss levels).

| Use | In-game label | Exact original upload title | Video ID |
| --- | --- | --- | --- |
| Main menu and results | Main Menu | Santa VS the IDF official ost - Main Menu | `CInALp4d-YI` |
| Level 1-1 | CLAUS | Santa VS the IDF official^2st - CLAUS | `sPIpFopR400` |
| Level 1-2 | Third Party | Santa VS the... IDF? ost - Third Party | `RKMGnTKMoGo` |
| Level 1-3 and boss NEGA-Santa | NEGA-Santa (ATNAS) | Santa VS the IDF official ost - NEGA-Santa (ATNAS) | `hua533TQ0YI` |
| Level 2-1 | The Great Ally | Santa VS the... IDF?.. ost - The Great Ally | `36U_5GN0jeA` |
| Level 2-2 and boss The Iron Dome | THE IRON DOME | Santa VS the IDF official ost - THE IRON DOME | `r5q332Mxf-M` |
| Level 3-1 | IDF Theme | Santa VS the IDF official ost - IDF Theme | `uNPBX36npyI` |
| Level 3-2 and boss The Orbital Lance | Space Laser Bossfight (original title in the license record and credits only) | Santa VS the IDF official ost - Jewist Space Laser Bossfight | `pO6ysVryL7I` |

- `REQ-AUDIO-006`: Music playback MUST loop seamlessly with an authored loop or short crossfade and MUST be preloaded before the level becomes interactive. Public tracks are only 1:49–2:06 long, so loop points are mandatory rather than optional.
- `REQ-AUDIO-007`: Use the best available public source covered by the MIT grant (lossless if offered; otherwise the highest-quality stream) as the audio master (`D-012`). Author loop points from that source, record the source format, bitrate, and checksum in the manifest, and loudness-match all 8 tracks on the Music bus to within ±1 LU.
- `REQ-AUDIO-008`: Adaptive layering based on style rank or combat intensity is OPTIONAL. No stems were supplied; if layers are created from the master, they MUST be recorded in the manifest, and the game MUST remain fully playable with a single unmodified loop per track.
- `REQ-AUDIO-009`: Music MUST NOT mask critical enemy telegraph audio. Use bus ducking, priority mixing, or lower music level during telegraph-critical moments.

### 12.4 Sound effects and voice

- `REQ-AUDIO-010`: Required buses: Master, Music, SFX, UI, and Voice. Each must have an independent volume slider and mute.
- `REQ-AUDIO-011`: Positional SFX MUST use 3D attenuation with distance and occlusion cues. Enemy telegraphs MUST have priority over ambient and impact sounds.
- `REQ-AUDIO-012`: Critical gameplay audio cues (low health, parry window, boss phase transition, arena clear) MUST have visual equivalents or captions.
- `REQ-AUDIO-013`: Full voice acting is not required. Enemy vocalizations and boss lines MUST be fictional and must not imitate real people.
- `REQ-AUDIO-014`: Sound effects and voice assets follow the same provenance and licensing rules as music.

## 13. Art and Presentation

### 13.1 Direction

Stylized low-poly 3D with crisp silhouettes, strong value contrast, and readable materials. The look is holiday folklore colliding with industrial military hardware: warm reds, pine greens, gold, and snow white set against gunmetal, cold blue, and ice.

- `REQ-ART-001`: Player, enemies, projectiles, pickups, and interactables MUST be distinguishable by silhouette and value, not color alone.
- `REQ-ART-002`: Christmas theming MUST be visible in the player silhouette, weapon shapes, level dressing, and effects without obscuring combat readability.
- `REQ-ART-003`: Faction insignia and equipment MUST be original fictional designs. Real military logos, unit patches, or identifiable real-world operations are prohibited.
- `REQ-ART-004`: Enemy attack tells MUST use shape and motion in addition to color. Projectiles must remain visible against both snow and dark industrial backgrounds.
- `REQ-ART-005`: Particle, decal, and transparency effects MUST respect the performance budget and avoid full-screen overdraw.
- `REQ-ART-006`: All placeholder assets MUST be clearly labeled and tracked. No placeholder may ship in a release candidate unless explicitly accepted in writing.
- `REQ-ART-007`: Santa's design should read as an active combatant, not a static mascot: heavy winter coat, practical boots and gloves, a readable hat silhouette, and weapon poses built for fast FPS animation.

### 13.2 Animation and feedback

- First-person weapons need idle, draw, fire, alt-fire, charge, parry, and switch states with responsive timing that matches simulation values.
- Enemy poses must clearly separate wind-up, attack, recovery, stagger, and death states.
- Hit feedback: enemy flash, impact decal/particle, hit marker, audio layer, and optional small hitstop. All camera or timing effects must be configurable.
- Death and restart transitions must be fast enough to preserve flow; no long death animation may block retry.

## 14. UX, UI, and Accessibility

### 14.1 HUD

- Health, armor, current weapon(s), ammo reserves, parry cooldown indicator, dash charges, style rank, style points, multiplier, and progress to next rank.
- Boss health bar with name and phase indicator.
- Directional damage indicators, optional hit markers, optional style-event popups, and pickup feedback.
- HUD scale 80–150%, opacity control, and a minimal/dynamic mode that fades non-critical elements.
- No more than the information needed for combat decisions should be permanently visible.

### 14.2 Menus and flow

- Boot → Main Menu → Campaign / Level Select / Options / Credits / Quit.
- Pause menu → Resume, Restart Encounter, Options, Quit to Menu.
- Level intro → play → results → next level or menu.
- Death overlay → instant retry prompt; one input restarts the encounter.

### 14.3 Settings

- Input: full keyboard and mouse rebinding, controller rebinding where supported, mouse sensitivity, invert Y, touch control layout and sensitivity for phone targets, aim assist strength (default: mild crosshair friction plus configurable magnetism; adjustable and disableable, `D-005`), toggle/hold options for parry and any hold actions.
- Video: resolution, display mode, VSync, frame-rate cap, render scale, FOV, motion blur, chromatic aberration, film grain, head bob, dash kick, screen shake, hit stop.
- Audio: bus volumes, mono audio option, subtitles/captions.
- Difficulty and gameplay: difficulty selection from menu/level select, style popups, hit markers, crosshair customization, damage numbers.
- Language: English only at launch (`D-006`), with all UI strings externalized through localization keys.

### 14.4 Accessibility requirements

- `REQ-ACC-001`: Color MUST NOT be the only carrier of gameplay-critical information.
- `REQ-ACC-002`: Screen shake, flashes, motion blur, chromatic aberration, head bob, and intense full-screen effects MUST each be reducible or disableable. A reduced-effects preset MUST be available.
- `REQ-ACC-003`: Subtitles/captions MUST cover spoken lines and important non-speech gameplay cues.
- `REQ-ACC-004`: Critical controls MUST be rebindable. Toggle and hold variants MUST exist for sustained inputs.
- `REQ-ACC-005`: Text and HUD scaling MUST remain legible at 1080p and at the minimum supported resolution (720p).
- `REQ-ACC-006`: Menus MUST be fully usable with keyboard, mouse, and gamepad. Menu screen-reader support is not required for v1.0.
- `REQ-ACC-007`: The game MUST NOT include flashing patterns that exceed common photosensitivity guidance; any rapid flash must be optional or replaced with a lower-contrast effect.

## 15. Technical Specification

### 15.1 Stack (resolved by `D-001`, `D-002`, `D-009`)

| Area | Decision | Rationale |
| --- | --- | --- |
| Engine | Godot 4.7.2 stable | Pinned by `D-001`; open source, small runtime, strong Linux tooling, fast scene iteration, and Web export support |
| Language | Typed GDScript for gameplay and tools | Fast iteration; one language unless profiling justifies native extensions |
| Native hot paths | GDExtension/C++ or engine shaders only when profiling proves a need and the Web export target supports it | Avoid a second language by default |
| Rendering | Compatibility (GL Compatibility) renderer for Web export | Web builds use WebGL2/OpenGL ES 3-class rendering; budget for phone and low-end PC targets (`D-009`) |
| Platforms | Web build (HTML5/WASM) served from a container image built with a `Containerfile`; phone browsers and ~15-year-old x86_64 PCs (`D-002`, `D-009`) | Matches the chosen web-in-container delivery and minimum hardware target |
| Packaging | Container image built from `Containerfile` | Single reproducible launch artifact; no native Windows/Linux or Steam/itch.io builds in v1.0 |
| Source control | Git with large binaries excluded unless approved | Keep audio/video and engine caches out of normal history |

The engine version is pinned to Godot 4.7.2; changing it requires a new decision. The repository baseline (project files, build commands, and test runner) is established in M0.

### 15.2 Architecture requirements

- `REQ-TECH-001`: Simulation MUST run at a fixed 60 Hz tick. Rendering MAY run at any uncapped or capped rate and MUST interpolate visual state where needed.
- `REQ-TECH-002`: Damage, movement, weapon timing, enemy AI, drops, and style scoring MUST be independent of render frame rate.
- `REQ-TECH-003`: Combat, movement, health/armor, style, and encounter logic MUST be separated from presentation code (rendering, animation, VFX, audio, UI).
- `REQ-TECH-004`: Weapons, enemies, bosses, style tiers, difficulty modifiers, drops, levels, and music metadata MUST be data-driven definitions, not scattered constants in code.
- `REQ-TECH-005`: Encounter randomness (drop rolls, spawn variation, AI scatter) MUST use a seeded per-encounter RNG. Style calculations and fixed-rule combat calculations MUST be deterministic.
- `REQ-TECH-006`: Projectiles, pickups, and frequent effects MUST be pooled. Entity and effect counts MUST be bounded and inspectable in the debug overlay.
- `REQ-TECH-007`: UI MUST consume read-only state and issue commands; it MUST NOT mutate health, ammo, score, or encounter state directly.
- `REQ-TECH-008`: The game MUST run fully offline after installation. No telemetry, account, or online check is required. Storefront DRM and platform achievement integration are outside this constraint but MUST be optional where feasible.
- `REQ-TECH-009`: All gameplay actions MUST be available on keyboard + mouse and gamepad. UI prompts MUST switch to the last used input device.
- `REQ-TECH-010`: Development builds MUST include a debug overlay and commands for frame times, simulation tick, entity counts, hitboxes, spawn points, encounter state, style state, damage logs, god mode, no-clip, spawn enemy, and skip/restart arena. These MUST be disabled or inaccessible in release builds by default.

### 15.3 Proposed runtime structure

The following structure applies to the Godot path (`D-001` resolved):

| Layer | Responsibilities |
| --- | --- |
| `sim` | Fixed-tick player motor, weapon firing, projectiles, damage, health/armor, drops, enemy AI, encounter director, style meter, difficulty modifiers |
| `presentation` | Camera, animation, VFX, audio playback, interpolation, post-processing |
| `ui` | HUD, menus, results, settings, input prompts |
| `data` | Weapon, enemy, boss, level, style, difficulty, and music definitions |
| `services` | Save/load, settings, audio bus routing, localization, asset registry |

Suggested composition boundaries: `PlayerMotor`, `HealthArmor`, `WeaponController`, `StyleMeter`, `EncounterDirector`, `EnemyAI`, `BossController`, `AudioDirector`, and `SaveService`. Keep global state limited to application lifecycle, save/settings services, and audio routing.

### 15.4 Performance and resource budgets

Minimum target hardware (`D-009`): phone-class devices in a mobile web browser and ~15-year-old x86_64 PCs at the class of Ultrakill's minimum specification (dual-core ~2.4 GHz CPU, 4 GB RAM, GeForce GTX 550 Ti / Radeon HD 6770 class GPU). The minimum target MUST reach 30 fps at lowest quality and reduced render scale. A 4-core x86_64 CPU (3.0 GHz class), 16 GB RAM, GTX 1660 6 GB / RX 5600 XT class GPU, SSD, and 1080p display may be used as a modern headroom-validation machine for 60 fps checks, but is not the minimum spec.

| Metric | Budget |
| --- | --- |
| Frame rate on minimum target (phone and ~15-year-old PC) | 30 fps average at lowest quality and reduced render scale |
| Frame rate on modern validation machine at 1080p | 60 fps average, 1% low ≥ 45 fps (headroom target, not minimum spec) |
| Frame-rate independence | Tested at 30, 60, and 144 fps with identical gameplay outcomes |
| Boot to main menu | ≤ 8 seconds |
| Level load | ≤ 5 seconds |
| Death to regained control | ≤ 0.5 seconds |
| Peak process memory | ≤ 1 GB on minimum target; ≤ 2 GB on modern validation machine |
| Active enemies | ≤ 12 on Normal, ≤ 16 absolute |
| Active player/enemy projectiles | ≤ 64 typical; hard cap data-driven |
| Audio voices | Set and enforce a hard cap; critical telegraphs always take priority |
| Save write | Atomic; no blocking of gameplay for more than one frame |

`REQ-TECH-011`: All launch levels MUST meet the frame, load, and retry budgets after content lock. Budget regressions MUST be fixed before release.

## 16. Data Model

Data definitions SHOULD use the engine's native resource or data format and be validated at load time.

| Definition | Required fields |
| --- | --- |
| `WeaponDef` | `id`, display name key, role, primary attack spec, alternate attack spec, ammo cost, max reserve, minimum arena reserve, fire interval, cooldown, projectile/beam spec, damage falloff, self-damage scalar, unlock level, audio/VFX references |
| `EnemyDef` | `id`, display name key, base health, shield (optional), movement speed, attack specs with telegraph times and range, stagger thresholds/cooldown, weak points, drop table, style kill factor, spawn constraints, audio/VFX references |
| `BossDef` | Base `EnemyDef` fields plus phase list, transition rules, arena hooks, weak-point multipliers, boss music id, health bar name key |
| `LevelDef` | `id`, act, title key, arena sequence, encounter definitions, spawn sets, arena locks/exits, checkpoints, secrets, environment references, music id, minimum reserve overrides if any |
| `EncounterDef` | Arena id, wave or trigger rules, enemy budget, spawn points, attack budget overrides, guaranteed drops on clear |
| `StyleConfig` | Rank definitions and thresholds, multipliers, event values, decay delay/rate, damage penalty, rank resource bonuses, grade thresholds |
| `DifficultyConfig` | Damage, fire rate, health, attack-budget, and drop modifiers; difficulty label keys |
| `MusicTrack` | `id`, exact original title, in-game label, video ID, source URL, artist credit, SPDX license id, license evidence quote and review date, allowed uses, attribution text, audio master source and checksum, loop start/end, gain, optional stem references, preload group |
| `ProfileSave` | Schema version, campaign unlocks, per-level best results by difficulty, discovered secrets, modified-run flags, unlocked cosmetics/cheats |
| `SettingsSave` | Schema version, input bindings, video, audio, gameplay, accessibility, and language preferences |

Validation rules:

- Every referenced id MUST resolve. Missing references MUST fail validation in development builds. Release builds MUST show a clearly labelled error asset or safe fallback and log the failure rather than crashing.
- Every level MUST reference exactly one assigned track from the Section 12.3 map and have an exit path for each arena.
- Every weapon MUST define both primary and alternate behavior.
- Every music track used by a level MUST have a non-empty license reference in `docs/ASSET_LICENSES.md` and an exact-title credit entry before release builds are produced.
- No QYLTYR track, `building bullshit`, or other uncleared upload may appear in definitions or builds. The sensitive original title may appear only in license/credit text, never in user-facing game labels, dialogue, filenames, or asset IDs.

## 17. Testing and Acceptance

### 17.1 Automated checks

Minimum coverage once the engine and test runner exist:

- Unit: armor absorption, health cap and pickup clamping, splash falloff, direct-hit plus splash formula, rocket-jump self-damage, dash charges/immunity, parry reflection, each style event and decay rule, tier effects, ammo consumption/minimum refills/emergency regeneration, drop pity logic, difficulty modifiers, boss phase transitions.
- Data validation: definitions load without missing references; every arena has reachable spawns and exit; every weapon has primary and alt; every level/boss maps to one cleared Section 12.3 track; all 8 exact original titles have a license entry and attribution; no QYLTYR or uncleared track is referenced; the sensitive original title is absent from user-facing strings, filenames, and asset IDs; no duplicate ids; save schema round-trip and migration.
- Integration: launch level from menu, clear an arena, restart after death, unlock a weapon, trigger boss phase transition, pause/resume, save/load profile, corrupt-save fallback, music loop/preload and menu-to-level playback transition.
- Input: keyboard + mouse and gamepad bindings trigger every gameplay action; rebinding persists.

### 17.2 Manual test checklist

- Movement and combat feel: responsiveness, momentum, dash, parry, rocket jumping, weapon swap, hit feedback.
- Readability: enemy telegraphs, off-screen warnings, color-independent cues, pickup visibility, exit visibility.
- Balance: each weapon has a useful role; each enemy can be beaten by at least two practical approaches; no dominant weapon trivializes all encounters.
- Flow: instant retry, no softlocks, no unavoidable damage, no stuck spawns, no missing pickups, no blocked exits.
- Accessibility: reduced-effects preset, captions, remapping, HUD scaling, gamepad-only flow.
- Performance and stability: all levels, long play sessions, pause/resume, alt-tab, controller hot-plug.

### 17.3 Defect severity and release gate

| Severity | Definition | v1.0 gate |
| --- | --- | --- |
| P0 | Data loss, crash on launch, security/privacy breach | Zero open |
| P1 | Progression blocker, softlock, unawarded save, corrupted settings, inability to complete a level | Zero open |
| P2 | Major feature broken or severe balance/performance failure without a workaround | Zero open |
| P3 | Noticeable defect with a workaround | Triaged; release blocker if it affects a core path |
| P4 | Cosmetic or wording issue | May ship if documented |

### 17.4 Vertical slice acceptance (M3 gate)

The vertical slice is accepted when `LVL-1-3` passes the Section 10.3 scope, the automated checks are green, two external playtesters can complete it without developer guidance, the performance budget is met, and there is no open P0/P1 defect.

### 17.5 v1.0 acceptance

v1.0 is accepted when:

- all 7 campaign levels, 4 weapons, 6 enemy archetypes, and 3 bosses are complete;
- all four difficulties are playable and tested;
- the full menu, settings, save, results, credits, and accessibility flows work offline;
- the 8 cleared soundtrack tracks are integrated, looped, credited, and covered by the required MIT notice;
- every shipped third-party asset has a recorded license and attribution;
- the containerized web release build passes the smoke test matrix in desktop and phone browsers, including minimum-spec-class hardware;
- Workshop Rush and Boss Rush are playable and tested;
- no P0, P1, or P2 defects remain;
- performance budgets from Section 15.4 are met.

## 18. Milestones

No calendar estimates are committed until team capacity is known. Each milestone is a gate; do not start the next milestone's production content before the current gate passes.

| Milestone | Deliverables | Exit criteria |
| --- | --- | --- |
| M0 — Pre-production | Approved spec and `AGENTS.md`; engine pinned (Godot 4.7.2); containerized web repository baseline; soundtrack license record and attribution plan | Docs approved; engine pinned; empty project builds into a web export and launches from the `Containerfile`-defined container on desktop and phone browsers |
| M1 — Movement prototype | Greybox arena; walk, jump, air control, dash, parry; keyboard/mouse, gamepad, and touch input; debug overlay | A movement course is completable on keyboard/mouse, gamepad, and touch; 30/60/144 fps behavior matches; no critical bugs |
| M2 — Combat prototype | Carbine, one arena, Trooper and Riot Shield, health/armor, style meter, drops, death/restart | A two-minute arena loop is playable end-to-end; no softlocks; at least one internal playtest confirms the core loop is fun |
| M3 — Vertical slice | `LVL-1-3` scope in Section 10.3; menu → level → results; `Main Menu` and `NEGA-Santa (ATNAS)` looping and credited; save profile | Section 17.4 accepted |
| M4 — Content complete | All 7 levels, 4 weapons, 6 enemies, 3 bosses, 4 difficulties, Workshop Rush, Boss Rush, all settings and accessibility features, all 8 licensed tracks integrated and credited | All content present; automated validation green; no P0/P1; localization keys externalized |
| M5 — Release candidate | Balance pass, performance pass, bug burn-down, containerized web build, credits/licenses, age-gate/rating review, manual test matrix | Section 17.5 accepted; container image tagged and archived |

Implementation status (2026-12-18, spec v0.4): M0–M1 automated checks pass. M2–M4 scope is implemented in greybox/procedural form with automated checks green (combat, arena loop autopilot, all bosses and campaign levels, rush modes, save/settings/migration, data/licensing validation, scene integration, web export). All eight licensed soundtrack masters are bundled with checksums, full-track loop points, loudness-matched gain, and credits; the `D-011` automated speech check of the sensitive-title track found no lyrics or spoken samples. Formal M2–M4 gates remain open pending manual playtests, target-hardware performance validation, a human listening/rating review, and the `D-004` release decision; M5 has not started.

## 19. Risks and Mitigations

| Risk | Likelihood | Impact | Mitigation |
| --- | --- | --- | --- |
| License evidence is incomplete for release or sensitive-title audio content is unverified | Medium | High | MIT is stated in all 8 descriptions and logged in `docs/ASSET_LICENSES.md`; standard MIT notice naming Raven Vector / TheRavenVector is adopted (`D-011`); verify the sensitive-title track's audio before release; exclude QYLTYR and uncleared uploads |
| Short 1:49–2:06 loops feel repetitive or loop poorly | Medium | Medium | Author loop points from the chosen source audio, record format/bitrate/checksum, crossfade where needed, loudness-match tracks, mix music under critical SFX, and record all edits (`D-012`) |
| Scope exceeds available capacity | High | High | Vertical-slice gate at M3; cap launch roster at 7 levels/4 weapons/6 enemies/3 bosses; Workshop Rush and Boss Rush are in v1.0 scope (`D-008`), so defer polish or post-launch extras if capacity slips |
| Combat becomes unreadable at high speed | Medium | High | Enforce telegraph minimums, attack budgets, silhouette/value rules, VFX budgets, and repeated readability playtests |
| Premise causes rating or audience issues | Medium | High | Maintain fictionalized satire targeting institutions; prohibit protected-group or real-person attacks; avoid real insignia; keep the sensitive track title out of in-game content and marketing; complete rating/age-gate review before launch |
| Engine or tooling choice slows development | Medium | Medium | Validate the engine in M1 with the riskiest movement/combat prototype; keep systems data-driven and engine-agnostic at the design level |
| Style system rewards degenerate repetition | Medium | Medium | Weapon variety bonus, repeated-weapon penalty, decay tuning, and playtest score analysis; keep all values data-driven |
| Repetitive encounters or burnout | Medium | Medium | Distinct act themes, enemy combinations, secrets, grade chasing, and compact replayable levels |
| Placeholder or unlicensed asset leaks into release | Medium | High | License log, content checklist at M4/M5, and explicit release-candidate asset audit |
| Save corruption or migration failure | Low | High | Versioned atomic saves, rolling backup, migration tests, clean-profile fallback |
| Performance regressions during content growth | Medium | Medium | Enforce budgets from M1 on minimum-target phone and ~15-year-old PC hardware, keep the perf test level in CI, and profile at each gate |
| Gore/rating compliance | Medium | Medium | `D-004` locks M-rated heavy gore; keep violence fictionalized and within ESRB M / PEGI 18 equivalents, and complete rating/age-gate review before launch |

## 20. Decisions

### 20.1 Resolved decisions

| ID | Decision | Resolution | Date |
| --- | --- | --- | --- |
| `D-001` | Engine, engine version, and primary language | **Accepted.** Godot 4.7.2 stable with typed GDScript. No engine change without a new decision. | 2026-12-17 |
| `D-002` | Launch storefronts and packaging targets | **Accepted.** Ship as a web build delivered in a container image built from a `Containerfile` (self-hosted web deployment). Native Windows/Linux builds and Steam/itch.io storefronts are not part of v1.0. | 2026-12-17 |
| `D-003` | Soundtrack license and scope | **Accepted.** Use only the 8 tracks in Raven Vector's *Santa VS The IDF* playlist. All 8 public descriptions state `Free to use under MIT License`; evidence is recorded in `docs/ASSET_LICENSES.md`. The QYLTYR series and `building bullshit` are excluded. Credit Raven Vector / TheRavenVector and the exact track titles. | 2026-12-17 |
| `D-004` | Gore level and target rating | **Accepted.** M-rated heavy gore: dismemberment and stylized graphic effects are permitted; target ESRB M / PEGI 18 equivalents. Violence stays fictionalized and must follow AGENTS.md Section 4. | 2026-12-17 |
| `D-005` | Gamepad aim-assist defaults and options | **Accepted.** Mild crosshair friction plus configurable magnetism on by default; strength is adjustable and fully disableable in settings. | 2026-12-17 |
| `D-006` | Launch localization languages | **Accepted.** English only at launch; all strings externalized through localization keys and ready for later languages. | 2026-12-17 |
| `D-007` | Final title and logo | **Accepted.** "Santa vs the IDF" is locked as the final title now; no further working-title phase. Logo production remains an art deliverable. | 2026-12-17 |
| `D-008` | Endless and boss-rush modes | **Accepted.** Workshop Rush endless arena and Boss Rush are included in v1.0 scope and the launch test matrix. | 2026-12-17 |
| `D-009` | Reference machine and minimum spec | **Accepted.** Minimum target: phone browsers at 30 fps on lowest quality and ~15-year-old x86_64 PCs at the class of Ultrakill's minimum spec. A modern machine may be used for 60 fps/1080p headroom validation, but is not the minimum spec. | 2026-12-17 |
| `D-010` | Soundtrack placement | **Accepted.** Use the one-to-one track map in Section 12.3: menu/results plus one track for each of the 7 levels, with three boss levels sharing their level's track. Loop points and edits are recorded per track. | 2026-12-17 |
| `D-011` | Formal MIT notice/copyright line and sensitive-track audio review | **Accepted.** Ship the standard MIT license text with the copyright line `Raven Vector / TheRavenVector`; no separate artist confirmation is required. Verifying that the sensitive-title track's audio contains no hateful lyrics, samples, or spoken content remains a pre-release gate. In-game naming stays The Orbital Lance. | 2026-12-17 |
| `D-012` | Source audio masters and loop points | **Accepted.** Use the best available public source covered by the MIT grant (lossless if offered, otherwise the highest-quality stream) as the audio master; author and record loop points, source format/bitrate/checksum, and loudness matching. No artist request is required. | 2026-12-17 |

### 20.2 Open decisions

None as of 2026-12-17. Add new decisions with the next free `D-` identifier.

## 21. Change Control and Traceability

- Requirements are identified by stable `REQ-*` IDs. Implementation commits and tests SHOULD reference the relevant ID.
- A change to a fixed constraint, roster scope, or acceptance gate requires updating this document and recording the reason in the version history.
- Tuning values may change without a new requirement ID, but the change MUST be made in data and reflected here if it alters the documented initial target.
- Decision status values: `Open`, `Proposed`, `Accepted`, `Rejected`, or `Superseded`. An accepted decision replaces the corresponding default in this document.
- Any change to the premise, faction portrayal, or violence level MUST be reviewed against `AGENTS.md` Section 4 before implementation.

### Version history

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-17 | Initial formal specification and agent guide created; engine and soundtrack rights remain open |
| 0.2 | 2026-12-17 | Verified the 8-track *Santa VS The IDF* soundtrack and MIT license statements; revised campaign to 7 levels mapped one-to-one to those tracks; added NEGA-Santa (ATNAS), The Iron Dome, and The Orbital Lance bosses; recorded license evidence and attribution rules |
| 0.3 | 2026-12-17 | Resolved all remaining decisions: pinned Godot 4.7.2 with typed GDScript; selected a containerized web build with phone and ~15-year-old PC minimum targets; locked M-rated heavy gore, mild default aim assist, English-only launch, final title, v1.0 Workshop Rush and Boss Rush modes, standard MIT notice, and best-public-source audio masters |
| 0.4 | 2026-12-18 | Recorded M2–M4 greybox implementation status and clarifications: denied-parry melee swing, splash 10% value at outer radius/direct+splash formula, boss threshold clamping/vent/plate rules, shield scaling and fire-rate/telegraph behavior; noted open release gates (manual playtests, target-hardware performance, rating/human listening review) after all 8 licensed music masters were imported with checksums, loop points, loudness-matched gain, and an automated D-011 speech check |

