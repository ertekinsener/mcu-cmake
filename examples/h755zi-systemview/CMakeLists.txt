cmake_minimum_required(VERSION 3.25)
project(h755zi_systemview C CXX ASM)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/../../cmake")
include(mcu)
include(vendors/st/hal)
include(vendors/segger/rtt)
include(vendors/segger/systemview)

# Package directories, given by the person building (see
# ../common/packages.cmake); nothing is downloaded.
include("${CMAKE_CURRENT_SOURCE_DIR}/../common/packages.cmake")
example_package_dirs(
  CMSIS_CORE_DIR
  ST_CMSIS_DEVICE_H7_DIR
  ST_HAL_H7_DIR
  SEGGER_RTT_DIR
  SEGGER_SYSTEMVIEW_DIR
)

arm_use_cmsis_core(SOURCE_DIR "${CMSIS_CORE_DIR}")
st_use_cmsis_device(FAMILY H7 SOURCE_DIR "${ST_CMSIS_DEVICE_H7_DIR}")
st_use_hal(FAMILY H7 SOURCE_DIR "${ST_HAL_H7_DIR}")
segger_use_rtt(SOURCE_DIR "${SEGGER_RTT_DIR}")
segger_use_systemview(SOURCE_DIR "${SEGGER_SYSTEMVIEW_DIR}")

include("${CMAKE_CURRENT_SOURCE_DIR}/../common/stm32h755zi/stm32h755zi.cmake")

# Project SystemView configuration (SEGGER_SYSVIEW_Conf.h: 4 KiB buffer),
# shared by both cores.
mcu_add_named_library(h755::sysview_conf INTERFACE sysview_conf_target)
target_include_directories(${sysview_conf_target} INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/config")

# Both images are built from app/main.cc; CORE_CM7 / CORE_CM4 select the
# per-core parts. No RTOS: the application's cooperative scheduler reports its
# jobs to SystemView itself (no OS / OS_TARGET).
foreach(core CM7 CM4)
  string(TOLOWER ${core} suffix)

  st_add_hal(h755::hal_${suffix}
    CHIP stm32::H755ZI::${core}
    CONFIG h755::hal_conf
    MODULES GPIO HSEM PWR
  )
  st_add_cmsis_startup(h755::startup_${suffix}
    CHIP stm32::H755ZI::${core}
    STARTUP ${h755_startup}
    SYSTEM ${h755_system}
    HAL h755::hal_${suffix}
  )
  # RTT only as SystemView's transport; no log channel use, so no PRINTF.
  segger_add_rtt(h755::rtt_${suffix} CHIP stm32::H755ZI::${core})
  segger_add_systemview(h755::sysview_${suffix}
    RTT h755::rtt_${suffix}
    CONFIG h755::sysview_conf
  )

  add_executable(firmware_${suffix} app/main.cc ${h755_sysview_sources})
  target_compile_features(firmware_${suffix} PRIVATE cxx_std_23)
  target_link_libraries(firmware_${suffix} PRIVATE
    h755::startup_${suffix}
    h755::hal_${suffix}
    h755::rtt_${suffix}
    h755::sysview_${suffix}
    h755::common
    mcu::cxx_bare_metal
    mcu::newlib_nano
    mcu::warnings
  )
endforeach()

# CM7: .data/.bss/stack in DTCM (not cached, so RTT needs no cache care).
mcu_add_linker_script(firmware_cm7
  CHIP stm32::H755ZI::CM7
  FLASH_REGION FLASH
  RAM_REGION DTCMRAM
  STACK_SIZE 0x1000
  HEAP_SIZE 0
)
# CM4: D2 SRAM; the CM4 has no data cache.
mcu_add_linker_script(firmware_cm4
  CHIP stm32::H755ZI::CM4
  FLASH_REGION FLASH
  RAM_REGION RAM_D2
  STACK_SIZE 0x1000
  HEAP_SIZE 0
)
foreach(core cm7 cm4)
  mcu_add_firmware_outputs(firmware_${core} BIN HEX MAP MEMORY_USAGE)
endforeach()

# Flash both images, then reset once so both cores start together:
#   cmake --build --preset debug --target flash
mcu_add_flash_target(flash
  FIRMWARE firmware_cm7 firmware_cm4
  PROBE_RS_CHIP ${h755_probe_rs_chip}
)
