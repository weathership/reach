# Production binaries. Each app links libreach + the relevant transports.

# Kudu service: receives events over Aeron IPC, persists to Kudu.
if(HAVE_AERON)
  add_executable(kudu_service_simple kudu_service_simple.cpp)
  target_link_libraries(kudu_service_simple PRIVATE
    reach::reach Aeron::client Kudu::client)

  # CAF + Aeron service/client pair.
  add_executable(caf_aeron_service caf_aeron_service.cpp)
  target_link_libraries(caf_aeron_service PRIVATE
    reach::reach CAF::core Aeron::client)

  add_executable(caf_aeron_client caf_aeron_client.cpp)
  target_link_libraries(caf_aeron_client PRIVATE
    reach::reach CAF::core Aeron::client)

  # Event coordinator (CAF + Aeron, no Kudu).
  add_executable(caf_event_coordinator caf_event_coordinator.cpp)
  target_link_libraries(caf_event_coordinator PRIVATE
    reach::reach CAF::core Aeron::client)

  # Continuous manufacturing event simulator.
  add_executable(manufacturing_event_generator manufacturing_event_generator.cpp)
  target_link_libraries(manufacturing_event_generator PRIVATE
    reach::reach CAF::core Aeron::client)
endif()
