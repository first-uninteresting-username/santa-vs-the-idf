# AGENTS.md

Instructions for coding agents and contributors working in this repository.

## 1. Project

**Santa vs the IDF** is a single-player, fast-paced retro first-person shooter in the spirit of DOOM and Ultrakill: high movement speed, aggressive close-range combat, expressive weapon handling, and a visible style meter. The holiday setting is played against a cold, militarized industrial aesthetic.

The authoritative game requirements live in [`docs/GAME_SPEC.md`](docs/GAME_SPEC.md). Read it before changing gameplay, content, or architecture. If implementation and spec disagree, surface the conflict and update the spec before changing intended behavior.

## 2. Current state

- Project stage: M2–M4 implementation complete as a greybox/procedural build with all eight licensed soundtrack masters bundled and automated checks green; formal release gates remain open pending the `D-004` rating review, manual playtests, container validation, and target-hardware performance checks.
- Engine and language: **Godot 4.7.2 stable** with typed GDScript (`D-001` resolved). Do not change the pinned engine version without a new decision.
- Platform: web build delivered in a container image built from a `Containerfile`, targeting phone browsers and ~15-year-old PCs (`D-002`, `D-009`).
- Project baseline (M0): Godot 4.7.2 project in Compatibility renderer mode, externalized English strings, required audio buses, layer directories from `docs/GAME_SPEC.md` Section 15.3, single-threaded Web export preset, and an nginx `Containerfile` serving the web build.
- M1 movement prototype: greybox course (`presentation/movement_course.tscn`) with fixed-60 Hz player motor in `sim/`, data-driven tuning (`data/movement_tuning.tres`) and course (`data/movement_course.json`), keyboard/mouse, gamepad and touch input, HUD, and a debug-build-only overlay. Headless tests live in `tests/m1_movement_test.gd`, `tests/m1_scene_test.gd`, and `tests/m1_course_playthrough_test.gd`.
- M2–M4 greybox implementation: data-driven weapons, enemies/bosses, style meter, difficulties, 7-level campaign, M2 arena, Workshop Rush, Boss Rush, save/settings persistence and migration, combat HUD, pause/results/settings/credits/level-select menus, procedural low-poly visuals and original procedural SFX, licensed-music manifest/credits hooks, and all 8 bundled MIT-licensed soundtrack masters at `assets/music/`. Headless suites cover combat, input-only arena autopilot, boss/campaign/rush traversal, data/licensing/audio-file/checksum checks, locale/save/settings/input, and scene integration.
- The licensed audio masters were imported on 2026-12-18 with source/output checksums, loop points, loudness normalization, and credits recorded in `data/music_manifest.json` and `docs/ASSET_LICENSES.md`; the `D-011` automated speech-to-text check found no lyrics/spoken samples on the sensitive-title track. Manual playtests, target-hardware performance/container validation, the `D-004` rating review, and a human listening pass remain open before a final release candidate.
- Build, check, and container commands are documented in `README.md`; use those scripts rather than inventing new entry points.

## 3. Design pillars

Every gameplay change should serve at least one of these:

1. **Move fast, stay close.** Momentum and positioning matter more than cover shooting.
2. **Style is survival.** Aggressive, varied play feeds the style meter and resource loop.
3. **Readable chaos.** Enemies, attacks, pickups, and exits stay legible in busy arenas.
4. **Holiday contrast.** Christmas iconography meets steel, snow, and hostile machinery with a distinct silhouette and palette.
5. **Short, sharp, replayable.** Levels are compact, restart quickly, and reward mastery.

Do not copy names, maps, sprites, sounds, code, or other assets from DOOM, Ultrakill, or any other game.

## 4. Content and safety guardrails

