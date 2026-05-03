# reach

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Event-sourced actor system for distributed manufacturing telemetry,
combining the **C++ Actor Framework (CAF)** for in-process actors,
**Aeron IPC** for sub-microsecond inter-process messaging, and
**Apache Kudu** for low-latency columnar persistence.

Reach is part of the [weathership.org](https://weathership.org)
portfolio of open-source manufacturing-IT tools, and started life as a
research example inside our [asf-kudu](https://github.com/rch/asf-kudu)
fork. As the CAF/Aeron layer matured beyond what made sense as an
"example" inside Kudu's own tree, we promoted it into its own project
with Kudu as a submodule dependency.

## Why process separation

Direct in-process integration of CAF and Kudu suffers thread-local
storage conflicts that surface as crashes in `KuduSchema` destructors
invoked from actor thread contexts. The repository preserves the
empirical evidence (`examples/phases/phase3_actor_kudu.cc` segfaults by
design) and the architectural response: actor work happens in one
process, Kudu persistence in another, with Aeron's shared-memory
transport (≈0.25μs RTT) bridging them.

Result: fault isolation between subsystems, deterministic latency,
and parallel recovery of 100 equipment entities in 23 ms (≈4,347
entities/sec).

## Repository layout

```
reach/
├── components/kudu/   # asf-kudu submodule (rch fork — CAF/Aeron-friendly fixes)
├── src/               # libreach: event sourcing + Aeron bridge + chaos metrics
├── apps/              # production binaries (kudu_service_simple, caf_aeron_*, …)
├── examples/
│   ├── caf-stdlib/    # upstream CAF examples (smoke tests for CAF alone)
│   ├── aeron-stdlib/  # plain Aeron pub/sub primitives
│   └── phases/        # historical phase-progression record (phase3 crashes by design)
├── tests/             # C++ unit/integration tests
├── features/          # behave BDD scenarios — operator/workflow level
├── config/            # HOCON config (single source of truth)
├── docs/current/      # mdbook documentation (architecture, evaluation, roadmap)
└── docs/scratch/      # daily work notes (docs/scratch/<iso-date>/)
```

## Quick start

Reach uses [devenv](https://devenv.sh/) (Nix-based) and
[direnv](https://direnv.net/) for reproducible builds. The submodule
pins our fork (`rch/asf-kudu`) on branch `rch/devenv`, which carries
CAF/Aeron-related stability fixes not yet landed upstream.

```bash
git clone --recursive git@github.com:weathership/oss-reach.git reach
cd reach
direnv allow                                    # picks up devenv shell

# One-time: build Kudu's thirdparty + client libs inside the submodule.
just build-kudu                                 # ~30–60 min once thirdparty is cached

# Build reach.
just configure && just build

# Smoke test (requires aeron-driver running; `devenv up` or `aeronmd &`).
./build/tests/test_event_sourcing
```

Full task list:

```bash
just configure            # cmake -B build -S .
just build                # cmake --build build
just test                 # ctest
just behave               # BDD scenarios (tier-0 + tier-1)
just docs-serve           # mdbook live preview
just sync-kudu            # update submodule to its tracked branch's tip
```

## Architecture invariants

- **Process isolation is non-negotiable.** Anything that drags Kudu
  client code into a CAF actor process is a regression.
- **Event sourcing is deterministic.** `Apply(event)` must be a pure
  function of current state.
- **Recovery is parallel.** `recovery_coordinator` fans out per-entity
  replay over Aeron — sequential replay is a perf regression.

See [`CLAUDE.md`](CLAUDE.md) for the full set of contributor norms and
gotchas.

## Documentation

The full architecture / evaluation / roadmap lives in the mdbook at
`docs/current/`. Build with `just docs-build` or serve with
`just docs-serve`.

Notable chapters:

- `architecture/process-isolation.md` — why CAF + Kudu in one process
  crashes, and how Aeron IPC sidesteps it
- `architecture/event-sourcing.md` — CQRS model, snapshots, and replay
- `evaluation/results.md` — recovery throughput, telemetry rates,
  process dependency graph
- `roadmap/` — CEP via RxCpp, attribute-based encryption, ML
  integration, FHE for privacy-preserving process analytics,
  hierarchical-storage FDW

## Status

Early — the architecture has been validated end-to-end (see
`docs/current/src/architecture/process-isolation.md` for the
phase-by-phase record), and the build is green on Linux against
nixpkgs-rolling. The BDD harness, CI, and CAF-mail-API migration are
on the near-term punch-list.

## License

Apache 2.0 — see [LICENSE](LICENSE).
