# Event-Sourced Actor System with Process Isolation for Distributed Manufacturing

## Abstract

This work presents a production-ready event sourcing architecture for Industry 4.0 manufacturing environments using process separation and Aeron IPC for inter-process communication. We adopt a multi-process design where the C++ Actor Framework (CAF) manages equipment health actors in one process, while a separate Kudu service process handles distributed persistence. This architecture provides fault isolation, eliminates process-level resource conflicts, and leverages Aeron's ultra-low-latency shared-memory transport (0.25μs RTT) for event persistence. Our implementation achieves parallel recovery of 100 entities in 23ms (4,347 entities/second) and supports continuous high-frequency telemetry generation suitable for lights-out manufacturing facilities.

## 1. Introduction

Modern manufacturing environments increasingly rely on distributed actor systems for managing equipment telemetry, state transitions, and event-driven workflows. The C++ Actor Framework (CAF) provides location transparency and fault tolerance, while Apache Kudu offers low-latency distributed storage optimized for time-series data. For production systems, architectural decisions must prioritize stability, fault isolation, and proven IPC mechanisms.

This repository documents our architectural rationale for process separation, presents incremental testing results that validate the design, and provides a complete implementation of an event-sourced manufacturing simulation suitable for profiling and benchmarking.

## 2. Background and Motivation

### 2.1 Production Requirements for Manufacturing Systems

Lights-out manufacturing facilities operate continuously with minimal human intervention, requiring:

1. **Fault Isolation**: Process crashes must not propagate across subsystems
2. **Stable IPC**: Inter-process communication must be battle-tested for production use
3. **Observable Performance**: Sub-millisecond latencies with predictable tail behavior
4. **Resource Independence**: Actor scheduling and storage I/O must not contend

### 2.2 CAF I/O Subsystem Considerations

CAF's network I/O subsystem provides broker-based abstractions for distributed communication. However, for production manufacturing systems requiring continuous operation and deterministic performance:

- The I/O module is actively evolving, with experimental transport protocols
- Thread-local storage usage in actor frameworks can introduce subtle compatibility issues
- Custom IPC solutions provide finer control over latency profiles and fault boundaries

**Design Decision**: We adopt Aeron IPC, a proven messaging system with battle-tested reliability in financial trading and aerospace applications, rather than relying on CAF's built-in I/O abstractions.

### 2.3 Industry 4.0 Context

In lights-out manufacturing environments, equipment operates autonomously with minimal human intervention. Event sourcing provides:

1. **Audit trails**: Complete history of equipment state transitions
2. **Reproducibility**: Deterministic replay for debugging and analysis
3. **Temporal queries**: Historical state reconstruction at arbitrary timestamps
4. **Scalability**: Append-only writes enable horizontal scaling

