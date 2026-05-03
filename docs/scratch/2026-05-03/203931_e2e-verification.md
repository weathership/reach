# 2026-05-03 — full-stack E2E build and smoke-test verification

## Summary

Built the entire stack from scratch on a fresh checkout — Kudu thirdparty,
Kudu binaries, libreach, all 22 reach binaries — and exercised the
resulting cluster end-to-end. Build pipeline is sound. Kudu master shows
a real stability issue under DeleteTable workload that is worth tracking.

## Build pipeline — green

| Stage | Outcome | Notes |
|-------|---------|-------|
| Thirdparty (`build-if-necessary.sh`) | ✓ | ~30 min once toolchain pinned and CAF source in place. Output 3.6 GB at `/raid/build/reach/kudu-thirdparty-installed`. |
| Kudu (`make -j$(nproc)` debug, dynamic) | ✓ | All targets including `kudu-master`, `kudu-tserver`, `libkudu_client.so`. Output 4.8 GB at `/raid/build/reach/kudu-build`. |
| reach (`cmake --build build -j`) | ✓ | All 22 binaries + `libreach.a` link cleanly. CAF deprecation warnings only. |

### Environmental fixes required to get there

The "from-scratch verification" surfaced four real issues that needed to
be solved before the build went green. Each is now documented in the
project so the next clean build doesn't have to rediscover them.

1. **Missing autotools / build prerequisites.** The first run of
   `build-if-necessary.sh` died on `autoreconf: command not found`.
   Fixed by adding `autoconf automake gnumake gnupatch libtool flex
   perl curl unzip which lsb-release xxd gh` to `devenv.nix`.

2. **gcc 15.2 (rolling nixpkgs) breaks postgres 17.2.** Plain C now
   defaults to `-std=c23`, and PG's `c.h` carries
   `typedef unsigned char bool;` which is a C23 keyword collision.
   Pinned `cachix/devenv-nixpkgs` to `d1c30452ebecfc55185ae6d1c983c09da0c274ff`
   in `devenv.yaml` — same revision the previous successful build
   used. That gets us gcc 14.3.0 + glibc 2.40, which builds the entire
   thirdparty cleanly.

3. **CAF source not fetched by `download-thirdparty.sh`.** `vars.sh`
   defines `CAF_VERSION=1.0.1` and the build script invokes `build_caf`,
   but no download is wired in. The user's earlier asf-kudu work had
   added the source manually under `thirdparty/src/actor-framework-1.0.1`.
   For now, copied that tree into the reach submodule's source dir.
   **Follow-up**: add a proper download stanza to
   `download-thirdparty.sh` so a fresh clone doesn't need this manual
   step.

4. **Disk pressure.** Initial clean build hit `/dev/sda2` 100% full.
   Resolved by relocating heavy build outputs to `/raid/build/reach/`
   via symlinks at `components/kudu/{thirdparty/build, thirdparty/installed, build}`.
   Root partition stayed at ≥16 GB free for the rest of the build.
   Source extracts (`thirdparty/src`, ~3.5 GB) stayed under `/home`
   since they don't grow.

## Cluster verification

Stood up a single-node Kudu cluster directly from the freshly built
binaries and exercised it.

```
Master:  127.0.0.1:7051   (--time_source=system_unsync --unlock_unsafe_flags)
Tserver: 127.0.0.1:7050
```

`kudu cluster ksck` reported **OK**. Cluster started without an explicit
`fs format` step — Kudu auto-formats on first start when given empty
directories.

### Phase 1: CAF baseline ✓

```
$ ./build/examples/phases/phase1_hello_world
Actor system created successfully
Greeter actor spawned
✓ Phase 1 SUCCESS: CAF actors work with Kudu libraries
```

### Phase 2: Kudu CRUD baseline ✓

```
$ ./build/examples/phases/phase2_kudu_only --master-addrs=127.0.0.1:7051
✓ Connected to Kudu at 127.0.0.1:7051
✓ Created table: caf_phase2_test
✓ Inserted 10 rows
Scanned 10 rows
✓ Scan completed successfully
✓ Deleted table
✓ Phase 2 SUCCESS: Kudu operations work correctly
```

The full Kudu client → master/tserver path works end-to-end against the
freshly built cluster.

## Real finding: master crashes during sys.catalog flush

