# Santa vs the IDF

Satirical, fast-paced retro first-person shooter built with **Godot 4.7.2 stable** and typed GDScript. The authoritative requirements live in [`docs/GAME_SPEC.md`](docs/GAME_SPEC.md); contributor rules live in [`AGENTS.md`](AGENTS.md).

Current stage: **M1 movement prototype in progress** (M0 baseline complete). The main menu launches a greybox movement course with fixed-tick walk, jump, air control, dash, Yule Parry, keyboard/mouse + gamepad + touch input, and a debug overlay. There is no combat, final art, or audio yet.

## Requirements

- Godot **4.7.2 stable** (`D-001`) with the Web export templates installed for 4.7.2.
- Bash.
- Podman (default) or Docker for the web container image.

Check the engine version:

```sh
godot --version
# 4.7.2.stable...
```

With Nix, the pinned package can run the project without a global install:

```sh
nix-shell -p godot_4 --run './scripts/check.sh'
```

## Commands

Run from the repository root:

```sh
# Import assets and run the headless smoke test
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

`scripts/check.sh` runs Godot's importer and four headless scripts:

- `tests/smoke_test.gd` validates the layer directories, main scene, required audio buses (`Music`, `SFX`, `UI`, `Voice`), English translation loading, and the 60 Hz simulation tick.
- `tests/m1_movement_test.gd` covers tuning values, ground/air acceleration, jump/coyote/buffer timing, dash charges/recharge/air limit/immunity, parry window/cooldown/refund/heal, camera toggles, the greybox course definition and parry-gate flow, input bindings, touch input state, locale keys, and 30/60/144 fps fixed-tick equivalence.
- `tests/m1_scene_test.gd` instantiates the course scene headlessly and drives touch, keyboard/mouse, and gamepad input events plus debug keys through the viewport.
- `tests/m1_course_playthrough_test.gd` runs the full greybox course from spawn through jump, step, air-dash gap, orb parry, gate, and exit using only `InputFrame` commands without teleporting the player.

## Movement prototype (M1)

The greybox course (`presentation/movement_course.tscn`) runs its simulation at a fixed 60 Hz in `sim/` and interpolates the camera and orb visuals in `presentation/`. All tuning lives in `data/movement_tuning.tres`; the course layout, parry orb, gate, and exit are in `data/movement_course.json` and are validated at load.

| Input | Move / look | Jump | Dash | Parry | Restart |
| --- | --- | --- | --- | --- | --- |
| Keyboard + mouse | WASD / mouse | Space | Shift | F or right mouse | R |
| Gamepad | Left stick / right stick | A | B or RB | X or LB | Y |
| Touch | Left stick / drag right side | JUMP | DASH | PARRY | RESTART / MENU buttons |

- Touch controls appear on mobile/touch devices and wake on the first touch.
- `Esc` releases the captured mouse; press it again (or use the mobile back button) to return to the main menu.
- Debug keys are available only in debug/editor builds (`OS.is_debug_build()`): `F1` overlay, `F2` no-clip, `F3` restart, `F4` hitbox/spawn markers, `F5` god mode, `F7` skip arena.
- The course is: jump gap → jump up step → dash gap → parry the training orb back into the crystal to open the gate → reach the exit pad.
- M1 manual verification still required before the milestone gate passes: keyboard/mouse, gamepad, and phone touch playthroughs; 30/60/144 rendered-fps behavior on target hardware; no critical bugs.

`scripts/build_web.sh` uses the `Web` export preset with the 4.7.2 Web export templates. It runs `--import` first so generated translations exist, exports a release build, and checks that `index.html`, `index.js`, `index.wasm`, and `index.pck` were produced.

## Web delivery

The `Web` preset uses the Compatibility renderer, 1280x720 base viewport with expanded canvas scaling, and **single-threaded WebAssembly** (`variant/thread_support=false`) so the game runs in phone browsers without `SharedArrayBuffer` or COOP/COEP headers.

`Containerfile` serves `build/web/` with nginx 1.29.8 on port 8080. It copies the already-exported web build, so the export must run before the image build; `scripts/build_container.sh` enforces that order. The container serves `.wasm` as `application/wasm` and gzips the large JS/WASM/PCK payloads.

Generated exports (`build/`), Godot caches (`.godot/`), and generated translation files (`*.translation`) are ignored by Git.

## Project layout

Layer boundaries follow `docs/GAME_SPEC.md` Section 15.3:

| Path | Layer | Contents |
| --- | --- | --- |
| `sim/` | Simulation | Fixed-tick player motor, parry/course simulation, collision, and future weapons, AI, style meter |
| `presentation/` | Presentation | Camera rig, course scene, interpolation, and future VFX/audio playback |
| `ui/` | UI | HUD, menus, debug overlay, touch controls, and future results/settings |
| `data/` | Data | Movement tuning resource, greybox course definition, and future weapon/enemy/level/music definitions |
| `services/` | Services | Save/load, settings, audio routing, localization, asset registry |
| `locale/` | Localization | CSV string tables (English at launch, `D-006`) |
| `tests/` | Tests | M0 smoke test, M1 movement tests, and M1 scene integration test |
| `scripts/` | Tooling | Check, export, and container scripts |
| `deploy/` | Delivery | nginx configuration for the web container |
| `docs/` | Documentation | Game spec and asset license records |

## Source control

The repository is initialised with Git. Do not commit, push, tag, or open a pull request unless the user explicitly asks. Do not commit generated build outputs or engine caches.
