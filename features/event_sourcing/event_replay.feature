@tier-0 @event_sourcing
Feature: Event replay reconstructs equipment state deterministically
  Equipment Health Actors maintain in-memory FSM state derived from a
  monotonic event stream. Recovering from a snapshot + tail of events
  must yield exactly the same state as the original processing.

  Background:
    Given the aeron media driver is running
    And the kudu service is reachable

  @needs-build
  Scenario: Replay produces identical state
    Given an equipment actor "cnc-mill-01" has emitted 50 telemetry events
    And a snapshot has been persisted at sequence 25
    When the actor is replayed from that snapshot
    Then the recovered FSM state equals the original state
    And the recovered last_sequence equals 50
