# Upstream CAF examples adapted to the reach build. Useful smoke tests
# that exercise CAF independently of Aeron and Kudu.

add_executable(example1_request request.cpp)
target_link_libraries(example1_request PRIVATE CAF::core)

add_executable(example2_fan_out fan_out_request.cpp)
target_link_libraries(example2_fan_out PRIVATE CAF::core)

add_executable(example3_distributed_calc distributed_calculator.cpp)
target_link_libraries(example3_distributed_calc PRIVATE CAF::core CAF::io)
