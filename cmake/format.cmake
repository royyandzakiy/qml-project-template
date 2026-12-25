# cmake/format.cmake
# =============================================================================
# Formatting & static-analysis convenience targets
# =============================================================================
#   cmake --build <dir> --target format        # rewrite sources in place
#   cmake --build <dir> --target format-check   # fail if anything is unformatted (CI)
#   cmake --build <dir> --target tidy-all        # run clang-tidy over all TUs
#
# Style/checks themselves live in .clang-format / .clang-tidy — these targets
# only drive the tools.

# Project-owned C++ sources (QML files are handled by cmake/qml_tools.cmake).
# CONFIGURE_DEPENDS re-globs when files are added.
file(
  GLOB_RECURSE
  FORMAT_SOURCES
  CONFIGURE_DEPENDS
  "${CMAKE_SOURCE_DIR}/src/*.cpp"
  "${CMAKE_SOURCE_DIR}/src/*.hpp"
  "${CMAKE_SOURCE_DIR}/src/*.h"
  "${CMAKE_SOURCE_DIR}/test/*.cpp"
  "${CMAKE_SOURCE_DIR}/test/*.hpp")

# clang-tidy analyzes production translation units only (test code breaks many rules on purpose).
set(TIDY_SOURCES ${FORMAT_SOURCES})
list(
  FILTER
  TIDY_SOURCES
  INCLUDE
  REGEX
  "\\.cpp$")
list(
  FILTER
  TIDY_SOURCES
  EXCLUDE
  REGEX
  "/test/")

# ----- clang-format targets -----
# One major version for everyone: another one formats some code differently. Keep in step with
# .pre-commit-config.yaml (and scripts/setup-ubuntu.sh where the repo has it).
set(CLANG_FORMAT_REQUIRED_MAJOR 21)

# VALIDATOR for find_program: rejects a clang-format with another major version.
function(_clang_format_has_required_major result candidate)
  execute_process(
    COMMAND "${candidate}" --version
    OUTPUT_VARIABLE version
    ERROR_QUIET)
  if(NOT
     version
     MATCHES
     "version ${CLANG_FORMAT_REQUIRED_MAJOR}\\.")
    set(${result}
        FALSE
        PARENT_SCOPE)
  endif()
endfunction()

# Take the required version from anywhere on the PATH. If there is none, take any clang-format, so
# the targets exist and say what is wrong when they run.
find_program(
  CLANG_FORMAT_EXE
  NAMES clang-format-${CLANG_FORMAT_REQUIRED_MAJOR}
        clang-format
        VALIDATOR
        _clang_format_has_required_major)
find_program(CLANG_FORMAT_EXE NAMES clang-format)
set(CLANG_FORMAT_VERSION_CHECK
    ${CMAKE_COMMAND}
    -D
    "CLANG_FORMAT_EXE=${CLANG_FORMAT_EXE}"
    -D
    "REQUIRED_MAJOR=${CLANG_FORMAT_REQUIRED_MAJOR}"
    -P
    "${CMAKE_CURRENT_LIST_DIR}/check_clang_format_version.cmake")
if(CLANG_FORMAT_EXE AND FORMAT_SOURCES)
  add_custom_target(
    format
    COMMAND ${CLANG_FORMAT_VERSION_CHECK}
    COMMAND ${CLANG_FORMAT_EXE} -i --style=file ${FORMAT_SOURCES}
    COMMENT "clang-format: rewriting ${PROJECT_NAME} sources in place"
    VERBATIM)
  add_custom_target(
    format-check
    COMMAND ${CLANG_FORMAT_VERSION_CHECK}
    COMMAND ${CLANG_FORMAT_EXE} --dry-run --Werror --style=file ${FORMAT_SOURCES}
    COMMENT "clang-format: checking ${PROJECT_NAME} sources (no changes written)"
    VERBATIM)
else()
  message(STATUS "clang-format not found; 'format' / 'format-check' targets unavailable.")
endif()

# ----- clang-tidy target (uses the compile DB in the build dir) -----
find_program(CLANG_TIDY_EXE NAMES clang-tidy)
if(CLANG_TIDY_EXE AND TIDY_SOURCES)
  add_custom_target(
    tidy-all
    COMMAND ${CLANG_TIDY_EXE} -p "${CMAKE_BINARY_DIR}" ${TIDY_SOURCES}
    COMMENT "clang-tidy: analyzing ${PROJECT_NAME} translation units"
    VERBATIM)
else()
  message(STATUS "clang-tidy not found; 'tidy-all' target unavailable.")
endif()
