# mcu_use_package(): register a vendor package that the project provides as a
# directory (a git submodule, an unpacked vendor pack, a local checkout).
# mcu-cmake downloads nothing: which version is used is the project's choice,
# made by the directory it passes.
#
#   mcu_use_package(<name>
#     SOURCE_DIR <dir>                # absolute, or relative to the caller's
#                                     # source directory
#     [REQUIRED_FILES <file>...]      # relative to SOURCE_DIR; checked so a
#                                     # wrong directory fails at configure time
#     [CONTEXT <text>]                # prefix of the error messages
#     [OUT_SOURCE_DIR <var>])
#
# - Registering the same <name> again with the same directory is a no-op; a
#   different directory is a FATAL_ERROR, so two parts of a project cannot
#   silently use different copies.
# - The directory is stored in the global property MCU_PACKAGE_<name>_DIR and
#   read back with mcu_get_package_dir().
# - The package is never added with add_subdirectory(), so repositories with
#   their own CMakeLists.txt do not inject targets (or download anything).

include_guard(GLOBAL)

function(mcu_use_package name)
  cmake_parse_arguments(PARSE_ARGV 1 arg "" "SOURCE_DIR;CONTEXT;OUT_SOURCE_DIR" "REQUIRED_FILES")
  if(arg_CONTEXT)
    set(context "${arg_CONTEXT}")
  else()
    set(context "mcu_use_package(${name})")
  endif()

  if(arg_UNPARSED_ARGUMENTS)
    message(FATAL_ERROR "${context}: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}")
  endif()
  if(NOT name MATCHES "^[a-z0-9_]+$")
    message(FATAL_ERROR "${context}: name must be lower case [a-z0-9_]")
  endif()
  if(NOT arg_SOURCE_DIR)
    message(FATAL_ERROR "${context}: SOURCE_DIR is required (the directory of the package)")
  endif()

  get_filename_component(source_dir "${arg_SOURCE_DIR}" ABSOLUTE
    BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
  if(NOT IS_DIRECTORY "${source_dir}")
    message(FATAL_ERROR "${context}: SOURCE_DIR ${source_dir} is not a directory")
  endif()
  foreach(file IN LISTS arg_REQUIRED_FILES)
    if(NOT EXISTS "${source_dir}/${file}")
      message(FATAL_ERROR "${context}: ${source_dir} is not the expected package (${file} missing)")
    endif()
  endforeach()

  get_property(registered GLOBAL PROPERTY MCU_PACKAGE_${name}_DIR SET)
  if(registered)
    get_property(previous GLOBAL PROPERTY MCU_PACKAGE_${name}_DIR)
    if(NOT previous STREQUAL source_dir)
      message(FATAL_ERROR
        "${context}: package ${name} is already ${previous}, now requested as ${source_dir}")
    endif()
  else()
    message(STATUS "mcu: ${name}: ${source_dir}")
    set_property(GLOBAL PROPERTY MCU_PACKAGE_${name}_DIR "${source_dir}")
  endif()

  if(arg_OUT_SOURCE_DIR)
    set(${arg_OUT_SOURCE_DIR} "${source_dir}" PARENT_SCOPE)
  endif()
endfunction()

# Returns the source directory of a registered package, or fails with <hint>.
function(mcu_get_package_dir name out_var hint)
  get_property(registered GLOBAL PROPERTY MCU_PACKAGE_${name}_DIR SET)
  if(NOT registered)
    message(FATAL_ERROR "mcu: package ${name} has not been registered. ${hint}")
  endif()
  get_property(source_dir GLOBAL PROPERTY MCU_PACKAGE_${name}_DIR)
  set(${out_var} "${source_dir}" PARENT_SCOPE)
endfunction()
