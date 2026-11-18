# Arm CMSIS-Core headers, shared by all Cortex-M vendors.
#
#   include(vendors/arm/cmsis_core)
#   arm_use_cmsis_core(
#     SOURCE_DIR <dir>)             # e.g. a checkout of ARM-software/CMSIS_6
#
# Creates the header-only target arm::cmsis_core. The Arm layout
# (CMSIS/Core/Include), vendor mirrors with a top-level Include/ (e.g.
# STMicroelectronics/cmsis_core) and the Drivers/CMSIS directory of an
# STM32Cube package (Include/) are accepted.

include_guard(GLOBAL)

if(NOT COMMAND mcu_use_package)
  message(FATAL_ERROR "vendors/arm/cmsis_core: include(mcu) first")
endif()

function(arm_use_cmsis_core)
  cmake_parse_arguments(PARSE_ARGV 0 arg "" "SOURCE_DIR" "")
  set(context "arm_use_cmsis_core()")

  if(arg_UNPARSED_ARGUMENTS)
    message(FATAL_ERROR "${context}: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}")
  endif()

  mcu_use_package(arm_cmsis_core
    SOURCE_DIR "${arg_SOURCE_DIR}"
    CONTEXT "${context}"
    OUT_SOURCE_DIR source_dir
  )
  if(TARGET arm_cmsis_core)
    return()
  endif()

  set(include_dir "")
  foreach(candidate "${source_dir}/CMSIS/Core/Include" "${source_dir}/Include")
    if(EXISTS "${candidate}/cmsis_compiler.h")
      set(include_dir "${candidate}")
      break()
    endif()
  endforeach()
  if(NOT include_dir)
    message(FATAL_ERROR
      "${context}: cmsis_compiler.h not found in ${source_dir}/CMSIS/Core/Include "
      "or ${source_dir}/Include")
  endif()

  add_library(arm_cmsis_core INTERFACE)
  add_library(arm::cmsis_core ALIAS arm_cmsis_core)
  # SYSTEM: vendor headers do not trigger the project's warning set.
  target_include_directories(arm_cmsis_core SYSTEM INTERFACE "${include_dir}")
endfunction()
