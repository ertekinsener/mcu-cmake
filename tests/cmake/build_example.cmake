# Configures and builds one example with warnings as errors (cmake -P).
#
#   -DSOURCE_DIR=<example> -DBINARY_DIR=<tree> -DBUILD_TYPE=<config>
#   -DTOOLCHAIN=<file> -DGENERATOR=<name> [-DARGS=<-D...;-D...>]
#
# ARGS carries the toolchain root and the package directories
# (ARM_TOOLCHAIN_PATH, CMSIS_CORE_DIR, ...) to the example's configuration.
#
# CMAKE_COMPILE_WARNING_AS_ERROR covers the compiler. CMake's
# CMAKE_LINK_WARNING_AS_ERROR has no effect here: the toolchain file detects
# the compiler without linking, so CMake does not know the linker. The test
# trees therefore link with -Wl,--fatal-warnings (test only; the examples
# themselves set no global flags), and the build output is scanned for
# "warning:" as well.

foreach(var SOURCE_DIR BINARY_DIR BUILD_TYPE TOOLCHAIN GENERATOR)
  if(NOT DEFINED ${var})
    message(FATAL_ERROR "build_example: ${var} is required")
  endif()
endforeach()

set(configure_args
  -S "${SOURCE_DIR}" -B "${BINARY_DIR}" -G "${GENERATOR}"
  --toolchain "${TOOLCHAIN}"
  -DCMAKE_BUILD_TYPE=${BUILD_TYPE}
  -DCMAKE_COMPILE_WARNING_AS_ERROR=ON
  "-DCMAKE_EXE_LINKER_FLAGS=-Wl,--fatal-warnings"
  ${ARGS}
)

execute_process(
  COMMAND ${CMAKE_COMMAND} ${configure_args}
  RESULT_VARIABLE result
  OUTPUT_VARIABLE output
  ERROR_VARIABLE output
)
if(NOT result EQUAL 0)
  message(FATAL_ERROR "configure failed:\n${output}")
endif()

execute_process(
  COMMAND ${CMAKE_COMMAND} --build "${BINARY_DIR}"
  RESULT_VARIABLE result
  OUTPUT_VARIABLE output
  ERROR_VARIABLE output
)
if(NOT result EQUAL 0)
  message(FATAL_ERROR "build failed:\n${output}")
endif()
string(REGEX MATCHALL "[^\n]*warning:[^\n]*" warnings "${output}")
if(warnings)
  list(JOIN warnings "\n" warnings)
  message(FATAL_ERROR "build produced warnings:\n${warnings}")
endif()
message(STATUS "${SOURCE_DIR} (${BUILD_TYPE}): built without warnings")
