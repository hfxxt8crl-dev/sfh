# Banner of Ashes — NGE1

Architecture rule: **everything drawn is Swift; everything simulated is C++.**

- `engine/`, `game/` — C++20: ECS, fixed-step loop, battle simulation (units, heroes, weather, terrain), campaign (105 battles + 60 side missions, objectives, waves, final siege), AI (3 difficulties, counter-picking), cutscene timeline, strings (5 languages), save format. Exposed to Swift through `game/capi.h`.
- `ios/` — Swift: Metal renderer, camera, gestures, HUD, text, audio, save storage. `Atlas.swift` is generated.
- `tools/art/gen_atlas.py` — procedural art -> `assets/atlas.png` (+ UV tables for Swift and the C++ preview).
- `tools/audio/gen_audio.py` — procedural sound effects and music loops -> `assets/sfx/*.wav`.
- `preview/`, `tools/demo.cpp` — dev-only software preview mirroring the Swift layout, to check art/layout on Linux.
- Tests (Linux): `cmake -S . -B build && cmake --build build && ctest --test-dir build` — simulation, balance matrix, campaign (all 165 levels + 640-unit stress test), engine, C API.
- iOS: `xcodegen generate`, then build `NGE1.xcodeproj` (see `.github/workflows/build.yml`; `tools/ci/report.py` writes the error log).

## Release
See `docs/RELEASE.md` (build, device checklist, distribution routes) and `docs/STORE_LISTING.md`. `.github/workflows/build.yml` builds on every push and uploads `ERRORS.log` (all errors in one file) and, on success, `NGE1.ipa`.
