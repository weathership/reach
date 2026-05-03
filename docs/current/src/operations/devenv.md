### 8.2 Running with devenv

The complete system is integrated with `devenv` for reproducible development environments.

```bash
# Enable CAF examples
export ENABLE_CAF_EXAMPLE=true
export ENABLE_MANUFACTURING_SIM=true

# Start all processes
devenv up

# Monitor specific processes
devenv up caf-example
devenv up manufacturing-sim

# Monitor resource usage
top -p $(pgrep -d',' test_event_sourcing manufacturing_event_generator)
```

