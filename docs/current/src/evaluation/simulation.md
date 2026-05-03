## 7. Manufacturing Facility Simulation

### 7.1 Equipment Profiles

Each equipment type models realistic operating characteristics derived from industrial specifications.

**CNC Mill Profile**:
```cpp
EquipmentProfile{
    type: CNC_MILL,
    prefix: "cnc-mill-",
    vibration_mean: 6.5,      // mm/s
    vibration_stddev: 1.2,
    temperature_mean: 55.0,   // Celsius
    temperature_stddev: 8.0,
    current_mean: 15.0,       // Amperes
    current_stddev: 2.5,
    tool_wear_rate: 0.08,     // mm per 1000 cycles
    tool_wear_limit: 2.0,     // mm
    degradation_rate: 0.005,  // 0.5% per 1000 cycles
    degradation_threshold: 100000,
    telemetry_hz: 10.0
}
```

### 7.2 Realistic Degradation Model

Equipment degradation follows a probabilistic model with cumulative effects:

```cpp
// Cycle-based degradation check
if (total_cycles % 1000 == 0 && !degradation_detected) {
    float roll = uniform_random(0.0, 1.0);
    if (roll < profile.degradation_probability) {
        degradation_pct = 30.0 + uniform_random(0, 40);  // 30-70%

        // Amplify vibration and temperature
        vibration *= (1.0 + degradation_pct / 50.0);
        temperature *= (1.0 + degradation_pct / 100.0);
    }
}
```

**Observable Effects**:
- Vibration amplitude increases proportionally to degradation
- Temperature elevation indicates bearing wear or lubrication failure
- Tool wear accumulates linearly with cycle count
- State transitions trigger maintenance workflows

