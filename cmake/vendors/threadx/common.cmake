# Shared helpers for the Eclipse ThreadX modules (kernel, FileX, NetX Duo,
# USBX, LevelX, GUIX). Not meant to be included directly.

include_guard(GLOBAL)

if(NOT COMMAND mcu_use_package)
  message(FATAL_ERROR "vendors/threadx: include(mcu) first")
endif()

# _threadx_use(<package> <context> <check file> SOURCE_DIR <dir>)
#
# Registers a checkout of an eclipse-threadx repository (kernel, filex, ...)
# and checks that <check file> exists in it.
function(_threadx_use package context check_file)
  cmake_parse_arguments(PARSE_ARGV 3 arg "" "SOURCE_DIR" "")
  if(arg_UNPARSED_ARGUMENTS)
    message(FATAL_ERROR "${context}: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}")
  endif()
  mcu_use_package(${package}
    SOURCE_DIR "${arg_SOURCE_DIR}"
    REQUIRED_FILES ${check_file}
    CONTEXT "${context}"
  )
endfunction()

# _threadx_require_header(<context> <target> <header> <hint>)
#
# Fails unless the include directories of <target> contain <header>.
# Skipped when they use generator expressions.
function(_threadx_require_header context target header hint)
  if(NOT TARGET ${target})
    message(FATAL_ERROR "${context}: CONFIG '${target}' is not a target")
  endif()
  get_target_property(dirs ${target} INTERFACE_INCLUDE_DIRECTORIES)
  if(NOT dirs OR dirs MATCHES "\\$<")
    return()
  endif()
  foreach(dir IN LISTS dirs)
    if(EXISTS "${dir}/${header}")
      return()
    endif()
  endforeach()
  message(FATAL_ERROR "${context}: ${header} not found in the include directories of ${target} (${dirs}). ${hint}")
endfunction()

# _threadx_kernel_port(<context> <kernel target> <out_var>)
#
# Returns the port of a kernel created by threadx_add_kernel().
function(_threadx_kernel_port context kernel out_var)
  if(NOT TARGET ${kernel})
    message(FATAL_ERROR "${context}: KERNEL '${kernel}' is not a target")
  endif()
  get_target_property(port ${kernel} THREADX_PORT)
  if(NOT port)
    message(FATAL_ERROR "${context}: ${kernel} was not created by threadx_add_kernel()")
  endif()
  set(${out_var} ${port} PARENT_SCOPE)
endfunction()

# _threadx_port_include(<context> <package dir> <port> <port header> <out_var>)
#
# Returns <package dir>/ports/<port>/gnu/inc, or fails listing the ports
# that provide <port header>.
function(_threadx_port_include context package_dir port port_header out_var)
  set(include_dir "${package_dir}/ports/${port}/gnu/inc")
  if(NOT EXISTS "${include_dir}/${port_header}")
    file(GLOB candidates RELATIVE "${package_dir}/ports" "${package_dir}/ports/*/gnu/inc/${port_header}")
    list(TRANSFORM candidates REPLACE "/gnu/inc/${port_header}$" "")
    message(FATAL_ERROR
      "${context}: no GNU port '${port}' (${include_dir}/${port_header} missing). "
      "Available: ${candidates}")
  endif()
  set(${out_var} "${include_dir}" PARENT_SCOPE)
endfunction()

# _threadx_add_component(<name> <out_var>
#   CONTEXT <text>
#   KERNEL <kernel target>
#   [CONFIG <target>] USER_HEADER <file> USER_DEFINE <macro>
#   SOURCES <file>... INCLUDES <dir>...
#   [LINK <target>...])
#
# Creates the STATIC library <name> (namespaced names allowed), linked to the
# kernel (which carries the CPU flags and ThreadX headers).
function(_threadx_add_component name out_var)
  cmake_parse_arguments(PARSE_ARGV 2 arg ""
    "CONTEXT;KERNEL;CONFIG;USER_HEADER;USER_DEFINE" "SOURCES;INCLUDES;LINK")
  if(NOT arg_SOURCES)
    message(FATAL_ERROR "${arg_CONTEXT}: no sources")
  endif()

  if(arg_CONFIG)
    _threadx_require_header("${arg_CONTEXT}" ${arg_CONFIG} ${arg_USER_HEADER}
      "Start from the package's ${arg_USER_HEADER} sample.")
  endif()

  mcu_add_named_library(${name} STATIC target ${arg_SOURCES})
  # SYSTEM: vendor headers do not trigger the project's warning set.
  target_include_directories(${target} SYSTEM PUBLIC ${arg_INCLUDES})
  target_link_libraries(${target} PUBLIC ${arg_KERNEL} ${arg_LINK})
  if(arg_CONFIG)
    target_compile_definitions(${target} PUBLIC ${arg_USER_DEFINE})
    target_link_libraries(${target} PUBLIC ${arg_CONFIG})
  endif()
  set(${out_var} ${target} PARENT_SCOPE)
endfunction()
