# FindAeron.cmake — locate Aeron client headers and shared library.
#
# Aeron typically does not ship a CMake config, so we search by header +
# library name. Sets HAVE_AERON when both are found and creates the
# imported target Aeron::client.

find_path(AERON_INCLUDE_DIR Aeron.h
  HINTS
    $ENV{AERON_PREFIX}/include
    /usr/include /usr/local/include)

find_library(AERON_CLIENT_LIB
  NAMES aeron_client_shared aeron_client
  HINTS
    $ENV{AERON_PREFIX}/lib
    /usr/lib /usr/local/lib)

if(AERON_INCLUDE_DIR AND AERON_CLIENT_LIB)
  set(HAVE_AERON TRUE)
  message(STATUS "Aeron: ${AERON_CLIENT_LIB}")
  add_library(Aeron::client INTERFACE IMPORTED)
  target_include_directories(Aeron::client INTERFACE ${AERON_INCLUDE_DIR})
  target_link_libraries(Aeron::client INTERFACE ${AERON_CLIENT_LIB} pthread)
else()
  set(HAVE_AERON FALSE)
  message(STATUS "Aeron not found — Aeron-dependent targets will be skipped")
endif()
