# reach task recipes — see CLAUDE.md for context.
#
# HOCON (config/base.conf) is the single source of truth for runtime
# configuration. Materialize via `just resolve-config` before running
# binaries.

# ── Build ─────────────────────────────────────────────────────────

# Configure the CMake build tree (debug by default).
configure build_type="Debug":
    cmake -B build -S . -DCMAKE_BUILD_TYPE={{build_type}}

# Build all targets.
build:
    cmake --build build -j

# Wipe the build tree and reconfigure from scratch.
rebuild: clean configure build

clean:
    rm -rf build/

# ── Tests ─────────────────────────────────────────────────────────

# Run C++ ctest suite.
test:
    cd build && ctest --output-on-failure

# Run BDD scenarios — tier-0 + tier-1, excluding @slow. Canonical entry.
behave *ARGS:
    REACH_BDD_TIER=1 uv run behave features/ --tags="~@slow" {{ARGS}}

# Heavy scenarios (multi-process startup, recovery benchmarks).
behave-slow *ARGS:
    REACH_BDD_TIER=1 uv run behave features/ {{ARGS}}

# ── Config ────────────────────────────────────────────────────────

# Hydrate HOCON config from current environment.
resolve-config:
    uv run python bin/resolve-config.py

# Validate materialized config.
preflight:
    uv run python bin/preflight.py

# ── Documentation ─────────────────────────────────────────────────

docs-build:
    mdbook build docs/current

docs-serve:
    mdbook serve docs/current

# ── Submodules ────────────────────────────────────────────────────

# Update the kudu submodule to the latest of its tracked branch.
sync-kudu:
    git submodule update --remote components/kudu

# Build Kudu's thirdparty + client libraries (one-time, ~1–2 hours).
build-kudu:
    cd components/kudu/thirdparty && ./build-if-necessary.sh
    mkdir -p components/kudu/build/debug
    cd components/kudu/build/debug && cmake ../.. && \
        make -j kudu_client kudu_common kudu_util
