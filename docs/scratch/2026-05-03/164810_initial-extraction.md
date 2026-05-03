# 2026-05-03 — initial extraction from asf-kudu/examples/caf

## What was done

Promoted the CAF/Aeron example from `asf-kudu/examples/caf/` into a
first-class project at `wxs/reach`:

- Submodule `components/kudu` → `git@github.com:rch/asf-kudu.git`,
  branch `rch/devenv`, pinned at `9fd230d111b8868e9d1c8685f12077b455126c2f`
  (current github tip; the user's local has one extra unpushed commit
  `ac20db3a5` which is devenv-only and irrelevant to reach)
- Source layout: flat `src/` + `apps/` + `examples/{caf-stdlib,aeron-stdlib,phases}/` + `tests/`
- CMake helpers under `cmake/`: `FindKudu.cmake`, `FindAeron.cmake`, `FindCAF.cmake`
- Top-level `CMakeLists.txt` builds `libreach` (event sourcing + Aeron bridge), apps, examples, tests
- mdbook scaffold under `docs/current/`, README split into chapters along the original section boundaries
- Justfile, devenv.nix, devenv.yaml, .envrc, pyproject.toml, config/base.conf, .env.example
- BDD harness scaffold matching atelier conventions (tier system, `<domain>/step_defs/`)

## Verification gap

I could not run cmake to validate the build because cmake isn't on the
host PATH outside the devenv shell. Structural checks done instead:

- All 30 source files copied; `find` confirms presence under expected paths
- All `#include "..."` patterns resolved by the chosen target include
  paths — local headers via `target_include_directories(reach PUBLIC src)`,
  CAF via `CAF::core/CAF::io`, Kudu via `Kudu::client`
- The user's existing CAF binaries in `asf-kudu/examples/caf/build/`
  show the static-linking path works; reach's `FindKudu.cmake` mirrors
  the path resolution used in the original CMakeLists.txt

## What the user needs to do next

1. `cd /home/rch/local/src/wxs/reach && devenv shell` (loads the
   updated devenv with cmake/ninja/just/mdbook/aeron)
2. `just build-kudu` — builds Kudu's thirdparty + client libs inside
   the submodule. Slow first time (~1–2 hours), then cached
3. `just configure && just build` — should produce all reach binaries
4. `just test` — runs the C++ ctest suite
5. `just behave` — runs BDD scenarios (currently one placeholder feature)

## Open follow-ups

- No CI yet (signals/atelier have `.github/workflows/`; reach should
  mirror)
- HOCON resolver script (`bin/resolve-config.py`) and preflight script
  (`bin/preflight.py`) are referenced in justfile but not yet written —
  copy/adapt from atelier's `bin/`
- Pre-commit hooks (clang-format) commented out in devenv.nix
- Phase3 binary segfaults by design — no automatic test gating yet, but
  worth wrapping in a BDD scenario tagged `@expected-crash` to lock in
  the architectural invariant
- `chaos_metrics.hpp` is header-only and only used by `test_event_sourcing.cpp`;
  it could move to `tests/include/` if libreach shouldn't expose it
