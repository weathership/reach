# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

reach — event-sourced actor system combining **CAF** (C++ Actor
Framework) for in-process actors, **Aeron IPC** for sub-microsecond
inter-process messaging, and **Apache Kudu** for columnar persistence.
Apache 2.0.

Manufacturing telemetry is the design target that shaped the
requirements (latency budget, audit-trail, continuous operation), but
the primitives are general — anywhere durable event sourcing meets
many concurrent actors over ultra-low-latency IPC. Observability
pipelines, real-time analytics, sensor networks, simulation harnesses
all fit.

The architecture is multi-process by design. Actor work happens in one
process; Kudu persistence in another; Aeron's shared-memory transport
(≈0.25μs RTT) is the bus between them. Each subsystem keeps its full
threading model and fault domain to itself — that is the shape we
want, not a workaround. `examples/phases/` preserves the exploratory
binaries that informed the design; treat them as historical
documentation, not API surface.

## Repository layout

| Path | Contents |
|------|----------|
| `components/kudu/` | submodule pinning `git@github.com:rch/asf-kudu.git` (rch fork on `rch/devenv`) — Kudu plus our CAF/Aeron-friendly fixes. We carry the patches and contribute upstream. |
| `src/` | `libreach`: event sourcing primitives (`event_sourcing.{cpp,hpp}`, `equipment_health_actor.*`, `recovery_coordinator.*`), Aeron bridge (`aeron_ipc_bridge.*`), header-only `chaos_metrics.hpp`. Flat layout — all headers reachable via `target_include_directories(reach PUBLIC src/)`. |
| `apps/` | Production binaries: `kudu_service_simple`, `caf_aeron_{service,client}`, `caf_event_coordinator`, `manufacturing_event_generator`. Each links `reach::reach`. |
| `examples/caf-stdlib/` | Upstream CAF examples (request, fan-out, distributed calc) — useful CAF-only smoke tests. |
| `examples/aeron-stdlib/` | Plain Aeron pub/sub primitives — sanity-check `aeronmd` before bringing the rest of the stack online. |
| `examples/phases/` | Historical record of the architectural-validation progression (`phase1_hello_world` → `phase4_*`). **Phase 3 segfaults by design** — kept as evidence. |
| `tests/` | C++ tests run via `ctest`. Currently ad-hoc, not gtest. |
| `features/` | Behave BDD scenarios — operator/workflow level. Tier system: `@tier-0` always runs, `@tier-1` adds full-stack, `@slow` for heavy benchmarks. |
| `cmake/` | `FindKudu.cmake`, `FindAeron.cmake`, `FindCAF.cmake`. |
| `config/base.conf` | HOCON, single source of truth. Materialize with `just resolve-config`. |
| `docs/current/` | mdbook (architecture, evaluation, roadmap). |
| `docs/scratch/<iso-date>/` | Daily work notes; filenames prefixed `HHMMss_`. |
| `docs/archive/2026Q<N>/` | Quarterly archive of stale notes/docs. |

## Build commands

The submodule needs to be built first — Kudu provides both the client
libraries and (via its `thirdparty/`) the CAF install reach links
against.

```bash
just build-kudu              # one-time, ~1–2 hours first run
just configure               # cmake -B build -S .
just build                   # cmake --build build
just test                    # ctest
just behave                  # BDD scenarios (tier-0 + tier-1, ~@slow)
just docs-serve              # mdbook live preview at docs/current/
```

To build a single target: `cmake --build build --target <name>`.
Common targets: `kudu_service_simple`, `manufacturing_event_generator`,
`test_event_sourcing`, `caf_aeron_service`.

## Important architectural invariants

**Process isolation is the design.** Any change that pulls Kudu
client code into the same process as CAF actors (other than Aeron
publishers/subscribers) breaks the architectural contract — actor
compute and persistence I/O scale independently, fail independently,
and stay out of each other's threading model. Use the Aeron IPC bridge
(`src/aeron_ipc_bridge.*`) when crossing the boundary.

**Event sourcing is deterministic.** `Apply(event)` must be a pure
function over current state. Snapshots are zero-cost (copy-on-write,
serialized off the actor's hot path) and must remain so — `event_sourcing.cpp`
cleanly separates state mutation from persistence.

**Recovery is parallel.** `recovery_coordinator.cpp` fans out queries
to the Kudu service over Aeron and replays per-entity. Sequential
replay is a perf regression — current bench is ~4,347 entities/sec.

**Static-linking compile flag.** `add_compile_definitions(_GLIBCXX_GTHREAD_USE_WEAK=0)`
in the top-level CMakeLists is a precautionary flag carried over from
the original CAF/Kudu static-link work. Leave it in place unless
you're deliberately revisiting the linking story — and rebuild fully
after any change.

## Submodule discipline

Reach has one submodule today (`components/kudu`) but the project is
structured to grow that list — atlas, ranger, etc. will likely follow
the signals model. Conventions:

- Submodule branches track the rch fork on a project-specific branch
  (e.g. `rch/devenv` for asf-kudu). When changes stabilize, contribute
  upstream and rebase the branch.
- `just sync-kudu` updates the submodule to its tracked branch's
  current tip — review the diff before committing the new pin.
- The submodule's own build (`just build-kudu`) is idempotent and
  cached; running it after a sync is normal.

## Configuration pattern

HOCON (`config/base.conf`) captures env vars via `${?VAR}`
substitution. No C++ or Python code reads `os.environ` directly for
config values. Precedence: CLI args > env vars > base.conf defaults.
Workflow: `just resolve-config` → `just preflight` → `just up`.

## BDD conventions

Mirrors atelier's behave layout:

- Step definitions live in `features/<domain>/step_defs/` (not
  `features/steps/`) to avoid auto-discovery conflicts. Re-exported
  via `features/steps/__init__.py`.
- **Never name a `features/` subdirectory after a stdlib module** (e.g.
  `platform`, `io`).
- Tier tag → env-var gating in `features/environment.py`. `REACH_BDD_TIER=0`
  by default; CI runs tier-1.
- `@needs-build` skips when `build/` is missing, so a fresh clone
  doesn't fail tier-0 noisily.

Run a single feature: `uv run behave features/event_sourcing/event_replay.feature`.

## Documentation

mdbook at `docs/current/`. Source: `docs/current/src/`. Build with
`just docs-build`, live-serve with `just docs-serve`. The original
1004-line research-paper README from `asf-kudu/examples/caf/` was
split along its natural section boundaries — see `docs/current/src/SUMMARY.md`
for the chapter map.

Daily work notes go in `docs/scratch/$(date --iso-8601)/` with
filenames prefixed `HHMMss_`. Quarterly cleanup moves stale notes to
`docs/archive/2026Q<N>/`.

## Known gotchas

- `aeronmd` must be running before any Aeron-using binary. `devenv up`
  starts it; otherwise launch manually and clean `/dev/shm/aeron-$USER`
  on a stale socket.
- The Kudu submodule's `build/latest` symlink doesn't exist on a fresh
  clone — `just build-kudu` creates `build/debug` and the symlink.
- Static vs dynamic linking is auto-detected by `FindKudu.cmake` based
  on which `libkudu_client.{so,a}` is present. Debug builds default to
  shared, release to static. Mixing modes between Kudu and reach
  builds will fail to link.
