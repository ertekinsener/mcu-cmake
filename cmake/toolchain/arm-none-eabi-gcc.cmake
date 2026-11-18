# Toolchain file for GNU Arm Embedded (arm-none-eabi-gcc).
#
# Only locates the compiler and binutils. CPU/FPU flags live on the chip
# targets created by mcu_add_chip(), so one build tree can hold firmware
# for several cores (e.g. a dual-core CM7 + CM4 part).
#
# Required: ARM_TOOLCHAIN_PATH (CMake or environment variable), the toolchain
# root, i.e. the directory that contains bin/arm-none-eabi-gcc (e.g.
# /opt/arm-gnu-toolchain-15.2.rel1, or /usr for a distribution package). The
# tools are taken from there only: PATH is not searched, so the compiler of a
# build is the one its configuration names.

set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR arm)

if(NOT ARM_TOOLCHAIN_PATH AND DEFINED ENV{ARM_TOOLCHAIN_PATH})
  set(ARM_TOOLCHAIN_PATH "$ENV{ARM_TOOLCHAIN_PATH}")
endif()
if(NOT ARM_TOOLCHAIN_PATH)
  message(FATAL_ERROR
    "arm-none-eabi-gcc toolchain: set ARM_TOOLCHAIN_PATH to the toolchain root "
    "(the directory with bin/arm-none-eabi-gcc), e.g. -DARM_TOOLCHAIN_PATH=/usr")
endif()
if(NOT EXISTS "${ARM_TOOLCHAIN_PATH}/bin/arm-none-eabi-gcc")
  message(FATAL_ERROR
    "arm-none-eabi-gcc toolchain: ${ARM_TOOLCHAIN_PATH}/bin/arm-none-eabi-gcc not found "
    "(ARM_TOOLCHAIN_PATH=${ARM_TOOLCHAIN_PATH})")
endif()
# The toolchain file is re-read inside try_compile(); forward the path to it.
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES ARM_TOOLCHAIN_PATH)

set(_arm_prefix "${ARM_TOOLCHAIN_PATH}/bin/arm-none-eabi-")
set(CMAKE_C_COMPILER   "${_arm_prefix}gcc")
set(CMAKE_CXX_COMPILER "${_arm_prefix}g++")
set(CMAKE_ASM_COMPILER "${_arm_prefix}gcc")
set(CMAKE_OBJCOPY      "${_arm_prefix}objcopy" CACHE FILEPATH "objcopy of the toolchain")
set(CMAKE_OBJDUMP      "${_arm_prefix}objdump" CACHE FILEPATH "objdump of the toolchain")
set(CMAKE_SIZE         "${_arm_prefix}size"    CACHE FILEPATH "size of the toolchain")
foreach(_arm_tool CMAKE_OBJCOPY CMAKE_OBJDUMP CMAKE_SIZE)
  if(NOT EXISTS "${${_arm_tool}}")
    message(FATAL_ERROR "arm-none-eabi-gcc toolchain: ${${_arm_tool}} not found")
  endif()
endforeach()

# Compiler checks cannot link without a linker script; compile a library instead.
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(CMAKE_EXECUTABLE_SUFFIX_C   .elf)
set(CMAKE_EXECUTABLE_SUFFIX_CXX .elf)
set(CMAKE_EXECUTABLE_SUFFIX_ASM .elf)

# Programs are never searched in a sysroot.
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
