include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(autolang_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(autolang_setup_options)
  option(autolang_ENABLE_HARDENING "Enable hardening" ON)
  option(autolang_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    autolang_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    autolang_ENABLE_HARDENING
    OFF)

  autolang_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR autolang_PACKAGING_MAINTAINER_MODE)
    option(autolang_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(autolang_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(autolang_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(autolang_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(autolang_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(autolang_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(autolang_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(autolang_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(autolang_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(autolang_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(autolang_ENABLE_PCH "Enable precompiled headers" OFF)
    option(autolang_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(autolang_ENABLE_IPO "Enable IPO/LTO" ON)
    option(autolang_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(autolang_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(autolang_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(autolang_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(autolang_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(autolang_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(autolang_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(autolang_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(autolang_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(autolang_ENABLE_PCH "Enable precompiled headers" OFF)
    option(autolang_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      autolang_ENABLE_IPO
      autolang_WARNINGS_AS_ERRORS
      autolang_ENABLE_SANITIZER_ADDRESS
      autolang_ENABLE_SANITIZER_LEAK
      autolang_ENABLE_SANITIZER_UNDEFINED
      autolang_ENABLE_SANITIZER_THREAD
      autolang_ENABLE_SANITIZER_MEMORY
      autolang_ENABLE_UNITY_BUILD
      autolang_ENABLE_CLANG_TIDY
      autolang_ENABLE_CPPCHECK
      autolang_ENABLE_COVERAGE
      autolang_ENABLE_PCH
      autolang_ENABLE_CACHE)
  endif()

  autolang_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (autolang_ENABLE_SANITIZER_ADDRESS OR autolang_ENABLE_SANITIZER_THREAD OR autolang_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(autolang_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(autolang_global_options)
  if(autolang_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    autolang_enable_ipo()
  endif()

  autolang_supports_sanitizers()

  if(autolang_ENABLE_HARDENING AND autolang_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR autolang_ENABLE_SANITIZER_UNDEFINED
       OR autolang_ENABLE_SANITIZER_ADDRESS
       OR autolang_ENABLE_SANITIZER_THREAD
       OR autolang_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${autolang_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${autolang_ENABLE_SANITIZER_UNDEFINED}")
    autolang_enable_hardening(autolang_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(autolang_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(autolang_warnings INTERFACE)
  add_library(autolang_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  autolang_set_project_warnings(
    autolang_warnings
    ${autolang_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    autolang_enable_sanitizers(
      autolang_options
      ${autolang_ENABLE_SANITIZER_ADDRESS}
      ${autolang_ENABLE_SANITIZER_LEAK}
      ${autolang_ENABLE_SANITIZER_UNDEFINED}
      ${autolang_ENABLE_SANITIZER_THREAD}
      ${autolang_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(autolang_options PROPERTIES UNITY_BUILD ${autolang_ENABLE_UNITY_BUILD})

  if(autolang_ENABLE_PCH)
    target_precompile_headers(
      autolang_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(autolang_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    autolang_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(autolang_ENABLE_CLANG_TIDY)
    autolang_enable_clang_tidy(autolang_options ${autolang_WARNINGS_AS_ERRORS})
  endif()

  if(autolang_ENABLE_CPPCHECK)
    autolang_enable_cppcheck(${autolang_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(autolang_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    autolang_enable_coverage(autolang_options)
  endif()

  if(autolang_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(autolang_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(autolang_ENABLE_HARDENING AND NOT autolang_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR autolang_ENABLE_SANITIZER_UNDEFINED
       OR autolang_ENABLE_SANITIZER_ADDRESS
       OR autolang_ENABLE_SANITIZER_THREAD
       OR autolang_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    autolang_enable_hardening(autolang_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
