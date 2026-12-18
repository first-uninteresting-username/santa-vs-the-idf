# Santa vs the IDF

Satirical, fast-paced retro first-person shooter built with **Godot 4.7.2 stable** and typed GDScript. The authoritative requirements live in [`docs/GAME_SPEC.md`](docs/GAME_SPEC.md); contributor rules live in [`AGENTS.md`](AGENTS.md).

Current stage: **M2–M4 implementation complete as a greybox/procedural build; release gates remain open** (see [Open release blockers](#open-release-blockers)). The game has a 7-level campaign across 3 acts, 4 weapons, 6 enemy archetypes, 3 multi-phase bosses, 4 difficulties, style meter, health/armor, drops, death/retry, Workshop Rush, Boss Rush, save profile, settings/rebinding, accessibility presets, HUD, menus, results, credits, controller/touch support, and fixed-60 Hz simulation with a 30/60/144-fps render-independent tick.

## Requirements

- Godot **4.7.2 stable** (`D-001`) with the Web export templates installed for 4.7.2.
- Bash.
- Python 3 (only for launch-page credit injection during web export).
- Podman (default) or Docker for the web container image.

Check the engine version:

```sh
godot --version
# 4.7.2.stable...
```

With Nix, the pinned engine and export templates can run the checks and export without a global install:

```sh
# Checks
nix-shell -p godot_4 --run './scripts/check.sh'

# Web export: make 4.7.2 web templates visible to Godot first, then build
nix-shell -p godot_4 godot_4-export-templates-bin --run '
  mkdir -p "$HOME/.local/share/godot/export_templates/4.7.2.stable"
  ln -sf "$(dirname "$(readlink -f "$(which godot)")")"/../share/godot/export_templates/4.7.2.stable/* \
    "$HOME/.local/share/godot/export_templates/4.7.2.stable/" 2>/dev/null || true
  ./scripts/build_web.sh
'
```

If the Nix template package is in a separate store path, link its `share/godot/export_templates/4.7.2.stable/*` files into `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Commands

Run from the repository root:

```sh
# Import assets and run every headless check
./scripts/check.sh

# Build the Web release export into build/web/
./scripts/build_web.sh

# Export and build the web runtime container image
./scripts/build_container.sh

# Serve the built image on http://localhost:8080 (foreground)
./scripts/run_container.sh

# Use Docker or another port
CONTAINER_ENGINE=docker ./scripts/build_container.sh
CONTAINER_ENGINE=docker PORT=9000 ./scripts/run_container.sh

# Open the project in the Godot editor
godot --path .
```

Environment overrides:

| Variable | Used by | Default |
| --- | --- | --- |
| `GODOT` | `check.sh`, `build_web.sh` | `godot` |
| `CONTAINER_ENGINE` | `build_container.sh`, `run_container.sh` | `podman` if present, otherwise `docker` |
| `IMAGE` | `build_container.sh`, `run_container.sh` | `localhost/santa-vs-the-idf:dev` |
| `PORT` | `run_container.sh` | `8080` |

`scripts/check.sh` runs Godot's importer and these headless scripts:

- `tests/smoke_test.gd` — M0 layer directories, main scene, audio buses, locale, and 60 Hz tick.
- `tests/m1_movement_test.gd` — tuning, movement, jump/coyote/buffer, dash, parry timing, camera, course, input, locale, and 30/60/144 fps fixed-tick equivalence (239 checks).
- `tests/m1_scene_test.gd` — M1 course scene keyboard/mouse, gamepad, touch, debug keys (32 checks).
- `tests/m1_course_playthrough_test.gd` — full M1 greybox course via input commands only (10 checks).
- `tests/m2_combat_test.gd` — armor/health, style events and decay, all four weapons, ammo/regen, splash/direct/rocket-jump math, shield/aura/budget, enemy attacks, parry, melee cooldown, mortar, drone, hound, spawn safety, arena flow, drops/pity, difficulty, death/checkpoint restart, secrets (273 checks).
- `tests/m2_arena_loop_test.gd` — input-only autopilot clears the 20-enemy M2 arena loop without teleports or direct damage (8 checks).
- `tests/m3_boss_campaign_test.gd` — all three bosses' phases/weak points/shields/plates/parries, all 7 campaign levels through real triggers/gates/exit, Boss Rush, Workshop Rush, profile unlocks and best results (439 checks).
- `tests/data_save_settings_test.gd` — data validation, manifest/audio files/checksums/loop loading, licensing/credits, locale coverage, sensitive-title rules, audio buses/SFX/preload, save/settings atomic writes, backups, corrupt fallbacks, v1 migration, rebinding persistence, touch sampling (645 checks).
- `tests/game_scene_test.gd` — main menu, level select, credits, options, game scene, keyboard/mouse/touch fire, weapon switching/alt-fire, pause/resume, death/retry, debug tools, results, campaign profile save, menu-to-game launch (79 checks).

## Game content

### Campaign (7 levels, 3 acts)

| Level | Title | Music track | Introduces |
| --- | --- | --- | --- |
| `LVL-1-1` | CLAUS | `CLAUS` | Carbine, Nutcracker Trooper, Frost Hound |
| `LVL-1-2` | Third Party | `Third Party` | Coalburst, Snowdrone, Riot Shield |
| `LVL-1-3` | NEGA-Santa (ATNAS) | `NEGA-Santa (ATNAS)` | Reindeer Launcher, boss NEGA-Santa (two phases) |
| `LVL-2-1` | The Great Ally | `The Great Ally` | Sleigh-Bell Rail, Mortar Elf |
| `LVL-2-2` | THE IRON DOME | `THE IRON DOME` | Signal Officer, boss The Iron Dome (three phases) |
| `LVL-3-1` | IDF Theme | `IDF Theme` | Full enemy roster combinations |
| `LVL-3-2` | The Orbital Lance | Space Laser Bossfight (original title only in manifest/license/credits) | Boss The Orbital Lance (three phases) |

Each level has 3–4 arenas, 2–3 waves per arena, raised east/west platforms with jump-up steps (two traversal lanes and a vertical option), locked entry/exit barriers, guaranteed clear drops, 2 secrets on platform tops, and a level exit pad. Levels unlock in order and save best results per difficulty.

Modes: **Workshop Rush** (endless escalating waves in one arena, supply drops between rounds, results on death) and **Boss Rush** (three boss arenas in sequence) are selectable from the main menu. The M1 Movement Course and M2 Combat Arena remain available under prototype entries.

### Enemies and bosses

- **Nutcracker Trooper** — strafing 3-round burst, telegraphed parryable projectiles.
- **Riot Shield** — frontal shield absorbs 80% of non-explosive damage; Dense Slug deals 2× shield damage, explosions 1.5×; front shield can be broken permanently.
- **Snowdrone** — flies at 4–8 m, fires slow parryable 10-damage orbs.
- **Mortar Elf** — marks a 2.5 m ring for 1.0 s before a 30-damage blast.
- **Frost Hound** — telegraphed pounce; parryable contact.
- **Signal Officer** — 8 m visible aura ring and links reduce allied damage taken by 25%; killing it ends the aura immediately.
- **NEGA-Santa (ATNAS)** — parryable arm shots, jumpable shockwave, weak point after parry/heavy stagger, adds at 50% health.
- **The Iron Dome** — rotating shield sectors with one vulnerable gap, marked artillery rings, exposed heat vent after attacks, summoned Riot Shield support at phase transitions.
- **The Orbital Lance** — three breakable armor plates expose the core, marked beam sweeps, floating Snowdrone turrets, final-phase reflectable projectile bursts.

### Weapons

| Slot | Weapon | Primary | Alternate |
| --- | --- | --- | --- |
| 1 | Candy-Cane Carbine | 9 shots/s hitscan, 12 dmg, 1.5° spread, 240 reserve | Peppermint Spread: 5×8, 0.55 s, 2 ammo |
| 2 | Coalburst | 10×8 pellets, 0.8 s pump, 0.5× beyond 20 m, 32 reserve | Dense Slug: 55 dmg, 0.8 s, 2 ammo, breaks shields |
| 3 | Reindeer Launcher | 80 direct + 50 splash in 3 m, 1.05 s, 35% self-damage, 16 reserve | Cluster Cracker: 3 mini-bombs, 25 splash in 2 m, 1.5 s, 1 ammo |
| 4 | Sleigh-Bell Rail | Hold 0.45 s, release 150 dmg piercing up to 3, 1.0 s, 12 reserve | Quick Shot: 60 dmg hitscan, 0.35 s |

All weapons are data-driven in `data/weapons.json`; switching completes in 0.09 s; fire input buffers for 0.12 s; Rail charge cancels on switch; exhausted total ammo regenerates Carbine rounds at 1/s up to 10; arena entry tops up minimum reserves (60/8/3/1).

### Controls

| Input | Move / look | Jump | Dash | Parry / melee | Fire | Alt fire | Weapons | Pause / restart |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Keyboard + mouse | WASD / mouse | Space | Shift | F or right mouse | Left mouse | E or middle mouse | 1–4, mouse wheel | Esc or P / R |
| Gamepad | Left stick / right stick | A | B or RB | X or LB | Right trigger | Left trigger | D-pad left/right | Start / Y |
| Touch | Left stick / drag right | JUMP | DASH | PARRY | FIRE | ALT | SWAP | MENU / RESTART |

- A parry press while parry is on cooldown performs a normal 30-damage melee swing with no defensive effect.
- `Esc` pauses; when paused, `Esc` / Start resumes. Settings, pause, results, credits, and level select are keyboard/mouse/gamepad navigable.
- Touch controls appear on mobile/touch devices and wake on the first touch; combat buttons include FIRE, ALT, and SWAP.
- Debug keys (debug/editor builds only): `F1` overlay · `F2` no-clip · `F3` restart encounter · `F4` hitboxes/spawn markers · `F5` god mode · `F6` spawn enemy · `F7` skip arena. The overlay shows fps/frame ms, tick, state, entity/projectile/pickup counts, attack slots, drops/pity, style, movement/dash/parry state, weapon, and damage log tail.

### Settings and save data

- `user://settings.json` (rolling `.bak`): FOV 70–120 (default 100), render scale 50–100%, VSync, frame cap, mouse sensitivity, touch look sensitivity and mirrored touch layout, invert Y, aim assist strength (default mild 35%, disableable), reduced-effects preset, head bob, dash kick, landing dip, screen shake, hit stop, motion blur, damage vignette, HUD scale 80–150%, HUD opacity 20–100%, crosshair color preset, style popups, hit markers, damage numbers, subtitles/captions, four-mode difficulty, per-bus volume/mute (Master/Music/SFX/UI/Voice), and keyboard/mouse + gamepad rebinding.
- `user://profile.json` (rolling `.bak`): schema version, campaign unlocks, per-level best results per difficulty, discovered secrets, modified-run flag/results, cosmetics/cheats lists. Atomic writes, v1→v2 migration, corrupt-main → backup fallback, corrupt-both → clean profile with a visible message.
- Mid-level progress is not persisted by design (`REQ-SAVE-005`). Results record time, score, peak rank, kills, parries, secrets, deaths, and grade; modified runs never overwrite best scores.

### Accessibility

- Crosshair shape changes for target brackets, Rail charge arc, parry diamond, hit marker, and blocked marker (not color alone), with classic, high-contrast yellow, and blue color presets.
- Enemy telegraphs use an exclamation icon and ground rings with animation; captions provide text for every attack cue and boss phase.
- Reduced-effects preset disables head bob, dash kick, landing dip, screen shake, hit stop, motion blur, and damage vignette.
- Damage vignette is steady/low-contrast and can be disabled; low health has a text cue in addition to audio/visuals.
- HUD scale/opacity controls, subtitles toggle, hit markers/damage numbers/style popup toggles, parry toggle option, aim assist strength, and rebindable actions.

## Audio and licensing status

- `data/music_manifest.json` contains all 8 cleared tracks with exact original titles, in-game labels, video IDs, source URLs, Raven Vector / TheRavenVector attribution, MIT evidence quotes, review date, allowed uses, attribution text, source/output formats and bitrates, source/output SHA-256 checksums, loop points, gain, measured loudness/true peak, edits, and stems fields.
- `services/credits_service.gd` and the in-game Credits panel include the required credit block, all 8 exact original titles, attribution lines, and the standard MIT license text with `Copyright (c) 2026 Raven Vector / TheRavenVector`.
- `scripts/build_web.sh` injects `deploy/launch_credits.html` into the exported `index.html` so the launch page also carries the artist credit, channel link, all 8 exact titles, and the MIT notice.
- The sensitive track's original title appears only in the license record, manifest, exact-title credits/launch-page attribution, and `CreditsService`; level/boss names, asset IDs, filenames, locale strings, and user-facing labels use **The Orbital Lance** / `orbital_lance`.
- **All 8 licensed audio masters are bundled** at `assets/music/<filename_slug>.ogg` (15.5 MB total). On 2026-12-18 the best public YouTube `bestaudio` streams (format 251, WebM/Opus, 48 kHz stereo) were acquired in the Orchard cluster, transcoded to Ogg Vorbis q5, checksummed, full-track loop-enabled at runtime, and gain-matched toward -16 LUFS with a -1 dBFS true-peak cap. `AudioService` preloads them from manifest `audio_file` paths, applies looping and gain, and reports a warning if a file is missing. Procedural SFX remain original, generated at runtime, and routed through Music/SFX/UI/Voice buses with positional playback and music ducking for telegraphs.
- The `D-011` automated speech check of the sensitive-title track (`whisper.cpp` tiny.en and base.en) returned only `(upbeat music)` / `[Music]` with no lyrics or spoken samples; this and the imported master details are recorded in `docs/ASSET_LICENSES.md`.

## Open release blockers

These are user/hardware/release decisions or external validations that cannot be completed inside the repository alone:

1. **Rating/age-gate review (`D-004`) and human listening confirmation:** the automated `D-011` speech check found no lyrics/spoken content on the sensitive-title track, but the formal M-rated release gate and a human listening pass remain before a final release candidate.
2. **Manual playtest matrix:** real phone touch playthroughs, gamepad playthroughs, keyboard/mouse full campaign playthroughs, 30/60/144 rendered-fps verification on target hardware, reduced-effects/gamepad-only accessibility flow, and two external M3 playtesters. Headless automated checks and an exported-build browser boot are the only checks run here.
3. **Container/performance validation:** very low-end phone and ~15-year-old PC 30 fps validation and process-memory measurement on the deployed build require target hardware.
4. **Art/audio final pass:** procedural low-poly greybox visuals and synth SFX are explicitly labelled pre-release placeholders; final production art and remaining non-music audio assets have not been commissioned.

## Web delivery

The `Web` preset uses the Compatibility renderer, 1280×720 base viewport with expanded canvas scaling and HiDPI disabled, and **single-threaded WebAssembly** (`variant/thread_support=false`) so it runs in phone browsers without `SharedArrayBuffer` or COOP/COEP headers. `export_presets.cfg` includes `data/*.json`, `data/levels/*.json`, and `docs/ASSET_LICENSES.md` in the PCK alongside scripts/resources and generated translations.

`scripts/build_web.sh` imports, exports release to `build/web/`, checks `index.html`, `index.js`, `index.wasm`, and `index.pck`, and injects the launch-page credits overlay. `Containerfile` serves `build/web/` with nginx 1.29.8 on port 8080; `deploy/nginx.conf` serves `.wasm` as `application/wasm` and gzips large JS/WASM/PCK payloads. `scripts/build_container.sh` enforces export-before-image order.

## Project layout

| Path | Layer | Contents |
| --- | --- | --- |
| `sim/` | Simulation | Fixed-tick player motor, weapon controller/defs, style meter/config, enemy AI/defs, level defs, projectile pool, pickups, `LevelSim`, M1 movement course sim/collision |
| `presentation/` | Presentation | `game.tscn`/`game.gd`, camera rig, weapon viewmodel, procedural enemy/boss visuals, M1 movement course |
| `ui/` | UI | Main menu/level select/credits, pause, settings, results, combat HUD, M1 HUD, debug overlay, touch controls |
| `data/` | Data | Movement tuning resource, M1 course, weapons, enemies/bosses, style, difficulties, campaign, 7 campaign levels + 3 extra levels, music manifest |
| `assets/music/` | Audio assets | Eight bundled licensed Ogg Vorbis masters with Godot import metadata |
| `services/` | Services | Asset registry/validation, save/profile, settings/rebinding, input service, audio service, credits, launch parameters |
| `locale/` | Localization | English CSV string table (`D-006`) |
| `tests/` | Tests | M0/M1/M2/M3/M4/data/save/settings/scene headless test scripts |
| `scripts/` | Tooling | Check, web export, container build/run scripts |
| `deploy/` | Delivery | nginx config, launch-page credits HTML |
| `docs/` | Documentation | Game spec and asset license/provenance records |

## Source control

The repository is initialized with Git. Do not commit, push, tag, or open a pull request unless the user explicitly asks. Do not commit generated build outputs (`build/`), engine caches (`.godot/`), or large unreviewed binaries.
