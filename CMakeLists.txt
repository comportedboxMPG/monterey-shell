# Monterey - native shell for Oculus/Meta headsets (Go, Quest 1/2/Pro/3/3S).
#
# The shell engine is GNU Bash, built with its own autoconf build system;
# CMake drives that build so the project builds with one command:
#
#   cmake -S . -B build/cmake -G Ninja
#   cmake --build build/cmake               # -> dist/arm64-v8a/monterey, dist/armeabi-v7a/monterey
#   cmake --build build/cmake --target monterey-apk      # in-headset app
#   cmake --build build/cmake --target monterey-host     # PC build
#   cmake --build build/cmake --target monterey-release  # release assets
#   ctest --test-dir build/cmake --output-on-failure
#
# Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.20)
project(Monterey VERSION 1.0.0 LANGUAGES NONE)

set(MONTEREY_ABI "arm64-v8a")   # Quest builds; Oculus Go (armeabi-v7a) is target monterey-go
set(MONTEREY_API 29)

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

set(MONTEREY_GO_OUT "${CMAKE_SOURCE_DIR}/dist/armeabi-v7a/monterey")
add_custom_command(
  OUTPUT "${MONTEREY_GO_OUT}"
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/build.sh" go
  DEPENDS ${MONTEREY_INPUTS}
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
  COMMENT "Cross-compiling Monterey for Oculus Go (armv7a-linux-androideabi25)"
  USES_TERMINAL VERBATIM)
add_custom_target(monterey-go ALL DEPENDS "${MONTEREY_GO_OUT}")

add_custom_target(monterey-apk
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/build-apk.sh" stable
  DEPENDS monterey monterey-go
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}" USES_TERMINAL VERBATIM)

add_custom_target(monterey-host
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/build.sh" host
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}" USES_TERMINAL VERBATIM)

add_custom_target(monterey-release
  COMMAND "${CMAKE_SOURCE_DIR}/scripts/package.sh"
  DEPENDS monterey monterey-go monterey-apk
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}" USES_TERMINAL VERBATIM)

enable_testing()
add_test(NAME verify-arm64 COMMAND "${CMAKE_SOURCE_DIR}/scripts/verify.sh" "${MONTEREY_OUT}" arm64-v8a)
add_test(NAME verify-armv7 COMMAND "${CMAKE_SOURCE_DIR}/scripts/verify.sh" "${MONTEREY_GO_OUT}" armeabi-v7a)
add_test(NAME full-suite COMMAND "${CMAKE_SOURCE_DIR}/scripts/test.sh")
