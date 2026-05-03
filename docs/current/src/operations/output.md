### 8.3 Process Output

Each process provides structured logging for monitoring and debugging:

```
aeron-driver  | Starting Aeron Media Driver...
aeron-driver  | IPC Channel: aeron:ipc
aeron-driver  | Shared Memory: /dev/shm/aeron-<user>

kudu-service  | Waiting for Kudu cluster to be ready...
kudu-service  | Kudu master is listening on port 8764
kudu-service  | Aeron media driver is ready
kudu-service  | Connected to Kudu at 127.0.0.1:8764

caf-example   | Aeron media driver is ready
caf-example   | EVENT SOURCING RECOVERY TEST
caf-example   | Entities: 100, Parallel: 10
caf-example   | Recovery complete: 23ms (4,347 entities/sec)

manufacturing-sim | Aeron media driver is ready
manufacturing-sim | MANUFACTURING FACILITY SIMULATOR
manufacturing-sim | 25 machines, 5 equipment types
manufacturing-sim | Telemetry generation active (140 events/sec)
```

