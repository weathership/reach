## 6. Experimental Evaluation

### 6.1 Recovery Performance

**Test Configuration**:
- Entities: 100 manufacturing equipment instances
- Events per entity: 20 (mixed telemetry and maintenance events)
- Parallel recovery limit: 10 concurrent recoveries
- Hardware: Standard development workstation

**Results**:

| Metric | Value |
|--------|-------|
| Total entities | 100 |
| Total events replayed | 2,000 |
| Total recovery time | 23 ms |
| Throughput | 4,347 entities/sec |
| Minimum recovery time | 2 ms |
| Average recovery time | 2 ms |
| Maximum recovery time | 2 ms |

**Extrapolation**:
- 10,000 entities: 10,000 / 4,347 = 2.3 seconds
- Target (< 1 second): Achievable with increased parallelism (50-100 concurrent recoveries)

### 6.2 Telemetry Throughput

**Equipment Profiles**:

| Equipment Type | Telemetry Frequency | Instances | Events/Second |
|----------------|---------------------|-----------|---------------|
| CNC Mill | 10 Hz | 5 | 50 |
| CNC Lathe | 10 Hz | 5 | 50 |
| Robotic Welder | 5 Hz | 5 | 25 |
| Assembly Station | 2 Hz | 5 | 10 |
| Inspection Cell | 1 Hz | 5 | 5 |
| **Total** | - | **25** | **140** |

**Scaling**:
- 100 equipment instances: 560 events/second
- 1,000 equipment instances: 5,600 events/second
- 10,000 equipment instances: 56,000 events/second

### 6.3 Process Dependency Graph

The system manages five concurrent processes with explicit dependency ordering.

```mermaid
graph LR
    A[aeron-driver<br/>No dependencies] --> B[kudu-service<br/>Depends: Kudu + Aeron]
    A --> C[caf-example<br/>Depends: Aeron]
    A --> D[manufacturing-sim<br/>Depends: Aeron]

    K[kudu-cluster<br/>No dependencies] --> B

    style A fill:#e1f5ff
    style K fill:#e1f5ff
    style B fill:#fff4e1
    style C fill:#f0e1ff
    style D fill:#f0e1ff
```

**Startup Sequence**:

```mermaid
sequenceDiagram
    participant A as aeron-driver
    participant K as kudu-cluster
    participant KS as kudu-service
    participant C as caf-example
    participant M as manufacturing-sim

    Note over A: Clean /dev/shm/aeron-*
    A->>A: Start aeronmd
    A->>A: Create cnc.dat control file

    par Independent startup
        K->>K: Start master (port 8764)
        K->>K: Start 3 tablet servers
    end

    KS->>K: Wait for port 8764 (60s timeout)
    K-->>KS: Master ready
    KS->>A: Wait for cnc.dat (30s timeout)
    A-->>KS: Aeron ready
    KS->>KS: Connect to Kudu cluster
    KS->>KS: Start Aeron IPC server

    par CAF processes
        C->>A: Wait for cnc.dat (30s timeout)
        A-->>C: Aeron ready
        C->>C: Run event sourcing test

        M->>A: Wait for cnc.dat (30s timeout)
        A-->>M: Aeron ready
        M->>M: Run manufacturing simulation
    end
```

