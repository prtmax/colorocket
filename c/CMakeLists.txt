cmake_minimum_required(VERSION 3.16)
project(colorocket_sdk VERSION 2.3.0 LANGUAGES C)

option(COLOROCKET_BUILD_EXAMPLES "Build C examples" ON)
option(COLOROCKET_FETCH_PREBUILT "Download prebuilt libcolorocket from COLOROCKET_REGISTRY when not found locally" OFF)

set(COLOROCKET_DEFAULT_NATIVE_VERSION "2.3.0")
set(COLOROCKET_VERSION "${COLOROCKET_DEFAULT_NATIVE_VERSION}" CACHE STRING "Prebuilt colorocket release version (without leading v)")
set(COLOROCKET_VARIANT "moxcms" CACHE STRING "ICC engine variant: moxcms, lcms2, or dual")
set(COLOROCKET_REGISTRY "https://github.com/prtmax/colorocket/releases/download" CACHE STRING "Release download registry base URL")
set(COLOROCKET_LIB_DIR "" CACHE PATH "Local directory containing prebuilt libcolorocket (.so/.dylib/.dll/.lib)")

if(NOT "$ENV{COLOROCKET_NATIVE_VERSION}" STREQUAL "")
    set(COLOROCKET_VERSION "$ENV{COLOROCKET_NATIVE_VERSION}")
endif()
string(REGEX REPLACE "^v" "" COLOROCKET_VERSION "${COLOROCKET_VERSION}")
if(NOT "$ENV{COLOROCKET_VARIANT}" STREQUAL "")
    set(COLOROCKET_VARIANT "$ENV{COLOROCKET_VARIANT}")
endif()
if(NOT "$ENV{COLOROCKET_REGISTRY}" STREQUAL "")
    set(COLOROCKET_REGISTRY "$ENV{COLOROCKET_REGISTRY}")
endif()
string(REGEX REPLACE "/+$" "" COLOROCKET_REGISTRY "${COLOROCKET_REGISTRY}")

find_library(COLOROCKET_LIBRARY
    NAMES colorocket libcolorocket
    HINTS
        "${COLOROCKET_LIB_DIR}"
        "$ENV{COLOROCKET_LIB_DIR}"
        "${CMAKE_CURRENT_SOURCE_DIR}/../dist/lib"
)

if(NOT COLOROCKET_LIBRARY AND COLOROCKET_FETCH_PREBUILT)
    if(WIN32)
        set(_cf_platform "windows")
        set(_cf_ext "zip")
    elseif(APPLE)
        set(_cf_platform "macos")
        set(_cf_ext "tar.gz")
    else()
        set(_cf_platform "linux")
        set(_cf_ext "tar.gz")
    endif()

    if(APPLE)
        set(_cf_arch "universal")
    elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64|ARM64)$")
        set(_cf_arch "aarch64")
    elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(armv7|armv7l)$")
        set(_cf_arch "armv7")
    else()
        set(_cf_arch "x86_64")
    endif()

    set(_cf_archive "colorocket-v${COLOROCKET_VERSION}-${_cf_platform}-${_cf_arch}-${COLOROCKET_VARIANT}.${_cf_ext}")
    set(_cf_url "${COLOROCKET_REGISTRY}/v${COLOROCKET_VERSION}/${_cf_archive}")
    set(_cf_cache_dir "${CMAKE_BINARY_DIR}/_colorocket_prebuilt/v${COLOROCKET_VERSION}-${_cf_platform}-${_cf_arch}-${COLOROCKET_VARIANT}")
    set(_cf_archive_path "${_cf_cache_dir}/${_cf_archive}")

    if(NOT EXISTS "${_cf_archive_path}")
        file(MAKE_DIRECTORY "${_cf_cache_dir}")
        message(STATUS "Downloading prebuilt libcolorocket from ${_cf_url}")
        file(DOWNLOAD "${_cf_url}" "${_cf_archive_path}" STATUS _dl_status SHOW_PROGRESS)
        list(GET _dl_status 0 _dl_code)
        if(NOT _dl_code EQUAL 0)
            list(GET _dl_status 1 _dl_msg)
            message(FATAL_ERROR "Failed to download ${_cf_url}: ${_dl_msg}")
        endif()
        file(ARCHIVE_EXTRACT INPUT "${_cf_archive_path}" DESTINATION "${_cf_cache_dir}/extracted")
    endif()

    find_library(COLOROCKET_LIBRARY
        NAMES colorocket libcolorocket
        PATHS "${_cf_cache_dir}/extracted"
        PATH_SUFFIXES lib bin
        NO_DEFAULT_PATH
    )
endif()

add_library(colorocket_headers INTERFACE)
target_include_directories(colorocket_headers INTERFACE
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
)
add_library(colorocket::headers ALIAS colorocket_headers)

if(COLOROCKET_LIBRARY)
    add_library(colorocket SHARED IMPORTED GLOBAL)
    set_target_properties(colorocket PROPERTIES
        IMPORTED_LOCATION "${COLOROCKET_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${CMAKE_CURRENT_SOURCE_DIR}/include"
    )
    if(WIN32)
        find_file(COLOROCKET_DLL
            NAMES colorocket.dll
            HINTS "${COLOROCKET_LIB_DIR}" "$ENV{COLOROCKET_LIB_DIR}"
        )
        if(COLOROCKET_DLL)
            set_target_properties(colorocket PROPERTIES
                IMPORTED_IMPLIB "${COLOROCKET_LIBRARY}"
                IMPORTED_LOCATION "${COLOROCKET_DLL}"
            )
        endif()
    endif()
    add_library(colorocket::colorocket ALIAS colorocket)

    if(COLOROCKET_BUILD_EXAMPLES)
        add_executable(use_colorocket examples/use_colorocket.c)
        target_link_libraries(use_colorocket PRIVATE colorocket::colorocket)
        set_target_properties(use_colorocket PROPERTIES C_STANDARD 11 C_STANDARD_REQUIRED ON)
    endif()
else()
    message(STATUS "libcolorocket not found; set -DCOLOROCKET_LIB_DIR=/path/to/lib or -DCOLOROCKET_FETCH_PREBUILT=ON.")
endif()
