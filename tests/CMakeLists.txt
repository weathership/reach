# C++ unit/integration tests. Run with: ctest --output-on-failure

if(HAVE_AERON)
  add_executable(test_event_sourcing test_event_sourcing.cpp)
  target_link_libraries(test_event_sourcing PRIVATE
    reach::reach CAF::core Aeron::client)
  add_test(NAME event_sourcing COMMAND test_event_sourcing)

  add_executable(test_kudu_service test_kudu_service.cpp)
  target_link_libraries(test_kudu_service PRIVATE
    reach::reach Aeron::client)
  add_test(NAME kudu_service COMMAND test_kudu_service)
endif()

# CAF remoting smoke tests (network-free).
add_executable(test_remote_simple_service test_remote_simple_service.cc)
target_link_libraries(test_remote_simple_service PRIVATE CAF::core CAF::io)

add_executable(test_remote_simple_client test_remote_simple_client.cc)
target_link_libraries(test_remote_simple_client PRIVATE CAF::core CAF::io)

add_executable(test_scoped_actor test_scoped_actor.cc)
target_link_libraries(test_scoped_actor PRIVATE CAF::core)
add_test(NAME scoped_actor COMMAND test_scoped_actor)
