cmake_minimum_required(VERSION 3.17)
project(rr1_native LANGUAGES C CXX)

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(GODOTCPP_TARGET "template_debug" CACHE STRING "")
set(GODOTCPP_API_VERSION "4.7" CACHE STRING "")
set(GODOTCPP_USE_STATIC_CPP OFF CACHE BOOL "")
set(GODOTCPP_CUSTOM_API_FILE "${CMAKE_CURRENT_SOURCE_DIR}/../../thirdparty/godot-cpp/gdextension/extension_api.json" CACHE FILEPATH "")
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../thirdparty/godot-cpp godot-cpp)

add_library(rr1_core STATIC
    ${CMAKE_CURRENT_SOURCE_DIR}/../rr1_core/hal_impl.c
    ${CMAKE_CURRENT_SOURCE_DIR}/../rr1_core/rr32_data.c
    ${CMAKE_CURRENT_SOURCE_DIR}/../rr1_core/rr32_game.c
)
target_include_directories(rr1_core PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/../rr1_core)
target_compile_options(rr1_core PRIVATE -O2 -Werror=implicit-function-declaration)

add_library(rr1_native SHARED
    src/register_types.cpp
    src/rr1_runtime.cpp
)
target_include_directories(rr1_native PRIVATE
    src
    ${CMAKE_CURRENT_SOURCE_DIR}/../rr1_core
)
target_link_libraries(rr1_native PRIVATE godot::cpp rr1_core)

set_target_properties(rr1_native PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/../../game/rr1/bin/linux
    OUTPUT_NAME "rr1_native"
)
