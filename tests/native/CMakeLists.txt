################################################
# Copyright (c) 2026 James Maes (KofTwentyTwo) #
# SPDX-License-Identifier: MIT                 #
################################################

cmake_minimum_required(VERSION 3.25)
project(RendererTests LANGUAGES CXX)
enable_testing()
find_package(Threads REQUIRED)

find_library(MDV_LIBRARY NAMES MarkdownViewr2Native PATHS "${CMAKE_BINARY_DIR}" NO_DEFAULT_PATH REQUIRED)
add_executable(renderer_tests renderer.cpp)
target_compile_features(renderer_tests PRIVATE cxx_std_23)
target_compile_options(renderer_tests PRIVATE -Wall -Wextra -Werror)
target_link_libraries(renderer_tests PRIVATE Threads::Threads "${MDV_LIBRARY}")
add_test(NAME renderer COMMAND renderer_tests "${CMAKE_SOURCE_DIR}/../../shared/Trip.md")
set_tests_properties(renderer PROPERTIES TIMEOUT 30)
