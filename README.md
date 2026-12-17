# Santa vs the IDF

Satirical, fast-paced retro first-person shooter built with **Godot 4.7.2 stable** and typed GDScript. The authoritative requirements live in [`docs/GAME_SPEC.md`](docs/GAME_SPEC.md); contributor rules live in [`AGENTS.md`](AGENTS.md).

Current stage: **M0 pre-production baseline**. The project contains a placeholder boot menu only; gameplay systems start in M1. The placeholder icon and menu are not final art.

## Requirements

- Godot **4.7.2 stable** (`D-001`) with the Web export templates installed for 4.7.2.
- Bash.
- Podman (default) or Docker for the web container image.

Check the engine version:

```sh
godot --version
# 4.7.2.stable...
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

`scripts/check.sh` runs Godot's importer and `tests/smoke_test.gd` through `godot --headless --path . --script res://tests/smoke_test.gd`. It validates the layer directories, main scene, required audio buses (`Music`, `SFX`, `UI`, `Voice`), English translation loading, and the 60 Hz simulation tick.

`scripts/build_web.sh` uses the `Web` export preset with the 4.7.2 Web export templates. It runs `--import` first so generated translations exist, exports a release build, and checks that `index.html`, `index.js`, `index.wasm`, and `index.pck` were produced.

## Web delivery

The `Web` preset uses the Compatibility renderer, 1280x720 base viewport with expanded canvas scaling, and **single-threaded WebAssembly** (`variant/thread_support=false`) so the game runs in phone browsers without `SharedArrayBuffer` or COOP/COEP headers.

`Containerfile` serves `build/web/` with nginx 1.29.8 on port 8080. It copies the already-exported web build, so the export must run before the image build; `scripts/build_container.sh` enforces that order. The container serves `.wasm` as `application/wasm` and gzips the large JS/WASM/PCK payloads.

Generated exports (`build/`), Godot caches (`.godot/`), and generated translation files (`*.translation`) are ignored by Git.

## Project layout

Layer boundaries follow `docs/GAME_SPEC.md` Section 15.3:

| Path | Layer | Contents |
| --- | --- | --- |
| `sim/` | Simulation | Fixed-tick player motor, weapons, projectiles, damage, AI, encounters, style meter |
| `presentation/` | Presentation | Camera, animation, VFX, audio playback, interpolation |
| `ui/` | UI | HUD, menus, results, settings, input prompts |
| `data/` | Data | Weapon, enemy, boss, level, style, difficulty, and music definitions |
| `services/` | Services | Save/load, settings, audio routing, localization, asset registry |
| `locale/` | Localization | CSV string tables (English at launch, `D-006`) |
| `tests/` | Tests | Headless smoke test baseline; expanded with M1+ systems |
| `scripts/` | Tooling | Check, export, and container scripts |
| `deploy/` | Delivery | nginx configuration for the web container |
| `docs/` | Documentation | Game spec and asset license records |

## Source control

The repository is initialised with Git. Do not commit, push, tag, or open a pull request unless the user explicitly asks. Do not commit generated build outputs or engine caches.
