# Phase-progression binaries — historical record of the architectural
# validation that motivated process separation. Phase 3 is INTENTIONALLY
# expected to crash; it is preserved as evidence, not as a working app.
# See docs/current/src/architecture/process-isolation.md for analysis.

add_executable(phase1_hello_world phase1_hello_world.cc)
target_link_libraries(phase1_hello_world PRIVATE CAF::core CAF::io)

add_executable(phase2_kudu_only phase2_kudu_only.cc)
target_link_libraries(phase2_kudu_only PRIVATE Kudu::client)

add_executable(phase3_actor_kudu phase3_actor_kudu.cc)
target_link_libraries(phase3_actor_kudu PRIVATE CAF::core CAF::io Kudu::client)

add_executable(phase4_kudu_service phase4_kudu_service.cc)
target_link_libraries(phase4_kudu_service PRIVATE CAF::core CAF::io Kudu::client)

add_executable(phase4_caf_client phase4_caf_client.cc)
target_link_libraries(phase4_caf_client PRIVATE CAF::core CAF::io)

add_executable(phase4_caf_client_v2 phase4_caf_client_v2.cc)
target_link_libraries(phase4_caf_client_v2 PRIVATE CAF::core CAF::io)
