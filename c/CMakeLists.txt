cmake_minimum_required(VERSION 3.16)
project(colorful_sdk VERSION 2.0.0 LANGUAGES C)

option(COLORFUL_BUILD_EXAMPLES "Build C examples" ON)
option(COLORFUL_FETCH_PREBUILT "Download prebuilt libcolorful from COLORFUL_REGISTRY when not found locally" OFF)

set(COLORFUL_DEFAULT_NATIVE_VERSION "2.0.0")
set(COLORFUL_VERSION "${COLORFUL_DEFAULT_NATIVE_VERSION}" CACHE STRING "Prebuilt colorful release version (without leading v)")
set(COLORFUL_VARIANT "moxcms" CACHE STRING "ICC engine variant: moxcms, lcms2, or dual")
set(COLORFUL_REGISTRY "https://github.com/prtmax/colorful/releases/download" CACHE STRING "Release download registry base URL")
set(COLORFUL_LIB_DIR "" CACHE PATH "Local directory containing prebuilt libcolorful (.so/.dylib/.dll/.lib)")

if(NOT "$ENV{COLORFUL_NATIVE_VERSION}" STREQUAL "")
    set(COLORFUL_VERSION "$ENV{COLORFUL_NATIVE_VERSION}")
endif()
string(REGEX REPLACE "^v" "" COLORFUL_VERSION "${COLORFUL_VERSION}")
if(NOT "$ENV{COLORFUL_VARIANT}" STREQUAL "")
    set(COLORFUL_VARIANT "$ENV{COLORFUL_VARIANT}")
endif()
if(NOT "$ENV{COLORFUL_REGISTRY}" STREQUAL "")
    set(COLORFUL_REGISTRY "$ENV{COLORFUL_REGISTRY}")
endif()
string(REGEX REPLACE "/+$" "" COLORFUL_REGISTRY "${COLORFUL_REGISTRY}")

find_library(COLORFUL_LIBRARY
    NAMES colorful libcolorful
    HINTS
        "${COLORFUL_LIB_DIR}"
        "$ENV{COLORFUL_LIB_DIR}"
        "${CMAKE_CURRENT_SOURCE_DIR}/../dist/lib"
)

if(NOT COLORFUL_LIBRARY AND COLORFUL_FETCH_PREBUILT)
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

    set(_cf_archive "colorful-v${COLORFUL_VERSION}-${_cf_platform}-${_cf_arch}-${COLORFUL_VARIANT}.${_cf_ext}")
    set(_cf_url "${COLORFUL_REGISTRY}/v${COLORFUL_VERSION}/${_cf_archive}")
    set(_cf_cache_dir "${CMAKE_BINARY_DIR}/_colorful_prebuilt/v${COLORFUL_VERSION}-${_cf_platform}-${_cf_arch}-${COLORFUL_VARIANT}")
    set(_cf_archive_path "${_cf_cache_dir}/${_cf_archive}")

    if(NOT EXISTS "${_cf_archive_path}")
        file(MAKE_DIRECTORY "${_cf_cache_dir}")
        message(STATUS "Downloading prebuilt libcolorful from ${_cf_url}")
        file(DOWNLOAD "${_cf_url}" "${_cf_archive_path}" STATUS _dl_status SHOW_PROGRESS)
        list(GET _dl_status 0 _dl_code)
        if(NOT _dl_code EQUAL 0)
            list(GET _dl_status 1 _dl_msg)
            message(FATAL_ERROR "Failed to download ${_cf_url}: ${_dl_msg}")
        endif()
        file(ARCHIVE_EXTRACT INPUT "${_cf_archive_path}" DESTINATION "${_cf_cache_dir}/extracted")
    endif()

    find_library(COLORFUL_LIBRARY
        NAMES colorful libcolorful
        PATHS "${_cf_cache_dir}/extracted"
        PATH_SUFFIXES lib bin
        NO_DEFAULT_PATH
    )
endif()

add_library(colorful_headers INTERFACE)
target_include_directories(colorful_headers INTERFACE
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
)
add_library(colorful::headers ALIAS colorful_headers)

if(COLORFUL_LIBRARY)
    add_library(colorful SHARED IMPORTED GLOBAL)
    set_target_properties(colorful PROPERTIES
        IMPORTED_LOCATION "${COLORFUL_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${CMAKE_CURRENT_SOURCE_DIR}/include"
    )
    if(WIN32)
        find_file(COLORFUL_DLL
            NAMES colorful.dll
            HINTS "${COLORFUL_LIB_DIR}" "$ENV{COLORFUL_LIB_DIR}"
        )
        if(COLORFUL_DLL)
            set_target_properties(colorful PROPERTIES
                IMPORTED_IMPLIB "${COLORFUL_LIBRARY}"
                IMPORTED_LOCATION "${COLORFUL_DLL}"
            )
        endif()
    endif()
    add_library(colorful::colorful ALIAS colorful)

    if(COLORFUL_BUILD_EXAMPLES)
        add_executable(use_colorful examples/use_colorful.c)
        target_link_libraries(use_colorful PRIVATE colorful::colorful)
        set_target_properties(use_colorful PROPERTIES C_STANDARD 11 C_STANDARD_REQUIRED ON)
    endif()
else()
    message(STATUS "libcolorful not found; set -DCOLORFUL_LIB_DIR=/path/to/lib or -DCOLORFUL_FETCH_PREBUILT=ON.")
endif()
