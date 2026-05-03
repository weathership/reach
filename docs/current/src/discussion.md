## 9. Discussion

### 9.1 Architectural Rationale

**Process Separation as a Production Pattern**:

Process separation is a well-established architectural pattern for production systems, particularly in high-reliability domains (telecommunications, financial services, aerospace). Our design follows this pattern intentionally, not as a workaround, but as a deliberate choice for:

| Design Goal | Process Separation Benefits |
|-------------|---------------------------|
| **Fault Isolation** | Actor system crashes do not affect persistence layer; storage failures do not crash actor system |
| **Independent Scaling** | Actor processes and storage processes can scale independently based on workload |
| **Resource Independence** | Actor scheduling and I/O operations do not contend for CPU/memory |
| **Upgrade Flexibility** | CAF and Kudu can be upgraded independently without coordinated releases |
| **Observable Boundaries** | Clear IPC boundaries enable precise latency measurement and SLA enforcement |

**Comparison with Monolithic Integration**:

| Aspect | Monolithic (Single Process) | Multi-Process (Aeron IPC) |
|--------|---------------------------|--------------------------|
| Fault Blast Radius | Entire system | Isolated subsystems |
| Threading Model | Shared, potential conflicts | Independent per process |
| Performance Monitoring | Internal profiling only | IPC provides natural instrumentation points |
| Production Stability | Sensitive to library interactions | Each process independently stable |
| Latency (p50) | ~10 ns (function call) | ~0.25 μs (Aeron IPC) |
| Latency (p99) | Unpredictable (GC, locks) | Deterministic (lockless queues) |

**Conclusion**: For continuous manufacturing operations requiring five-nines availability, process separation provides superior fault isolation and operational flexibility. The 250-nanosecond IPC overhead is negligible compared to the millisecond-scale event persistence latency.

**Aeron vs. Alternatives**:

| IPC Mechanism | Latency | Throughput | Reliability |
|---------------|---------|------------|-------------|
| Unix sockets | ~10 μs | Moderate | High |
| Named pipes | ~15 μs | Low | High |
| Shared memory (raw) | ~0.1 μs | Very High | Manual |
| Aeron IPC | ~0.25 μs | Very High | Built-in |

**Conclusion**: Aeron provides near-optimal latency with production-grade reliability and backpressure handling.

### 9.2 Limitations

1. **Snapshot Consistency**: Snapshots are eventually consistent. Race between event application and snapshot serialization may result in snapshots representing intermediate states. Mitigation: Use sequence numbers to detect and correct inconsistencies during recovery.

2. **Clock Synchronization**: Timestamps use local system time. In distributed deployments, clock skew may affect event ordering across equipment. Mitigation: Use logical clocks (Lamport or vector clocks) for causality tracking.

3. **Storage Growth**: Event streams grow unbounded. Long-running systems require compaction or archival strategies. Future work: Implement automatic compaction based on snapshot coverage.

