# mcu-cmake test suite (host project, no cross toolchain of its own).
#
#   cmake -S tests -B build/tests -G Ninja \
#     -DARM_TOOLCHAIN_PATH=<toolchain root> -DCMSIS_CORE_DIR=<dir> ...
#   ctest --test-dir build/tests -j2 --output-on-failure
#
# Test groups (ctest -L <label>):
#   errors    configure-only checks of the FATAL_ERROR paths
#   build     every example in Debug and MinSizeRel, warnings are errors
#             (compiler and linker); needs the package directories of
#             examples/common/packages.cmake (CMSIS_CORE_DIR, ...), passed
#             on to every example
#   hardware  flash and check the examples on a board (MCU_HARDWARE_TESTS=ON,
#             needs a NUCLEO-H755ZI-Q, the build tests' trees and the tools
#             MCU_PROBE_RS_EXECUTABLE, MCU_TEST_PYTHON, MCU_TEST_CARGO)
#
# Nothing is downloaded and no tool is searched in PATH: the toolchain, the
# packages and the tools are the paths given here. The examples are built
# with the generator of this tree.

cmake_minimum_required(VERSION 3.25)
project(mcu_cmake_tests NONE)
enable_testing()

get_filename_component(MCU_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/.." ABSOLUTE)
set(MCU_TEST_TOOLCHAIN "${MCU_ROOT}/cmake/toolchain/arm-none-eabi-gcc.cmake")

set(ARM_TOOLCHAIN_PATH "$ENV{ARM_TOOLCHAIN_PATH}" CACHE PATH
  "Root of the arm-none-eabi toolchain (directory with bin/arm-none-eabi-gcc)")
if(NOT ARM_TOOLCHAIN_PATH)
  message(FATAL_ERROR "mcu-cmake tests: set ARM_TOOLCHAIN_PATH")
endif()

set(MCU_TEST_EXAMPLES h755zi-freertos h755zi-threadx h755zi-systemview
  CACHE STRING "Examples built by the build tests")
option(MCU_HARDWARE_TESTS "Register the on-board tests (needs probe-rs and the board)" OFF)

# Package directories handed to the example builds (see
# examples/common/packages.cmake); unset ones are left to the example's check.
set(MCU_TEST_PACKAGE_VARS
  CMSIS_CORE_DIR ST_CMSIS_DEVICE_H7_DIR ST_HAL_H7_DIR FREERTOS_KERNEL_DIR
  THREADX_KERNEL_DIR THREADX_FILEX_DIR THREADX_LEVELX_DIR THREADX_NETXDUO_DIR
  THREADX_USBX_DIR THREADX_GUIX_DIR SEGGER_RTT_DIR SEGGER_SYSTEMVIEW_DIR)
set(MCU_TEST_PACKAGE_ARGS "")
foreach(var IN LISTS MCU_TEST_PACKAGE_VARS)
  set(${var} "$ENV{${var}}" CACHE PATH "Package directory for the example builds")
  if(${var})
    list(APPEND MCU_TEST_PACKAGE_ARGS "-D${var}=${${var}}")
  endif()
endforeach()
set(MCU_PROBE_RS_EXECUTABLE "" CACHE FILEPATH "probe-rs (flash targets of the examples)")
if(MCU_PROBE_RS_EXECUTABLE)
  list(APPEND MCU_TEST_PACKAGE_ARGS "-DMCU_PROBE_RS_EXECUTABLE=${MCU_PROBE_RS_EXECUTABLE}")
endif()

set(generator "${CMAKE_GENERATOR}")

# --- errors -------------------------------------------------------------------

# <case> <regular expression the FATAL_ERROR output must match>. CMake wraps
# long messages, so each pattern is a short piece that stays on one line.
set(error_cases
  chip_no_memory               "MEMORY is required"
  chip_memory_groups           "MEMORY needs groups of 4 values"
  chip_overlap                 "memory regions RAM and RAM2 overlap|memory regions RAM2 and RAM overlap"
  chip_decimal_origin          "origin of FLASH must be hex"
  chip_duplicate_region        "duplicate memory region 'RAM'"
  chip_not_cortex_m            "'cortex-a7' is not a Cortex-M core"
  chip_hard_float_without_fpu  "FLOAT_ABI hard needs an FPU"
  name_invalid                 "invalid target name"
  name_collision               "already exists"
  linker_unknown_region        "RAM_REGION 'DTCM' is not in the memory map"
  linker_unknown_chip          "unknown chip 'test::missing'"
  package_dir_conflict         "now requested as"
  package_not_registered       "package demo has not been registered"
  package_no_dir               "SOURCE_DIR is required"
  package_missing_dir          "is not a directory"
  package_wrong_dir            "SYSVIEW/SEGGER_SYSVIEW.c missing"
  flash_probe_rs_missing       "does not exist"
  flash_no_chip                "PROBE_RS_CHIP is required"
  flash_not_executable         "interface_lib is not an executable"
  rtt_no_dir                   "SOURCE_DIR is required"
  rtt_wrong_dir                "RTT/SEGGER_RTT.c missing"
  rtt_before_use               "package segger_rtt has not been registered"
  rtt_config_without_header    "SEGGER_RTT_Conf.h not found"
  sysview_before_use           "package segger_systemview has not been registered"
  sysview_no_rtt               "RTT is required"
  sysview_os_without_target    "OS ThreadX needs OS_TARGET"
  sysview_target_without_os    "OS_TARGET needs OS"
  sysview_unknown_os           "Sample/Zephyr"
  sysview_os_target_not_static "STATIC library \\(is INTERFACE_LIBRARY\\)"
  sysview_config_without_header "SEGGER_SYSVIEW_Conf.h not found"
)

function(add_configure_test name case)
  add_test(NAME ${name}
    COMMAND ${CMAKE_COMMAND}
      -S "${CMAKE_CURRENT_SOURCE_DIR}/errors"
      -B "${CMAKE_CURRENT_BINARY_DIR}/errors/${case}"
      -G "${generator}"
      --toolchain "${MCU_TEST_TOOLCHAIN}"
      -DARM_TOOLCHAIN_PATH=${ARM_TOOLCHAIN_PATH}
      -DCASE=${case}
  )
  set_tests_properties(${name} PROPERTIES LABELS errors ${ARGN})
endfunction()

add_configure_test(errors.ok ok)
while(error_cases)
  list(POP_FRONT error_cases case regex)
  add_configure_test(errors.${case} ${case})
  # FATAL_ERROR makes cmake exit non-zero; WILL_FAIL alone would also accept
  # an unrelated failure, so the message is matched instead.
  set_tests_properties(errors.${case} PROPERTIES PASS_REGULAR_EXPRESSION "${regex}")
endwhile()

# --- build --------------------------------------------------------------------

foreach(example IN LISTS MCU_TEST_EXAMPLES)
  foreach(config Debug MinSizeRel)
    string(TOLOWER ${config} preset)
    set(tree "${CMAKE_CURRENT_BINARY_DIR}/build/${example}-${preset}")
    add_test(NAME build.${example}.${preset}
      COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${MCU_ROOT}/examples/${example}
        -DBINARY_DIR=${tree}
        -DBUILD_TYPE=${config}
        -DTOOLCHAIN=${MCU_TEST_TOOLCHAIN}
        -DGENERATOR=${generator}
        "-DARGS=-DARM_TOOLCHAIN_PATH=${ARM_TOOLCHAIN_PATH};${MCU_TEST_PACKAGE_ARGS}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/build_example.cmake"
    )
    set_tests_properties(build.${example}.${preset} PROPERTIES
      LABELS build
      FIXTURES_SETUP build.${example}.${preset}
      # Large builds (ThreadX middleware).
      TIMEOUT 3600
    )
  endforeach()
endforeach()

# --- hardware -----------------------------------------------------------------

if(MCU_HARDWARE_TESTS)
  set(MCU_TEST_PYTHON "" CACHE FILEPATH "Python 3.9+ interpreter (hardware tests)")
  set(MCU_TEST_CARGO "" CACHE FILEPATH "cargo, builds tools/sysview-bridge (hardware tests)")
  # The examples' flash targets need probe-rs at their configure time.
  foreach(tool MCU_PROBE_RS_EXECUTABLE MCU_TEST_PYTHON MCU_TEST_CARGO)
    if(NOT ${tool} OR NOT EXISTS "${${tool}}")
      message(FATAL_ERROR "mcu-cmake tests: MCU_HARDWARE_TESTS needs ${tool} (path to the tool)")
    endif()
  endforeach()
  set(bridge "${MCU_ROOT}/tools/sysview-bridge/target/release/sysview-bridge")
  add_test(NAME hardware.bridge
    COMMAND "${MCU_TEST_CARGO}" build --release --manifest-path "${MCU_ROOT}/tools/sysview-bridge/Cargo.toml")
  set_tests_properties(hardware.bridge PROPERTIES
    LABELS hardware FIXTURES_SETUP hardware.bridge)
  set(previous "")
  foreach(example IN LISTS MCU_TEST_EXAMPLES)
    add_test(NAME hardware.${example}
      COMMAND "${MCU_TEST_PYTHON}" -I "${CMAKE_CURRENT_SOURCE_DIR}/hardware/smoke.py"
        --example ${example}
        --build-dir "${CMAKE_CURRENT_BINARY_DIR}/build/${example}-debug"
        --cmake "${CMAKE_COMMAND}"
        --bridge "${bridge}"
        --work-dir "${CMAKE_CURRENT_BINARY_DIR}/hardware/${example}"
    )
    # One board: the hardware tests must not run in parallel.
    set_tests_properties(hardware.${example} PROPERTIES
      LABELS hardware
      RESOURCE_LOCK board
      FIXTURES_REQUIRED "hardware.bridge;build.${example}.debug"
      TIMEOUT 300
    )
  endforeach()
endif()
