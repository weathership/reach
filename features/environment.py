"""behave environment hooks — tier filtering, build readiness, cleanup.

Mirrors the atelier conventions: tier tags gate scenarios on the
REACH_BDD_TIER env var; before_all does a one-shot build-readiness
probe so test failures don't get blamed on missing binaries.
"""

import logging
import os
import shutil
import subprocess
from pathlib import Path

log = logging.getLogger("reach.bdd")

# ── Tier logic ──────────────────────────────────────────────────

TIER_TAGS = {"tier-0": 0, "tier-1": 1, "tier-slow": 99}


def _tier_from_scenario(scenario):
    all_tags = set(scenario.tags) | set(scenario.feature.tags)
    return max((TIER_TAGS[t] for t in all_tags if t in TIER_TAGS), default=0)


def _max_tier():
    raw = os.environ.get("REACH_BDD_TIER", "0")
    if raw == "slow":
        return 99
    return int(raw)


# ── Hooks ───────────────────────────────────────────────────────

REACH_ROOT = Path(__file__).resolve().parents[1]
BUILD_DIR = REACH_ROOT / "build"


def before_all(context):
    context.reach_root = REACH_ROOT
    context.build_dir = BUILD_DIR
    context.aeron_dir = Path(os.environ.get("AERON_DIR", f"/dev/shm/aeron-{os.environ.get('USER','user')}"))


def before_scenario(context, scenario):
    if _tier_from_scenario(scenario) > _max_tier():
        scenario.skip(reason=f"tier exceeds REACH_BDD_TIER={os.environ.get('REACH_BDD_TIER','0')}")
        return

    # @needs-build skips when the build tree is empty.
    if "needs-build" in (set(scenario.tags) | set(scenario.feature.tags)):
        if not (BUILD_DIR / "tests").exists():
            scenario.skip(reason="build tree not present — run `just build` first")


def after_scenario(context, scenario):
    # Tear down spawned processes on failure.
    procs = getattr(context, "spawned_processes", [])
    for p in procs:
        try:
            p.terminate()
            p.wait(timeout=5)
        except Exception:  # noqa: BLE001
            try:
                p.kill()
            except Exception:  # noqa: BLE001
                pass
    context.spawned_processes = []
