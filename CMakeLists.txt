cmake_minimum_required(VERSION 3.20)
project(reach
  VERSION 0.1.0
  DESCRIPTION "CAF + Aeron event-sourced manufacturing actors over Kudu"
  LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
list(APPEND CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/cmake")

option(REACH_BUILD_EXAMPLES "Build CAF/Aeron stdlib + phase-progression examples" ON)
option(REACH_BUILD_TESTS    "Build C++ tests"                                       ON)

# Kudu fix for CAF/Kudu static linking TLS conflicts (see phase3 analysis).
add_compile_definitions(_GLIBCXX_GTHREAD_USE_WEAK=0)
add_compile_options(-Wall -Wextra)

include(FindKudu)
include(FindAeron)

# CAF ships its own CAFConfig.cmake under the kudu submodule's thirdparty
# install — point CMake at it before invoking find_package(CAF).
list(PREPEND CMAKE_PREFIX_PATH
  "${CMAKE_SOURCE_DIR}/components/kudu/thirdparty/installed/uninstrumented"
  "${CMAKE_SOURCE_DIR}/components/kudu/thirdparty/installed/uninstrumented/lib/cmake")
find_package(CAF REQUIRED COMPONENTS core io)
message(STATUS "CAF: ${CAF_DIR}")

# ── libreach: shared event-sourcing + IPC bridge primitives ───────
add_library(reach STATIC
  src/event_sourcing.cpp
  src/equipment_health_actor.cpp
  src/recovery_coordinator.cpp
  src/aeron_ipc_bridge.cpp)
target_include_directories(reach PUBLIC ${CMAKE_SOURCE_DIR}/src)
target_link_libraries(reach PUBLIC CAF::core)
if(HAVE_AERON)
  target_link_libraries(reach PUBLIC Aeron::client)
endif()
add_library(reach::reach ALIAS reach)

# ── apps ──────────────────────────────────────────────────────────
add_subdirectory(apps)

# ── examples ──────────────────────────────────────────────────────
if(REACH_BUILD_EXAMPLES)
  add_subdirectory(examples/caf-stdlib)
  if(HAVE_AERON)
    add_subdirectory(examples/aeron-stdlib)
  endif()
  add_subdirectory(examples/phases)
endif()

# ── tests ─────────────────────────────────────────────────────────
if(REACH_BUILD_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()
