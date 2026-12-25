# cmake/check_clang_format_version.cmake: script mode (cmake -P), run before `format` and `format-check`.
# Stops when the tool has another major version than the pinned one, so it can't rewrite any file.
execute_process(
  COMMAND "${CLANG_FORMAT_EXE}" --version
  OUTPUT_VARIABLE version
  OUTPUT_STRIP_TRAILING_WHITESPACE)
if(NOT
   version
   MATCHES
   "version ${REQUIRED_MAJOR}\\.")
  message(
    FATAL_ERROR
      "This project formats with clang-format ${REQUIRED_MAJOR}, but found: ${version}\n"
      "  at ${CLANG_FORMAT_EXE}\n"
      "Nothing was checked or changed. Install the pinned version:\n"
      "  python -m pip install clang-format==21.1.8\n"
      "then configure again with -D CLANG_FORMAT_EXE=<path to it>.")
endif()