After phase 2's `DeleteTable` succeeded, the master crashed with SIGSEGV
during a maintenance-manager-scheduled `FlushMRSOp` against its own
sys.catalog tablet. From `kudu-master.INFO`:

```
I20260503 20:38:22.290412 ... tablet 2cb5f81e... successfully deleted
I20260503 20:38:29.096664 ... maintenance_manager.cc:419] P ...:
   Scheduling FlushMRSOp(00000000000000000000000000000000): perf score=0.033345
[SIGSEGV — exit 139]
```

This is exactly the MemRowSet flush crash pattern documented in
`components/kudu/docs/scratch/2025-11-27/02_memrowset_fix_applied.md`.
That doc reports the issue fixed in commit `e39419c48 [tablet] Fix
MemRowSet lifecycle issue in compaction/flush`. The fix is present in
the submodule (we built that commit), but the crash still reproduces in
this debug build under `DeleteTable` followed by sys.catalog flush.

**Hypothesis**: the original fix addressed one code path
(`MemRowSetCompactionInput`), but the master's own sys.catalog flush
goes through a different lifecycle path that needs an analogous
shared-ownership fix. Worth a closer look — the previous fix was
discovered through chaos testing of the user-data path, and the master
metadata path may not have been exercised under the same load.

**Operational impact**: the crash happens *after* the user-visible
operation succeeds. Phase 2 completed cleanly; the master died in the
background flush. For our use case (event-sourced equipment telemetry,
mostly insert-heavy with occasional schema changes), this would
manifest as a master crash some seconds after table-delete operations.

**Reach-level mitigation**: reach itself doesn't routinely delete
tables — `equipment_events` and `equipment_snapshots` are long-lived.
The crash path requires DeleteTable + sys.catalog FlushMRSOp, which is
not on the steady-state hot path.

## What was not exercised

- **Aeron media driver + `kudu_service_simple` + `test_event_sourcing`
  full-pipeline run.** Blocked partly by needing to invoke the binary
  inside the devenv shell (where `aeronmd` is on PATH) and partly by
  prioritising capture of the master-stability finding while the
  evidence was fresh. Worth a separate follow-up.

- **`ctest` suite.** Not run end-to-end; some tests likely require the
  cluster + Aeron, which fold into the same follow-up as above.

- **Release build.** This was a debug build. The user's previous
  successful work was a static-linked release build. Worth retrying
  the master-stability scenario under release to see if the crash is
  debug-only.

## Reproduction

```bash
cd /home/rch/local/src/wxs/reach
direnv allow
just build-kudu                                   # if not done

KUDU_BIN=/raid/build/reach/kudu-build/debug/bin
mkdir -p /raid/build/reach/kudu-data/{master,tserver}/{data,wal} \
         /raid/build/reach/kudu-data/logs

$KUDU_BIN/kudu-master \
  --fs_wal_dir=/raid/build/reach/kudu-data/master/wal \
  --fs_data_dirs=/raid/build/reach/kudu-data/master/data \
  --log_dir=/raid/build/reach/kudu-data/logs \
  --rpc_bind_addresses=127.0.0.1:7051 --webserver_port=8051 \
  --master_addresses=127.0.0.1:7051 \
  --time_source=system_unsync --unlock_unsafe_flags &

$KUDU_BIN/kudu-tserver \
  --fs_wal_dir=/raid/build/reach/kudu-data/tserver/wal \
  --fs_data_dirs=/raid/build/reach/kudu-data/tserver/data \
  --log_dir=/raid/build/reach/kudu-data/logs \
  --rpc_bind_addresses=127.0.0.1:7050 --webserver_port=8050 \
  --tserver_master_addrs=127.0.0.1:7051 \
  --time_source=system_unsync --unlock_unsafe_flags &

./build/examples/phases/phase1_hello_world
./build/examples/phases/phase2_kudu_only --master-addrs=127.0.0.1:7051
# wait ~10s, then check the master is still alive — it won't be
```

## Status

- E2E build chain: ✅ verified
- Kudu cluster bring-up: ✅ verified
- CAF + Kudu baseline integration: ✅ verified
- Master post-DeleteTable stability: ❌ **regression confirmed** —
  needs separate investigation of the sys.catalog flush path
- Aeron + reach actor full pipeline: ⏸ deferred to follow-up
