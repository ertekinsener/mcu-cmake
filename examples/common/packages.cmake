# Vendor package directories of the examples.
#
#   include(${CMAKE_CURRENT_SOURCE_DIR}/../common/packages.cmake)
#   example_package_dirs(CMSIS_CORE_DIR ST_CMSIS_DEVICE_H7_DIR ...)
#
# mcu-cmake downloads nothing: each package is a directory the person
# building the example provides, as a cache variable (command line,
# CMakeUserPresets.json, or the environment variable of the same name).
# The examples were last built with these versions:
#
#   CMSIS_CORE_DIR            ARM-software/CMSIS_6                       v6.1.0
#   ST_CMSIS_DEVICE_H7_DIR    STMicroelectronics/cmsis-device-h7        v1.10.7
#   ST_HAL_H7_DIR             STMicroelectronics/stm32h7xx-hal-driver   v1.11.6
#   FREERTOS_KERNEL_DIR       FreeRTOS/FreeRTOS-Kernel                  V11.3.2
#   THREADX_KERNEL_DIR        eclipse-threadx/threadx                   v6.5.2.202603_rel
#   THREADX_FILEX_DIR         eclipse-threadx/filex                     (same release)
#   THREADX_LEVELX_DIR        eclipse-threadx/levelx                    (same release)
#   THREADX_NETXDUO_DIR       eclipse-threadx/netxduo                   (same release)
#   THREADX_USBX_DIR          eclipse-threadx/usbx                      (same release)
#   THREADX_GUIX_DIR          eclipse-threadx/guix                      (same release)
#   SEGGER_RTT_DIR            SEGGERMicro/RTT                           V8.58.0
#   SEGGER_SYSTEMVIEW_DIR     SEGGERMicro/SystemView                    V4.12.0

include_guard(GLOBAL)

# Declares each variable as a cache PATH (default: the environment variable
# of the same name) and fails, listing all missing ones, if any is empty.
function(example_package_dirs)
  set(missing "")
  foreach(var IN LISTS ARGN)
    set(${var} "$ENV{${var}}" CACHE PATH "Vendor package directory (see examples/common/packages.cmake)")
    if("${${var}}" STREQUAL "")
      list(APPEND missing ${var})
    endif()
  endforeach()
  if(missing)
    list(JOIN missing ", " missing)
    message(FATAL_ERROR
      "${PROJECT_NAME}: set the package directories ${missing} "
      "(-D<VAR>=<dir>; versions in examples/common/packages.cmake)")
  endif()
endfunction()
