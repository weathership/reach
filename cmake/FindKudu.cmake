# FindKudu.cmake — locate Kudu client headers and libraries inside the
# components/kudu submodule, supporting both DEBUG (dynamic) and RELEASE
# (static) build modes.
#
# Inputs (set before include()):
#   KUDU_ROOT         — submodule path (default: ${CMAKE_SOURCE_DIR}/components/kudu)
#   KUDU_BUILD_DIR    — Kudu build output (default: ${KUDU_ROOT}/build/latest)
#
# Outputs:
#   Kudu::client      — imported target with all transitive deps
#   KUDU_LINK_MODE    — "DYNAMIC" or "STATIC"

if(NOT DEFINED KUDU_ROOT)
  set(KUDU_ROOT "${CMAKE_SOURCE_DIR}/components/kudu")
endif()

if(NOT DEFINED KUDU_BUILD_DIR)
  set(KUDU_BUILD_DIR "${KUDU_ROOT}/build/latest")
endif()

set(KUDU_INCLUDE_DIR "${KUDU_ROOT}/src")
set(KUDU_GENERATED_INCLUDE_DIR "${KUDU_BUILD_DIR}/src")
set(KUDU_LIB_DIR "${KUDU_BUILD_DIR}/lib")
set(KUDU_THIRDPARTY_DIR "${KUDU_ROOT}/thirdparty/installed/uninstrumented")

if(EXISTS "${KUDU_LIB_DIR}/libkudu_client.so")
  set(KUDU_LINK_MODE "DYNAMIC")
elseif(EXISTS "${KUDU_LIB_DIR}/libkudu_client.a")
  set(KUDU_LINK_MODE "STATIC")
else()
  message(FATAL_ERROR
    "Kudu client library not found in ${KUDU_LIB_DIR}.\n"
    "Build Kudu first:\n"
    "  cd components/kudu/thirdparty && ./build-if-necessary.sh\n"
    "  mkdir -p ../build/debug && cd ../build/debug\n"
    "  cmake ../.. && make -j8 kudu_client kudu_common kudu_util")
endif()

message(STATUS "Kudu: ${KUDU_LINK_MODE} build at ${KUDU_BUILD_DIR}")

if(KUDU_LINK_MODE STREQUAL "DYNAMIC")
  set(KUDU_CLIENT_LIB "${KUDU_LIB_DIR}/libkudu_client.so")
  set(KUDU_COMMON_LIB "${KUDU_LIB_DIR}/libkudu_common.so")
  set(KUDU_UTIL_LIB   "${KUDU_LIB_DIR}/libkudu_util.so")
  set(_kudu_link_libs ${KUDU_CLIENT_LIB} ${KUDU_COMMON_LIB} ${KUDU_UTIL_LIB})
  set(_kudu_system_libs "")
else()
  set(KUDU_CLIENT_LIB "${KUDU_LIB_DIR}/libkudu_client.a")
  set(KUDU_COMMON_LIB "${KUDU_LIB_DIR}/libkudu_common.a")
  set(KUDU_UTIL_LIB   "${KUDU_LIB_DIR}/libkudu_util.a")
  set(KUDU_GUTIL_LIB  "${KUDU_LIB_DIR}/libgutil.a")
  set(KUDU_KRPC_LIB   "${KUDU_LIB_DIR}/libkrpc.a")
  set(KUDU_SECURITY_LIB "${KUDU_LIB_DIR}/libsecurity.a")
  file(GLOB KUDU_PROTO_LIBS "${KUDU_LIB_DIR}/lib*_proto.a")

  set(_required_tp glog gflags protobuf unwind z lz4 snappy crcutil yaml-cpp ev)
  set(_static_deps "")
  foreach(name IN LISTS _required_tp)
    find_library(KUDU_TP_${name} NAMES lib${name}.a
                 PATHS ${KUDU_THIRDPARTY_DIR}/lib NO_DEFAULT_PATH REQUIRED)
    list(APPEND _static_deps ${KUDU_TP_${name}})
  endforeach()

  find_library(KUDU_TP_tcmalloc NAMES libtcmalloc.a
               PATHS ${KUDU_THIRDPARTY_DIR}/lib NO_DEFAULT_PATH)
  if(KUDU_TP_tcmalloc)
    list(APPEND _static_deps ${KUDU_TP_tcmalloc})
  endif()

  find_library(KUDU_TP_breakpad NAMES libbreakpad_client.a
               PATHS ${KUDU_THIRDPARTY_DIR}/lib NO_DEFAULT_PATH)
  if(KUDU_TP_breakpad)
    list(APPEND _static_deps ${KUDU_TP_breakpad})
  endif()

  set(_kudu_link_libs
    -Wl,--start-group
    ${KUDU_CLIENT_LIB} ${KUDU_COMMON_LIB} ${KUDU_UTIL_LIB}
    ${KUDU_GUTIL_LIB} ${KUDU_KRPC_LIB} ${KUDU_SECURITY_LIB}
    ${KUDU_PROTO_LIBS}
    ${_static_deps}
    -Wl,--end-group)
  set(_kudu_system_libs krb5 krb5support k5crypto com_err gssapi_krb5 sasl2)
endif()

find_package(OpenSSL REQUIRED)

add_library(Kudu::client INTERFACE IMPORTED)
target_include_directories(Kudu::client INTERFACE
  ${KUDU_INCLUDE_DIR} ${KUDU_GENERATED_INCLUDE_DIR})
target_link_libraries(Kudu::client INTERFACE
  ${_kudu_link_libs} ${OPENSSL_LIBRARIES} ${_kudu_system_libs}
  pthread dl rt)
