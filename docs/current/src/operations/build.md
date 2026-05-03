## 8. System Integration

### 8.1 Build Instructions

```bash
cd examples/caf
mkdir -p build && cd build

# Configure
cmake ..

# Build all components
make

# Or build individually
make event_sourcing                  # Core library
make test_event_sourcing             # Recovery test
make manufacturing_event_generator   # Manufacturing simulator
```