- Treat the premise as **fiction and satire directed at institutions and military power**, not at protected groups or real individuals.
- Do not include hate symbols, extremist propaganda, harassment of real people, doxxing, or real operational/tactical information.
- Faction emblems, uniforms, and equipment should be clearly fictionalized. Avoid real unit insignia or claims that events depict real operations.
- Keep the tone stylized and over-the-top. Gore level and rating target are set by `D-004`: M-rated heavy gore (dismemberment and graphic effects permitted within the guardrails above; target ESRB M / PEGI 18 equivalents).
- Do not add real-world political slogans, propaganda, or targeted mockery of civilians or ethnic/religious groups.
- The soundtrack upload titled `Santa VS the IDF official ost - Jewist Space Laser Bossfight` invokes an antisemitic conspiracy trope in its original title. Keep that exact title only in the license record, manifest, and required credits. Do not use it as an in-game boss, level, faction, marketing term, or user-facing label; the in-game boss is **The Orbital Lance**. Confirm the audio contains no hateful lyrics or samples before shipping (pre-release gate under `D-011`).

## 5. Music and asset provenance

- The soundtrack source is the YouTube channel [TheRavenVector](https://www.youtube.com/@TheRavenVector/videos). Use only the 8 tracks in its *Santa VS The IDF* playlist (`PLSsRRSC7JJJQ`); the separate QYLTYR series and other uploads are out of scope.
- The public descriptions for all 8 in-scope uploads state `Free to use under MIT License`, with some adding `(Free to use for whatever, just credit me and the song)`. Exact titles, video IDs, evidence quotes, lengths, and required attribution are recorded in `docs/ASSET_LICENSES.md`.
- Credit **Raven Vector / TheRavenVector** and the exact track title wherever the music is used. The original title of the upload containing `Jewist` appears only in the license record, manifest, and required credits, as required for attribution.
- Do not add any other channel upload without checking its description and recording the evidence first. `building bullshit` has no license statement and is excluded; the QYLTYR tracks are excluded by scope.
- The video descriptions do not contain the full MIT text or a separate copyright-holder line. By `D-011`, ship the standard MIT notice with the copyright line `Raven Vector / TheRavenVector`, and verify the audio content of the sensitive-title track before release.
- Store music metadata in a track manifest; keep audio binaries out of the repository unless the user approves the size and licensing. Use the best available public source covered by MIT (lossless if offered, otherwise the highest-quality stream) and record the source format, bitrate, checksum, loop points, and any edits (`D-012`).
- Placeholder art/audio must be original or clearly licensed and named as placeholder. Never ship a placeholder as final.
- No AI-generated asset is exempt from these rules; record its provenance in the license log.

## 6. Engineering conventions

Godot 4.7.2 is pinned (`D-001`). Document exact commands in `README.md` once the project is scaffolded.

- Prefer data-driven definitions for weapons, enemies, levels, style tiers, and music metadata. Designers should be able to tune values without rewriting AI or UI code.
- Keep simulation logic separate from rendering, audio, and UI. Combat and style calculations should be deterministic and testable.
- Use a fixed simulation tick; interpolate visuals if needed. Never tie damage, fire rate, movement, or style decay to rendered frame rate.
- Keep global/singleton state minimal. Scene-local state and explicit dependencies are preferred.
- No hardcoded player-facing strings in gameplay code; use keys or the engine's translation system. Launch language is English only (`D-006`), but all strings stay externalized.
- Keep hot-path code allocation-free where practical. Pool projectiles and effects.
- Do not commit generated build outputs, engine caches, credentials, or large unreviewed binaries.
- Limit scope in each change. Do not refactor unrelated systems while implementing a feature.

## 7. Workflow

1. Read this file and the relevant sections of `docs/GAME_SPEC.md`.
2. Check the current tree and existing conventions before editing.
3. Make the smallest coherent change that satisfies the requirement.
4. Verify with focused automated checks, then a manual smoke test where behavior is visible.
5. Update docs and requirements when behavior or decisions change.
6. Report exact commands run, pass/fail status, and anything left unverified.

Do not commit, push, rewrite history, tag, or open a pull request unless the user explicitly asks. Treat uncommitted changes as user-owned work.

## 8. Definition of done for changes

A change is done when:

- it satisfies the linked requirement(s) or clearly states why the spec changed;
- existing behavior is preserved or intentional changes are documented;
- relevant tests/builds/checks pass, or failures are reported with exact output;
- new content has provenance and licensing recorded if applicable;
- no placeholders are presented as final work.
