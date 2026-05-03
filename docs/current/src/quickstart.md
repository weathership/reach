# Quick Start

Reach depends on the `asf-kudu` submodule for both Kudu client libraries
and the CAF install (built from Kudu's `thirdparty/`). Aeron must be
provided by the host (devenv handles this for local development).

## First-time setup

```bash
git clone --recursive git@github.com:rch/reach.git
cd reach

# Build Kudu's thirdparty (slow first time — caches afterwards).
cd components/kudu/thirdparty && ./build-if-necessary.sh && cd ../..

# Build the Kudu client libraries (debug build, dynamic linking).
mkdir -p build/debug && cd build/debug
cmake ../.. && make -j$(nproc) kudu_client kudu_common kudu_util
cd ../../..
```

## Build reach

```bash
cmake -B build -S .
cmake --build build -j$(nproc)
```

## Run a smoke test

The simplest end-to-end loop exercises the Aeron + event-sourcing path
without needing a Kudu cluster:

```bash
# In one terminal: start the Aeron media driver
aeronmd

# In another: run the event sourcing recovery test
./build/tests/test_event_sourcing
```

Add a Kudu cluster (e.g. via `devenv up` once configured) to exercise
`kudu_service_simple`.

## Common tasks via `just`

```bash
just configure          # cmake configure
just build              # cmake --build
just test               # ctest
just behave             # BDD scenarios (tier-0 + tier-1)
just docs-serve         # mdbook live preview
```
