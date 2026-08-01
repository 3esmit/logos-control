cmake_minimum_required(VERSION 3.14)
project(LogosControlUiPlugin LANGUAGES CXX)

if(NOT DEFINED ENV{LOGOS_MODULE_BUILDER_ROOT})
    message(FATAL_ERROR "Set LOGOS_MODULE_BUILDER_ROOT to build Logos Control")
endif()
include($ENV{LOGOS_MODULE_BUILDER_ROOT}/cmake/LogosModule.cmake)

file(READ "${CMAKE_CURRENT_SOURCE_DIR}/metadata.json" METADATA_JSON)
string(JSON MODULE_NAME GET ${METADATA_JSON} name)

logos_module(
    NAME ${MODULE_NAME}
    REP_FILE src/LogosControlBackend.rep
    SOURCES
        src/logos_control_ui_backend.h
        src/LogosControlBackend.h
        src/LogosControlBackend.cpp
    INCLUDE_DIRS src
)
