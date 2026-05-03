# Introduction

Reach is an event-sourced actor system. It uses the **C++ Actor
Framework (CAF)** to model entities as actors, **Aeron IPC** to carry
events across a process boundary at sub-microsecond latency, and
**Apache Kudu** for durable, columnar persistence of those events.

The system is general-purpose — anywhere durable event sourcing meets
many concurrent actors over ultra-low-latency IPC, the shape fits.
The canonical use case driving the design is manufacturing telemetry:
the requirements found in lights-out facilities (continuous operation,
predictable tail latency, audit-grade records of every state
transition) shaped the architectural decisions, and the documentation
keeps that lens for concreteness.

A typical deployment recovers 100 entities in ≈23 ms (≈4,347
entities/sec) and sustains continuous telemetry generation across a
realistic mix of equipment profiles.

## What this documentation covers

- **Architecture** — process separation, the event-sourcing model, and
  the implementation patterns that fall out of those decisions
- **Evaluation** — recovery and throughput results, the manufacturing
  simulation we use to drive the system, and the process dependency
  graph
- **Operations** — how to build, how to wire the system together
  through `devenv` and `just`, and what to expect at runtime
- **Roadmap** — five tracks of forward-looking work: complex event
  processing, attribute-based encryption, ML integration, fully
  homomorphic encryption for privacy-preserving analytics, and a
  hierarchical-storage foreign data wrapper

## Production requirements that shaped the design

Lights-out manufacturing facilities operate continuously with minimal
human intervention. The architecture has to:

1. **Isolate faults** so a crash in any subsystem does not propagate
2. **Keep IPC predictable** with battle-tested transport, not
   experimental machinery
3. **Bound tail latency** at the sub-millisecond level
4. **Keep schedulers independent** so actor work and storage I/O do
   not contend for resources

These requirements rule a lot of designs out. They rule the
process-separated, Aeron-mediated shape we ship in.

## Event sourcing and Industry 4.0

In lights-out manufacturing environments, equipment operates
autonomously. Event sourcing gives us:

1. **Audit trails** — complete history of equipment state transitions
2. **Reproducibility** — deterministic replay for debugging and
   analysis
3. **Temporal queries** — historical state reconstruction at
   arbitrary timestamps
4. **Scalability** — append-only writes enable horizontal scaling
