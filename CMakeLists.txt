# Monterey - native root shell for the original Oculus Quest (codename "monterey").
#
# The shell engine is GNU Bash, built with its own autoconf build system;
# CMake drives that build so the project builds with one command:
#
#   cmake -S . -B build/cmake -G Ninja
#   cmake --build build/cmake               # -> dist/arm64-v8a/monterey
#   cmake --build build/cmake --target monterey-host
#   ctest --test-dir build/cmake --output-on-failure
#
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.20)
project(Monterey VERSION 1.0.0 LANGUAGES NONE)

set(MONTEREY_ABI "arm64-v8a" CACHE STRING "Android ABI (only arm64-v8a is supported)")
set(MONTEREY_API 29 CACHE STRING "Android API level (Android 10)")
if(NOT MONTEREY_ABI STREQUAL "arm64-v8a" OR NOT MONTEREY_API EQUAL 29)
  message(FATAL_ERROR "Monterey targets arm64-v8a / aarch64-linux-android29 only")
endif()

set(MONTEREY_OUT "${CMAKE_SOURCE_DIR}/dist/${MONTEREY_ABI}/monterey")
file(GLOB_RECURSE MONTEREY_INPUTS CONFIGURE_DEPENDS
  "${CMAKE_SOURCE_DIR}/src/*" "${CMAKE_SOURCE_DIR}/include/*"
  "${CMAKE_SOURCE_DIR}/patches/*.patch" "${CMAKE_SOURCE_DIR}/scripts/build.sh")

add_custom_command(
  OUTPUT "${MONTEREY_OUT}"
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/build.sh" android
  DEPENDS ${MONTEREY_INPUTS}
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
  COMMENT "Cross-compiling Monterey for aarch64-linux-android${MONTEREY_API}"
  USES_TERMINAL VERBATIM)
add_custom_target(monterey ALL DEPENDS "${MONTEREY_OUT}")

add_custom_target(monterey-host
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/build.sh" host
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}" USES_TERMINAL VERBATIM)

add_custom_target(monterey-release
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/package.sh"
  DEPENDS monterey
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}" USES_TERMINAL VERBATIM)

enable_testing()
add_test(NAME verify-arm64 COMMAND "${CMAKE_SOURCE_DIR}/scripts/verify.sh" "${MONTEREY_OUT}")
add_test(NAME full-suite COMMAND "${CMAKE_SOURCE_DIR}/scripts/test.sh")
