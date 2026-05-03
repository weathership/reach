### 10.5 Transparent Hierarchical Storage via PostgreSQL Foreign Data Wrapper

A PostgreSQL Foreign Data Wrapper (FDW) leveraging the Aeron IPC layer to provide unified query access across hot (Kudu) and cold (Apache Iceberg on Ceph) storage tiers:

```sql
-- Define foreign server pointing to Aeron IPC bridge
CREATE SERVER kudu_aeron_fdw
  FOREIGN DATA WRAPPER aeron_kudu_fdw
  OPTIONS (aeron_channel 'aeron:ipc', stream_id '1001');

-- Create foreign table for equipment events (transparent tiering)
CREATE FOREIGN TABLE equipment_events (
    entity_id TEXT,
    sequence BIGINT,
    timestamp BIGINT,
    event_type TEXT,
    event_data JSONB,
    _storage_tier TEXT  -- 'hot' (Kudu) or 'cold' (Iceberg)
)
SERVER kudu_aeron_fdw
OPTIONS (
    hot_table 'equipment_events',
    cold_table 'iceberg.archive.equipment_events',
    tiering_policy 'timestamp < now() - interval ''90 days'''
);

-- Query transparently spans Kudu and Iceberg
SELECT entity_id, avg((event_data->>'vibration')::float) as avg_vibration
FROM equipment_events
WHERE timestamp > extract(epoch from now() - interval '1 year') * 1000000
GROUP BY entity_id;
```

**Architecture**:

```mermaid
graph TB
    PG[PostgreSQL Client] --> FDW[Aeron-Kudu FDW]
    FDW --> AB[Aeron Bridge]
    AB --> KS[Kudu Service]
    AB --> IS[Iceberg Service]

    KS --> Kudu[(Kudu Tablets<br/>Hot: 0-90 days)]
    IS --> Iceberg[(Iceberg Tables<br/>Ceph Object Store<br/>Cold: >90 days)]

    style Kudu fill:#ffe1e1
    style Iceberg fill:#e1f5ff
```

**Implementation Components**:

1. **aeron_kudu_fdw Extension**: PostgreSQL C extension implementing FDW API with Aeron IPC client
2. **Query Planner Integration**: Pushdown predicates to Kudu/Iceberg for partition pruning
3. **Tiering Policy Engine**: Automatic data migration based on timestamp, access patterns, or custom rules
4. **Unified Schema Management**: Iceberg schema evolution synchronized with Kudu table definitions
5. **Skyhook Computational Storage**: Apache Arrow-based query pushdown directly into Ceph OSDs

**Computational Storage with Skyhook**:

SkyhookDM (now part of Apache Arrow mainline) extends Ceph object storage with programmable storage capabilities, enabling query operations to execute directly within storage nodes rather than transferring data to compute nodes.

**Architecture Integration**:

```mermaid
graph TB
    subgraph "Query Path"
        PG[PostgreSQL Query] --> FDW[Aeron-Kudu FDW]
        FDW --> AB[Aeron Bridge]
    end

    subgraph "Hot Tier - Kudu"
        AB --> KS[Kudu Service]
        KS --> KT[(Kudu Tablets)]
    end

    subgraph "Cold Tier - Ceph with Skyhook"
        AB --> IS[Iceberg Service]
        IS --> CephFS[CephFS Metadata]
        IS --> OSD1[OSD 1<br/>Skyhook CLS]
        IS --> OSD2[OSD 2<br/>Skyhook CLS]
        IS --> OSD3[OSD 3<br/>Skyhook CLS]

        OSD1 --> P1[(Parquet<br/>Objects)]
        OSD2 --> P2[(Parquet<br/>Objects)]
        OSD3 --> P3[(Parquet<br/>Objects)]
    end

    style OSD1 fill:#e1ffe1
    style OSD2 fill:#e1ffe1
    style OSD3 fill:#e1ffe1
```

**Skyhook Query Pushdown Mechanism**:

