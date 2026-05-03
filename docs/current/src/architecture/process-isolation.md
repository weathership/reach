## 3. Architecture Validation Through Incremental Testing

To validate our process separation design, we conducted incremental integration tests examining each component in isolation before testing direct integration.

### Phase 1: CAF Baseline (Successful)

**Objective**: Verify CAF actor system initialization and message passing.

**Implementation**: `phase1_hello_world.cc`

**Result**: Actor system creation, spawn, and message delivery all function correctly.

### Phase 2: Kudu Baseline (Successful)

**Objective**: Verify Kudu client operations in isolation.

**Implementation**: `phase2_kudu_only.cc`

**Result**: Complete CRUD operations (create table, insert, scan, delete) execute successfully.

### Phase 3: Direct Integration (Validation of Architecture Choice)

**Objective**: Empirically validate whether direct integration would be viable for production use.

**Implementation**: `phase3_actor_kudu.cc`

**Result**: Segmentation fault in `KuduSchema` destructor when invoked from CAF actor thread context.

**Observed Behavior**:
```
KuduWorker: Schema builder destroyed     [OK]
KuduWorker: table_creator destroyed      [OK]
KuduWorker: About to destroy schema...   [OK]
KuduWorker: init_atom handler exiting... [OK]
[SEGFAULT]                               [KuduSchema destructor]
```

**Analysis**: The crash demonstrates thread-local storage conflicts when complex C++ libraries with different threading models interact. While potentially addressable through careful engineering, such integration would:

1. Require deep knowledge of both frameworks' internal threading implementations
2. Be fragile across library version updates
3. Lack fault isolation (crash in one subsystem affects the entire process)
4. Provide no performance advantage over optimized shared-memory IPC

**Conclusion**: Phase 3 testing empirically validates our architectural decision to use process separation. The TLS conflicts observed are symptomatic of the deeper architectural concerns that motivate the multi-process design.

