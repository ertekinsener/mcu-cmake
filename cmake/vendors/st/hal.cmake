# ST HAL / LL drivers.
#
#   include(vendors/st/hal)         # also includes vendors/st/cmsis_device
#
#   st_use_hal(
#     FAMILY <family>               # e.g. H7, F4, G4
#     SOURCE_DIR <dir>)             # e.g. a checkout of
#                                   # STMicroelectronics/stm32<family>xx-hal-driver
#                                   # or Drivers/STM32<family>xx_HAL_Driver of a
#                                   # STM32Cube package
#
#   st_add_hal(<name>               # may be namespaced, e.g. board::hal_cm7
#     CHIP <chip target>            # chip with FAMILY set
#     CONFIG <target>               # provides stm32<family>xx_hal_conf.h
#     [MODULES <module>...]         # HAL modules, e.g. GPIO UART; CORTEX and
#                                   # RCC are always included, *_ex.c added
#     [LL_MODULES <module>...])     # LL modules, e.g. GPIO USART
#
# st_add_hal() creates the STATIC library <name>, built once with the chip's
# flags. Link the firmware (and any library that uses the HAL) to it; no HAL
# object is compiled twice. Needs st_use_cmsis_device() for the same family.

include_guard(GLOBAL)

include("${CMAKE_CURRENT_LIST_DIR}/cmsis_device.cmake")

function(st_use_hal)
  cmake_parse_arguments(PARSE_ARGV 0 arg "" "FAMILY;SOURCE_DIR" "")
  set(context "st_use_hal(${arg_FAMILY})")

  if(arg_UNPARSED_ARGUMENTS)
    message(FATAL_ERROR "${context}: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}")
  endif()
  if(NOT arg_FAMILY MATCHES "^[A-Z][A-Z0-9]+$")
    message(FATAL_ERROR "${context}: FAMILY is required, upper case (e.g. H7)")
  endif()

  string(TOLOWER ${arg_FAMILY} family_l)
  mcu_use_package(st_hal_${family_l}
    SOURCE_DIR "${arg_SOURCE_DIR}"
    REQUIRED_FILES Src/stm32${family_l}xx_hal.c
    CONTEXT "${context}"
  )
endfunction()

function(st_add_hal name)
  cmake_parse_arguments(PARSE_ARGV 1 arg "" "CHIP;CONFIG" "MODULES;LL_MODULES")
  set(context "st_add_hal(${name})")

  if(arg_UNPARSED_ARGUMENTS)
    message(FATAL_ERROR "${context}: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}")
  endif()
  if(NOT arg_CHIP OR NOT arg_CONFIG)
    message(FATAL_ERROR "${context}: CHIP and CONFIG are required")
  endif()
  if(NOT TARGET ${arg_CONFIG})
    message(FATAL_ERROR "${context}: CONFIG '${arg_CONFIG}' is not a target")
  endif()

  _st_chip_family("${context}" ${arg_CHIP} family)
  string(TOLOWER ${family} family_l)
  set(prefix "stm32${family_l}xx")
  mcu_get_package_dir(st_hal_${family_l} hal_dir
    "Call st_use_hal(FAMILY ${family} SOURCE_DIR <dir>) first.")
  if(NOT TARGET st::cmsis_device::${family})
    message(FATAL_ERROR "${context}: call st_use_cmsis_device(FAMILY ${family} SOURCE_DIR <dir>) first")
  endif()

  # The config target must expose the HAL configuration header. Skipped when
  # its include directories use generator expressions.
  get_target_property(config_dirs ${arg_CONFIG} INTERFACE_INCLUDE_DIRECTORIES)
  if(config_dirs AND NOT config_dirs MATCHES "\\$<")
    set(found_config FALSE)
    foreach(dir IN LISTS config_dirs)
      if(EXISTS "${dir}/${prefix}_hal_conf.h")
        set(found_config TRUE)
      endif()
    endforeach()
    if(NOT found_config)
      message(FATAL_ERROR
        "${context}: ${prefix}_hal_conf.h not found in the include directories of "
        "${arg_CONFIG} (${config_dirs}). Start from ${hal_dir}/Inc/${prefix}_hal_conf_template.h")
    endif()
  endif()

  set(sources "${hal_dir}/Src/${prefix}_hal.c")
  set(modules CORTEX RCC ${arg_MODULES})
  list(REMOVE_DUPLICATES modules)
  foreach(module IN LISTS modules)
    string(TOLOWER ${module} module_l)
    set(source "${hal_dir}/Src/${prefix}_hal_${module_l}.c")
    if(NOT EXISTS "${source}")
      file(GLOB available RELATIVE "${hal_dir}/Src" "${hal_dir}/Src/${prefix}_hal_*.c")
      list(FILTER available EXCLUDE REGEX "(_ex|_template)\\.c$")
      list(TRANSFORM available REPLACE "^${prefix}_hal_(.*)\\.c$" "\\1")
      list(TRANSFORM available TOUPPER)
      message(FATAL_ERROR "${context}: unknown HAL module ${module}. Available: ${available}")
    endif()
    list(APPEND sources "${source}")
    if(EXISTS "${hal_dir}/Src/${prefix}_hal_${module_l}_ex.c")
      list(APPEND sources "${hal_dir}/Src/${prefix}_hal_${module_l}_ex.c")
    endif()
  endforeach()

  set(ll_modules ${arg_LL_MODULES})
  list(REMOVE_DUPLICATES ll_modules)
  foreach(module IN LISTS ll_modules)
    string(TOLOWER ${module} module_l)
    set(source "${hal_dir}/Src/${prefix}_ll_${module_l}.c")
    if(NOT EXISTS "${source}")
      file(GLOB available RELATIVE "${hal_dir}/Src" "${hal_dir}/Src/${prefix}_ll_*.c")
      list(TRANSFORM available REPLACE "^${prefix}_ll_(.*)\\.c$" "\\1")
      list(TRANSFORM available TOUPPER)
      message(FATAL_ERROR "${context}: unknown LL module ${module}. Available: ${available}")
    endif()
    list(APPEND sources "${source}")
  endforeach()

  mcu_add_named_library(${name} STATIC target ${sources})
  target_include_directories(${target} SYSTEM PUBLIC "${hal_dir}/Inc")
  target_compile_definitions(${target} PUBLIC USE_HAL_DRIVER)
  if(ll_modules)
    target_compile_definitions(${target} PUBLIC USE_FULL_LL_DRIVER)
  endif()
  target_link_libraries(${target} PUBLIC
    ${arg_CHIP}
    st::cmsis_device::${family}
    ${arg_CONFIG}
  )
endfunction()