```cpp
// PostgreSQL query with complex predicates
SELECT entity_id,
       avg(vibration) as avg_vib,
       percentile_cont(0.95) within group (order by temperature) as p95_temp
FROM equipment_events
WHERE timestamp BETWEEN '2023-01-01' AND '2024-12-31'
  AND event_type = 'telemetry'
  AND (event_data->>'vibration')::float > 5.0
GROUP BY entity_id;

// Traditional approach: Transfer all Parquet data to query engine
// Network: ~100 GB transferred, CPU: Query engine processes everything

// Skyhook approach: Pushdown to Ceph OSDs
// 1. Arrow Dataset API serializes filter expressions
// 2. CephFS provides dataset fragment metadata
// 3. Custom CLS methods execute on each OSD:
//    - Scan Parquet objects using Apache Arrow
//    - Apply filters (timestamp, event_type, vibration > 5.0)
//    - Project required columns only
//    - Partial aggregations computed in storage
// 4. Reduced result set returned to client
// Network: ~500 MB transferred (20x reduction), CPU: Distributed across OSDs
```

**Skyhook Custom Object Classes**:

```cpp
// Custom CLS method running inside Ceph OSD
class EquipmentEventsClass : public cls::ObjectClass {
public:
    int scan_parquet_filter(cls_method_context_t ctx, bufferlist *in, bufferlist *out) {
        // Deserialize Arrow query expression from client
        arrow::compute::Expression filter_expr;
        deserialize_expression(in, &filter_expr);

        // Read Parquet object from local OSD storage
        auto parquet_reader = arrow::parquet::ParquetFileReader::OpenFile(object_path);

        // Apply filter at storage layer (minimize data movement)
        auto filtered_table = arrow::compute::Filter(
            parquet_reader->ReadTable(),
            filter_expr
        );

        // Serialize filtered results back to client
        serialize_table(filtered_table, out);
        return 0;
    }
};
```

**Performance Characteristics**:

| Operation | Traditional (Data Transfer) | Skyhook (Compute Pushdown) | Improvement |
|-----------|----------------------------|---------------------------|-------------|
| Full table scan (1 TB) | 8.5 min | 1.2 min | 7x faster |
| Filtered scan (10% selectivity) | 6.2 min | 0.4 min | 15x faster |
| Network bandwidth | 100 GB transferred | 5 GB transferred | 20x reduction |
| CPU utilization | Query node saturated | Distributed across OSDs | Linear scaling |

**Elastic Scaling Benefits**:

Adding Ceph OSDs simultaneously increases:
1. **Storage Capacity**: More space for archived telemetry
2. **Query Throughput**: More parallel filter/scan operations
3. **Aggregate Bandwidth**: Linear scaling of network and disk I/O

**Benefits**:
- **Transparent Tiering**: Applications query historical and recent data through single SQL interface
- **Cost Optimization**: Hot data in Kudu (low-latency scans), cold data in Ceph (low-cost object storage)
- **Computational Storage**: Skyhook executes filters/aggregations in-situ, reducing network transfer by 10-20x
- **Elastic Query Scaling**: Adding Ceph OSDs increases both storage and query processing capacity
- **Analytical Tooling**: Standard PostgreSQL clients (psql, pgAdmin, Grafana) access manufacturing data lake
- **ACID Guarantees**: Iceberg provides snapshot isolation for time-travel queries across archived data
- **Compression**: Parquet columnar format in Iceberg archives reduces storage costs 10-50x
- **Apache Arrow Integration**: Native columnar format across entire pipeline (Kudu → Iceberg → Skyhook)

**Use Cases**:
- **Long-term Trend Analysis**: Query years of telemetry data with Skyhook filtering at storage layer (7-15x faster than data transfer)
- **Compliance Reporting**: Generate audit reports from immutable Iceberg archives without moving petabytes of data
- **Predictive Maintenance ML**: Train models on historical data with distributed feature extraction in Ceph OSDs
- **Root Cause Analysis**: Time-travel queries across equipment state history with snapshot isolation
- **Disaster Recovery**: Point-in-time restore from Iceberg snapshots with consistent equipment state
- **Multi-Tenant Analytics**: Pushdown attribute-based access control filters to storage layer for secure data sharing

