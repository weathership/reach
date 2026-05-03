# Process Isolation

Reach runs CAF actors and Kudu persistence in separate processes,
linked over Aeron IPC. This page records why — both the design
rationale (which stands on its own merits) and the exploratory work
that informed it.

## Why separate processes

Each subsystem keeps its full threading model and fault domain to
itself:

- **CAF** is at its best running an uncontested actor scheduler.
  Tens of thousands of equipment actors dispatch cleanly and
  predictably when nothing else is competing for the dispatcher's
  attention or stalling its message loop with exogenous I/O.
- **Kudu's** client library, KRPC threadpool, and tablet-server
  cooperation were designed to operate in their own native
  environment. Running them as their own process keeps that
  environment uncontested.
- **Aeron** has spent a decade in production at the latency-sensitive
  edge of finance and aerospace. Sub-microsecond shared-memory IPC
  with bounded jitter and zero-copy on the hot path is exactly the
  shape we want between actor logic and durable persistence.

Practical consequences:

1. **Bounded blast radius** — a crash in any subsystem stays in that
   subsystem. Kudu master incidents do not take out actor state, and
   actor failures do not corrupt persistence.
2. **Independent scaling** — actor compute and persistence I/O capacity
   move in separate dimensions.
3. **Explicit contract** — every cross-process message is an Aeron
   payload that can be captured, replayed, and reasoned about.
4. **Operability** — separate processes can be observed, restarted,
   and profiled independently.

## Phase progression (historical)

The `examples/phases/` directory preserves the exploratory binaries
that informed the design. They are documentation of the journey, not
current API surface.

### Phase 1: CAF Baseline

`examples/phases/phase1_hello_world.cc` — actor system creation,
spawning, and message delivery in isolation. Establishes that the CAF
side of the stack is healthy on its own.

### Phase 2: Kudu Baseline

`examples/phases/phase2_kudu_only.cc` — complete client-side CRUD
(create table, insert, scan, delete) against a Kudu cluster, with no
CAF involvement. Establishes that the Kudu side of the stack is
healthy on its own.

### Phase 3: Direct Integration (exploratory)

`examples/phases/phase3_actor_kudu.cc` — an early attempt to drive
Kudu directly from a CAF actor's thread context. The exercise was
useful in surfacing how heavy each subsystem's threading and
ownership models are, and how much engineering would be required to
let them share a process safely. We chose not to pursue that line of
work, on the grounds set out above; the binary is preserved as part
of the historical record.

### Phase 4: Process Separation

`examples/phases/phase4_kudu_service.cc` and `phase4_caf_client*.cc`
— the first iteration of the design we ship today. Kudu persistence
runs as its own service; CAF actors talk to it across a process
boundary; Aeron carries the messages between them.

The current `apps/kudu_service_simple` and `src/aeron_ipc_bridge.*`
are the production-grade descendants of these phase 4 binaries.
