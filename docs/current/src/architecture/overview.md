# System Design

Reach is a multi-process system with ultra-low-latency
inter-process communication. CAF actors run in their own process,
Kudu persistence runs in another, and Aeron's shared-memory transport
sits between them.

```mermaid
graph TB
    subgraph "CAF Actor Process"
        EHA1[Equipment Health Actor 1<br/>FSM: HEALTHY<br/>Telemetry: 10Hz]
        EHA2[Equipment Health Actor 2<br/>FSM: DEGRADING<br/>Telemetry: 10Hz]
        RC[Recovery Coordinator<br/>Parallel Recovery]
        AB_Client[Aeron Bridge<br/>IPC Client]

        EHA1 --> AB_Client
        EHA2 --> AB_Client
        RC --> AB_Client
    end

    subgraph "Kudu Service Process"
        AB_Server[Aeron Bridge<br/>IPC Server]
        KC[Kudu Client<br/>Event Persistence]

        AB_Server --> KC
    end

    subgraph "Kudu Cluster"
        Master[Master Server]
        TS1[Tablet Server 1]
        TS2[Tablet Server 2]
        TS3[Tablet Server 3]

        Master --> TS1
        Master --> TS2
        Master --> TS3
    end

    AB_Client <-->|Aeron IPC<br/>0.25μs RTT| AB_Server
    KC <-->|KRPC| Master
```

**Key Properties**:

1. **Isolation**: CAF and Kudu execute in separate processes with independent address spaces
2. **Low Latency**: Aeron provides shared-memory IPC with sub-microsecond round-trip times
3. **Asynchronous**: Event persistence does not block actor message processing
4. **Scalable**: Both processes can scale independently

