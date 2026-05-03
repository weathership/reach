# Plain Aeron pub/sub primitives — no CAF, no Kudu. Used to sanity-check
# the local aeron-driver before bringing the rest of the stack online.

add_executable(aeron_publisher aeron_publisher.cpp)
target_link_libraries(aeron_publisher PRIVATE Aeron::client)

add_executable(aeron_subscriber aeron_subscriber.cpp)
target_link_libraries(aeron_subscriber PRIVATE Aeron::client)
