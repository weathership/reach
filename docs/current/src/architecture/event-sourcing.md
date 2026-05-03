### 4.2 Event Sourcing Model

Our implementation follows the Command Query Responsibility Segregation (CQRS) pattern with event sourcing.

```mermaid
sequenceDiagram
    participant Sim as Equipment Simulator
    participant EHA as Equipment Health Actor
    participant St as Actor State
    participant AB as Aeron Bridge
    participant KS as Kudu Service

    Sim->>EHA: ReportTelemetry(vibration, temp, ...)
    EHA->>EHA: Validate command
    EHA->>St: Create TelemetryReported event
    St->>St: Increment sequence number
    EHA->>St: Apply event (update FSM)
    EHA->>AB: Persist event (async)
    AB->>KS: Write to equipment_events table
    EHA-->>Sim: ACK (optimistic)

    Note over EHA,St: State updated immediately<br/>Persistence happens asynchronously
```

**Determinism**: The same sequence of events always produces the same final state, enabling reliable replay and recovery.

### 4.3 Equipment Health Finite State Machine

Equipment actors model real-world manufacturing equipment with realistic state transitions.

```mermaid
stateDiagram-v2
    [*] --> HEALTHY

    HEALTHY --> DEGRADING: Vibration > 10mm/s
    HEALTHY --> MAINTENANCE: Tool wear > 2mm

    DEGRADING --> CRITICAL: Vibration > 15mm/s
    DEGRADING --> MAINTENANCE: Degradation > 80%
    DEGRADING --> HEALTHY: Vibration normalized

    CRITICAL --> FAILED: Equipment crash
    CRITICAL --> MAINTENANCE: Emergency shutdown

    FAILED --> CALIBRATING: Repair complete

    MAINTENANCE --> CALIBRATING: Work complete

    CALIBRATING --> HEALTHY: Calibration OK

    HEALTHY --> [*]: Decommissioned
```

**State Transitions**:
- **HEALTHY**: Normal operation, standard telemetry rates
- **DEGRADING**: Elevated vibration or wear detected, increased monitoring
- **CRITICAL**: Dangerous operating conditions, shutdown imminent
- **FAILED**: Equipment malfunction, requires repair
- **MAINTENANCE**: Scheduled or unscheduled maintenance in progress
- **CALIBRATING**: Post-maintenance calibration and validation

